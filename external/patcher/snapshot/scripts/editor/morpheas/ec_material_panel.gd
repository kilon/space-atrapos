extends VBoxContainer
## Morpheas's Tools > Materials for ECurve objects (design §5.5; ec_materials.gd): a material is a stack of generator
## layers drawn by the one ECurve shader, its row in the table texture - an edit here rewrites the row and shows at
## once on every model wearing it (no recompile, no new material).
## - The picked object's materials as swatches (the material numbers its mesh's CUSTOM0 carries; an ECurve object's
##   own `mats` when the part carries its ECO - meta "eco"). Click one to edit it. Assign gives the library's pick to
##   the selected faces (meta "ec_sel_faces" - Edit mode's face selection, track E) or, with none, in place of the
##   swatch's material on the whole object; "Select faces using it" sets that selection. One undo step each.
## - The library: this model's, the game's (empire.*, building.*, char.*) and mine (data/ecurve/materials.json), with
##   search; drag one onto the view: given to the face under the pointer (MaterialTools.drop -> drop_on_view).
## - The stack: a card a layer (fold, the kind's icon, its name, eye, blend, opacity, up / down, menu) - its
##   parameters, colours (a colour or a palette slot), channels and a mask sub-card; "Add layer" lists the kinds.
## - A preview ball in the same shader, a palette drop-down (an empire's hull, a town's, a character's).
## Made by MorpheasMaterialTab (a child of its own, "ECMaterials": made again when missing - live reload). No class_name.
## Track E's entry points: ec_materials.gd assign_faces(eco, faces, id) -> eco, faces_using(eco, id); here
## assign_to(part, id), select_faces_using(part, id), drop_on_view(at, id).

const MAT := preload("res://scripts/world/ecurve/ec_materials.gd")
const K := preload("res://scripts/world/ecurve/ec_kit.gd")
const MESHER := preload("res://scripts/world/ecurve/ec_mesher.gd")
const PREVIEW := 128
const KIND_ICONS := {"solid": "paint", "gradient": "knobs", "noise": "terrain", "rect": "rect", "circle": "ellipse",
	"stripes": "wire", "grid": "grid", "hazard": "enemy", "dots": "star_tool", "emblem": "rating", "frieze": "wall",
	"ashlar": "building", "marble": "column", "picture": "sprites", "wear": "erase", "plaster": "buildings",
	"wood": "tool", "flame": "effects", "screen": "ui_system"}
## Params shown as a choice: name -> labels (index = value; emblem / frieze index from -1 = the palette's).
const CHOICES := {"coord": ["UV (m)", "Face 0..1", "Object plane"], "mode": ["Linear", "Radial"],
	"type": ["Fbm", "Cellular", "Ridged", "Value"]}
const GRADIENT_COORDS := ["UV (m)", "Face 0..1", "Object plane", "Height", "Object X", "Object Z"]
## (stripes: 3 / 4 / 5 are an animal's bands across the object's height / x / z - bent and pinched by noise)
const STRIPE_COORDS := ["UV (m)", "Face 0..1", "Object plane", "Bands by height", "Bands along X", "Bands along Z"]
const STYLES := {"emblem": ["Roundel", "Banner"], "ashlar": ["Courses", "Great blocks", "Town stone", "Town walls"],
	"plaster": ["Always", "Town walls"]}
const EMBLEMS := ["Palette's", "Triskelion", "Owl", "Lambda", "Rosette", "Lyre", "Spiral", "Skull", "Star"]
const FRIEZES := ["Town band", "Palette's", "Wave", "Meander", "Lambdas", "Rosettes", "Spirals", "Teeth"]
const SECOND_COLOUR := ["gradient", "noise", "hazard", "emblem", "frieze", "wear", "wood"]

var ed: Control                 # ECurves (the MeshEditor)
var picked := ""                # the material edited
var pal := ["minoa", "hull"]    # the palette previewed: [name, kind]
var _part_key := ""             # (the part shown: its instance and mesh)
var _part_mats := PackedStringArray()
# (unused since the Material browser replaced the swatches and the library list - member variables stay till a publish)
var _swatches: HFlowContainer
var _obj_row: HBoxContainer
var _search: LineEdit
var _family: OptionButton
var _list: ItemList
var _stack: VBoxContainer
var _title: Label
var _pal_drop: OptionButton
var _vp: SubViewport
var _ball: MeshInstance3D
var _ball_mesh: ArrayMesh
var _ball_id := ""
var _folded := {}
var _serial := 0
var _cards_due := false
var _list_due := true
var _remesh := {}               # part instance id -> {task, eco, out}


func setup(editor: Control) -> void:
	ed = editor
	name = "ECMaterials"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 4)
	ed.set_meta("ec_mat_panel", self)   # (MaterialTools.drop finds it: a material dragged onto the view)
	# the preview and the palette
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	add_child(top)
	var tex := TextureRect.new()
	tex.name = "Preview"
	tex.custom_minimum_size = Vector2(PREVIEW, PREVIEW)
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.tooltip_text = EditorIcons.tip("Preview", "", "The material edited, on a ball in the palette picked.")
	top.add_child(tex)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(col)
	_title = UI.label("", 16, NeonTheme.HEAD)
	_title.clip_text = true
	col.add_child(_title)
	_pal_drop = EditorIcons.cat_drop("Palette", EditorIcons.tip("Palette", "", "The colours the material is previewed in: an empire's, a town's, a character's (the game picks each model's own)."),
		func(key: String): _set_palette(key))
	var items := []
	for c: Array in MAT.palette_choices():
		items.append([str(c[0]) + "|" + str(c[1]), c[2]])
	EditorIcons.fill_drop(_pal_drop, items, "minoa|hull")
	col.add_child(_pal_drop)
	_build_preview(tex)
	# the stack
	add_child(EditorIcons.tipped(UI.section("STACK"), EditorIcons.tip("Stack", "", "The material's layers, bottom first: each a generator over what's under it.")))
	_stack = VBoxContainer.new()
	_stack.name = "Stack"
	_stack.add_theme_constant_override("separation", 4)
	add_child(_stack)
	pick("empire.main")


## A node's meta, or null (get_meta with a null default complains when it's missing).
static func _meta(o: Object, key: String) -> Variant:
	return o.get_meta(key) if o and o.has_meta(key) else null


func _process(_dt: float) -> void:
	_poll_remesh()   # (a re-meshed object swapped in even with the tab hidden)
	if ed == null or not is_visible_in_tree():
		return
	var p := _part()
	var key := "%d|%d" % [p.get_instance_id() if p else 0, p.mesh.get_instance_id() if p and p.mesh else 0]
	if key != _part_key:
		_part_key = key
		_part_mats = materials_of(p)
	if _cards_due:
		_cards_due = false
		_fill_cards()
	_focus_tick(p)


# --- the picked object ---------------------------------------------------------------------------------------

func _part() -> MeshInstance3D:
	return ed.part if ed and is_instance_valid(ed.part) else null


## Whether `p` draws ECurve objects (the mesher's layout: material numbers in CUSTOM0).
static func is_ec(p: MeshInstance3D) -> bool:
	if p == null or p.mesh == null or p.mesh.get_surface_count() == 0:
		return false
	if p.has_meta("eco"):
		return true
	return (p.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0) != 0


## The materials `p` wears: its ECO's (meta "eco"), else the numbers in its mesh's CUSTOM0.
static func materials_of(p: MeshInstance3D) -> PackedStringArray:
	if p == null:
		return PackedStringArray()
	if _meta(p, "eco") is Dictionary:
		return MAT.used_ids(p.get_meta("eco"))
	if not is_ec(p):
		return PackedStringArray()
	var seen := {}
	var out := PackedStringArray()
	for s in p.mesh.get_surface_count():
		var a := p.mesh.surface_get_arrays(s)
		var c0: Variant = a[Mesh.ARRAY_CUSTOM0]
		if not (c0 is PackedFloat32Array):
			continue
		var f := c0 as PackedFloat32Array
		for i in range(0, f.size(), 4):
			var n := int(f[i] + 0.5)
			if not seen.has(n):
				seen[n] = true
				var id := MAT.id_of(n)
				out.append(id if id != "" else "default")
	return out


func _swatch_icon(id: String, pc: Dictionary) -> Texture2D:
	var img := Image.create(16, 16, false, Image.FORMAT_RGB8)
	img.fill(MAT.swatch(id, pc))
	return ImageTexture.create_from_image(img)


## Faces selected in Edit mode (track E's meta "ec_sel_faces" on the part), else empty.
static func selected_faces(p: MeshInstance3D) -> PackedInt32Array:
	if p == null:
		return PackedInt32Array()
	var s: Variant = p.get_meta("ec_sel_faces", PackedInt32Array())
	return PackedInt32Array(s) if s is PackedInt32Array or s is Array else PackedInt32Array()


## Material `id` given to `p`: its selected faces (an ECO), else in place of the picked swatch's material (the whole
## object - every face wearing it). One undo step.
func assign_to(p: MeshInstance3D, id: String) -> void:
	if p == null or id == "" or not is_ec(p):
		_say("Pick an ECurve object first.")
		return
	var eco: Variant = _meta(p, "eco")
	var from := picked if _part_mats.has(picked) else (_part_mats[0] if not _part_mats.is_empty() else "default")
	if eco is Dictionary:
		var sel := selected_faces(p)
		var after := MAT.assign_faces(eco, sel, id) if not sel.is_empty() else MAT.replace(eco, from, id)
		_set_eco_step(p, eco, after, "Material " + id)
		return
	if from == id:
		return
	var before: Mesh = p.mesh
	var after_mesh := recoded(before, MAT.number_of(from), MAT.number_of(id))
	var apply := func(m: Mesh, a: String, b: String):
		if is_instance_valid(p):
			p.mesh = m
			_rename_in_metas(p, a, b)
			_redraw()
	apply.call(after_mesh, from, id)
	_step("Material " + id, func(): apply.call(before, id, from), func(): apply.call(after_mesh, from, id))
	pick(id)
	_say("%s given in place of %s." % [id, from])


## `eco` -> `after` on part `p` as one undo step (its mesh made again on a worker).
func _set_eco_step(p: MeshInstance3D, before: Dictionary, after: Dictionary, what: String) -> void:
	var put := func(e: Dictionary):
		if is_instance_valid(p):
			p.set_meta("eco", e)
			_mesh_again(p, e)
			if ed.has_method("ec_object_changed"):
				ed.call("ec_object_changed", p, e)
	put.call(after)
	_step(what, func(): put.call(before), func(): put.call(after))
	_part_key = ""


## The part's mesh made again from its ECO on a worker (nothing meshed on the main thread), swapped in when done.
func _mesh_again(p: MeshInstance3D, eco: Dictionary) -> void:
	var k := p.get_instance_id()
	var job := {"eco": eco, "out": {}}
	job["task"] = WorkerThreadPool.add_task(func():
		var r := MESHER.mesh_object(eco, {"lods": false})
		job["out"] = r)
	_remesh[k] = job


func _poll_remesh() -> void:
	for k: int in _remesh.keys():
		var job: Dictionary = _remesh[k]
		if not WorkerThreadPool.is_task_completed(int(job["task"])):
			continue
		WorkerThreadPool.wait_for_task_completion(int(job["task"]))
		_remesh.erase(k)
		var p := instance_from_id(k) as MeshInstance3D
		var r: Dictionary = job["out"]
		if p and is_instance_valid(p) and _meta(p, "eco") == job["eco"] and r.get("surfaces") is Array:
			p.mesh = MESHER.to_mesh(r["surfaces"])
			_redraw()
			_part_key = ""


## A copy of mesh `m` with material number `a` made `b` in every surface's CUSTOM0 (the whole object's swap: no
## re-meshing - the numbers are the mesher's only material data).
static func recoded(m: Mesh, a: int, b: int) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var c0: Variant = arr[Mesh.ARRAY_CUSTOM0]
		if c0 is PackedFloat32Array:
			var f := c0 as PackedFloat32Array
			for i in range(0, f.size(), 4):
				if int(f[i] + 0.5) == a:
					f[i] = float(b)
			arr[Mesh.ARRAY_CUSTOM0] = f
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, MESHER.FORMAT if c0 is PackedFloat32Array else 0)
		out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(s))
		out.surface_set_name(out.get_surface_count() - 1, (m as ArrayMesh).surface_get_name(s) if m is ArrayMesh else "")
	return out


## `m` (all of it wearing material `from`) once for each of materials `nums`: its arrays read once, only the numbers in
## them changed (the browser's balls: 40 at a time, on a worker).
static func recoded_many(m: Mesh, from: int, nums: Array) -> Array:
	var sf: Array = []   # [arrays, the places of the numbers, material]
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var at := PackedInt32Array()
		if arr[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array:
			var f: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
			for i in range(0, f.size(), 4):
				if int(f[i] + 0.5) == from:
					at.append(i)
		sf.append([arr, at, m.surface_get_material(s)])
	var out: Array = []
	for n: int in nums:
		var am := ArrayMesh.new()
		for e: Array in sf:
			var arr: Array = (e[0] as Array).duplicate()
			var has := arr[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array
			if has:
				var f: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0].duplicate()
				var v := float(n)
				for i in (e[1] as PackedInt32Array):
					f[i] = v
				arr[Mesh.ARRAY_CUSTOM0] = f
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, MESHER.FORMAT if has else 0)
			am.surface_set_material(am.get_surface_count() - 1, e[2])
		out.append(am)
	return out


## (the whole-object swap) The model data the part came from, kept in step: its ECO or its model's objects' `mats`.
func _rename_in_metas(p: MeshInstance3D, a: String, b: String) -> void:
	var n: Node = p
	while n:
		if _meta(n, "ec_model") is Dictionary:
			var m: Dictionary = n.get_meta("ec_model")
			for L: Dictionary in m.get("layers", []):
				for o: Dictionary in L.get("objects", []):
					var mats := PackedStringArray(o.get("mats", PackedStringArray()))
					var i := mats.find(a)
					if i >= 0:
						mats[i] = b
						o["mats"] = mats
			return
		n = n.get_parent()


## The faces of `p` wearing `id` selected (meta "ec_sel_faces"; track E's selection reads it - ec_select_faces).
func select_faces_using(p: MeshInstance3D, id: String) -> void:
	if p == null or not (_meta(p, "eco") is Dictionary):
		_say("Faces are selected on an ECurve object in Edit mode.")
		return
	var faces := MAT.faces_using(p.get_meta("eco"), id)
	p.set_meta("ec_sel_faces", faces)
	if ed.has_method("ec_select_faces"):
		ed.call("ec_select_faces", p, faces)
	_say("%d face%s wearing %s selected." % [faces.size(), "" if faces.size() == 1 else "s", id])


## A library material dropped on the view at `at`: given to the face under it (an ECO's: that face, or the selection
## if the face is in it), else in place of the material under it on that object.
func drop_on_view(at: Vector2, id: String) -> void:
	var hit: Array = ed.mat_tools.surface_at(at) if ed.get("mat_tools") else []
	if hit.is_empty():
		_say("Drop a material on an ECurve object.")
		return
	var p: MeshInstance3D = hit[0]
	if not is_ec(p):
		_say("Drop a material on an ECurve object.")
		return
	var info := face_at(p, int(hit[1]), int(hit[2]))
	if p != ed.part and ed.has_method("select_part"):
		ed.select_part(p)
	var eco: Variant = _meta(p, "eco")
	if eco is Dictionary and info["face"] >= 0:
		var sel := selected_faces(p)
		var faces: Variant = sel if sel.has(int(info["face"])) else [int(info["face"])]
		_set_eco_step(p, eco, MAT.assign_faces(eco, faces, id), "Material " + id)
		return
	picked = MAT.id_of(int(info["number"]))
	_part_mats = materials_of(p)
	assign_to(p, id)


## The face (CUSTOM0.z) and material number (CUSTOM0.x) of triangle `tri` (Mesh.get_faces order) of surface `s`.
static func face_at(p: MeshInstance3D, s: int, tri: int) -> Dictionary:
	var m := p.mesh
	var before := 0
	for i in s:
		var a := m.surface_get_arrays(i)
		var ix: Variant = a[Mesh.ARRAY_INDEX]
		before += ((ix as PackedInt32Array).size() if ix is PackedInt32Array else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	var arr := m.surface_get_arrays(s)
	var t := tri - before
	var ix2: Variant = arr[Mesh.ARRAY_INDEX]
	var v := (ix2 as PackedInt32Array)[t * 3] if ix2 is PackedInt32Array and t * 3 < (ix2 as PackedInt32Array).size() else t * 3
	var c0: Variant = arr[Mesh.ARRAY_CUSTOM0]
	if not (c0 is PackedFloat32Array) or v * 4 + 2 >= (c0 as PackedFloat32Array).size():
		return {"face": -1, "number": 0}
	return {"face": int((c0 as PackedFloat32Array)[v * 4 + 2] + 0.5), "number": int((c0 as PackedFloat32Array)[v * 4] + 0.5)}


# --- the library ---------------------------------------------------------------------------------------------

func library_ids(family: String, words := "") -> PackedStringArray:
	var ids := PackedStringArray()
	match family:
		"model": ids = _part_mats
		"game": ids = MAT.game_ids()
		"mine": ids = MAT.mine_ids()
		_:
			ids = MAT.all_ids()
	var out := PackedStringArray()
	for id in ids:
		if id.begins_with("test.") or (words != "" and not id.containsn(words)):
			continue
		out.append(id)
	return out


func _library_action(what: String) -> void:
	match what:
		"New":
			var id := _free_id("mine.material")
			var d := MAT.material(id, [MAT.layer("solid", {}, {"color": Color(0.7, 0.7, 0.7)})], "opaque", {"albedo": Color(0.7, 0.7, 0.7)})
			_define_step(d, "New material")
			pick(id)
		"Duplicate":
			var d: Dictionary = MAT.def_of(picked).duplicate(true)
			d["id"] = _free_id("mine." + picked.get_slice(".", 1 if picked.contains(".") else 0))
			d["name"] = str(d["id"]).get_slice(".", 1)
			_define_step(d, "Duplicate material")
			pick(d["id"])
		"Delete":
			var id := picked
			var before: Dictionary = MAT.def_of(id).duplicate(true)
			var gone := func():
				MAT.undefine(id)
				_cards_due = true
			gone.call()
			_step("Delete material", func():
				MAT.define(before)
				_cards_due = true, gone)
			_say("%s %s." % [id, "deleted" if id.begins_with("mine.") else "back to the game's look"])
		"Rename":
			pass   # (the browser asks for the name: rename_mine)
		"Save":
			var path := EditTarget.write_path(MAT.MINE_PATH) if EditTarget.writable() else ""
			var err := MAT.save_mine(path) if path != "" else ERR_UNAVAILABLE
			_say("Your materials saved." if err == OK else "Not saved: " + error_string(err))


## Your material `old` renamed `nm` (the id "mine.<nm>"): its definition under the new id, the object's faces following; one undo step.
func rename_mine(old: String, nm: String) -> void:
	nm = nm.strip_edges().replace(" ", "_")
	var nid := "mine." + nm
	if nm == "" or not MAT.mine_ids().has(old) or MAT.all_ids().has(nid):
		_say("Not renamed.")
		return
	var d: Dictionary = MAT.def_of(old).duplicate(true)
	var before := d.duplicate(true)
	d["id"] = nid
	d["name"] = nm
	var p := _part()
	var eco: Variant = _meta(p, "eco")
	var after: Variant = MAT.replace(eco, old, nid) if eco is Dictionary else null
	MAT.define(d)
	MAT.undefine(old)
	if after is Dictionary:
		_set_eco_step(p, eco, after, "Rename material")
	else:
		_step("Rename material", func():
			MAT.define(before)
			MAT.undefine(nid)
			_redraw(), func():
			MAT.define(d)
			MAT.undefine(old)
			_redraw())
	pick(nid)


func _free_id(base: String) -> String:
	var known := MAT.all_ids()
	var id := base
	var n := 2
	while known.has(id) or MAT.mine_ids().has(id):
		id = "%s_%d" % [base, n]
		n += 1
	return id


# --- editing ---------------------------------------------------------------------------------------------------

## Material `id` picked: its stack shown, previewed.
func pick(id: String) -> void:
	if id == "":
		return
	picked = id
	_serial += 1
	_title.text = id
	_cards_due = true
	_update_preview()


## The picked material's definition (a copy to change).
func current() -> Dictionary:
	return MAT.def_of(picked).duplicate(true)


## `d` becomes the picked material's definition: one undo step (`tag`: a slider dragged - one step while it moves);
## `rebuild`: the cards made again (a layer added, moved, its kind...).
func edit(d: Dictionary, what: String, tag := "", rebuild := false) -> void:
	var before := current()
	var id := picked
	var put := func(x: Dictionary, again: bool):
		MAT.define(x)
		_update_preview()
		_redraw()
		_part_key = ""   # (the swatches' colours)
		if again:
			_cards_due = true
	put.call(d, rebuild)
	_step(what, func(): put.call(before, true), func(): put.call(d, true), "%d|%s|%s" % [_serial, id, tag] if tag != "" else "")


func _define_step(d: Dictionary, what: String) -> void:
	var id := str(d["id"])
	var had: Variant = MAT.def_of(id).duplicate(true) if MAT.mine_ids().has(id) else null
	MAT.define(d)
	_redraw()
	_step(what, func():
		if had is Dictionary:
			MAT.define(had)
		else:
			MAT.undefine(id)
		_redraw()
		pass, func():
		MAT.define(d)
		_redraw()
		pass)


## The view drawn again (it draws on request: a material's change shown at once, not at the next turn of the view).
func _redraw() -> void:
	if ed and is_instance_valid(ed) and ed.get("view") != null and is_instance_valid(ed.view):
		ed.view.request()


## One undo step on the editor's stacks (MaterialTools._step: a tag repeated replaces the last step's redo).
func _step(what: String, undo_it: Callable, redo_it: Callable, tag := "") -> void:
	if ed and ed.get("mat_tools") and ed.mat_tools.has_method("_step"):
		ed.mat_tools._step(what, undo_it, redo_it, tag)
	elif ed and ed.has_method("_push"):
		ed._push(what, undo_it, redo_it)


func _say(t: String) -> void:
	if ed and ed.has_method("_say"):
		ed._say(t)


# --- the stack's cards ---------------------------------------------------------------------------------------

func _fill_cards() -> void:
	UI.clear(_stack)
	var d := current()
	_stack.add_child(_base_card(d))
	var layers: Array = d.get("layers", [])
	for i in range(layers.size() - 1, -1, -1):   # (the top layer first, as a stack reads)
		_stack.add_child(_layer_card(d, i))
	var add := MenuButton.new()
	add.name = "AddLayer"
	add.text = "Add layer"
	add.icon = EditorIcons.get_icon("add")
	add.add_theme_font_size_override("font_size", 14)
	add.flat = false
	add.tooltip_text = EditorIcons.tip("Add layer", "", "A new layer on top of the stack (8 at most).")
	add.disabled = layers.size() >= MAT.MAX_LAYERS
	var pop := add.get_popup()
	pop.add_theme_font_size_override("font_size", 14)
	for k in range(1, MAT.KINDS.size()):
		var kind: String = MAT.KINDS[k]
		pop.add_icon_item(_kind_icon(kind), kind.capitalize(), k)
	pop.id_pressed.connect(func(k: int):
		var nd := current()
		(nd["layers"] as Array).append(MAT.layer(MAT.KINDS[k]))
		edit(nd, "Add layer", "", true))
	_stack.add_child(add)


func _kind_icon(kind: String) -> Texture2D:
	var t := EditorIcons.get_icon(str(KIND_ICONS.get(kind, "paint")))
	return t if t else EditorIcons.get_icon("paint")


func _card_box() -> Array:
	var pc := PanelContainer.new()
	UI.light_panel(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	pc.add_child(v)
	return [pc, v]


func _base_card(d: Dictionary) -> Control:
	var cb := _card_box()
	var v: VBoxContainer = cb[1]
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(UI.label("Base", 14, NeonTheme.HEAD))
	var fam := OptionButton.new()
	fam.add_theme_font_size_override("font_size", 14)
	fam.add_item("Opaque")
	fam.add_item("Glass")
	fam.select(1 if str(d.get("family", "opaque")) == "glass" else 0)
	fam.tooltip_text = EditorIcons.tip("Family", "", "Opaque, or see-through (its alpha).")
	fam.item_selected.connect(func(i):
		var nd := current()
		nd["family"] = "glass" if i == 1 else "opaque"
		edit(nd, "Material family"))
	h.add_child(fam)
	var b: Dictionary = d.get("base", {})
	v.add_child(_colour_row("Colour", b.get("albedo", Color(0.5, 0.5, 0.5)), func(c):
		var nd := current()
		nd["base"]["albedo"] = c
		edit(nd, "Base colour", "albedo")))
	for k: Array in [["metal", "Metal", 0.0, 1.0], ["rough", "Roughness", 0.0, 1.0], ["emit", "Glow", 0.0, 10.0], ["alpha", "Alpha", 0.0, 1.0]]:
		var key := str(k[0])
		v.add_child(_num_row(str(k[1]), float(b.get(key, 0.0)), float(k[2]), float(k[3]), func(x):
			var nd := current()
			nd["base"][key] = x
			edit(nd, "Base " + key, key), _base_default(picked, key)))
	v.add_child(_colour_row("Glow colour", b.get("emit_color", Color(1, 1, 1)), func(c):
		var nd := current()
		nd["base"]["emit_color"] = c
		edit(nd, "Glow colour", "emit_color")))
	var fl := HBoxContainer.new()
	v.add_child(fl)
	var flags: Dictionary = d.get("flags", {})
	for f in MAT.FLAGS:
		var c := CheckBox.new()
		c.text = str(f).capitalize()
		c.add_theme_font_size_override("font_size", 14)
		c.button_pressed = bool(flags.get(f, false))
		c.tooltip_text = EditorIcons.tip(str(f).capitalize(), "", {"sway": "Banners stirring (the palette's sway).", "wind": "Leaves in the wind.", "clean": "Never worn (characters).", "night": "Lit only at night (a town's windows).", "day_fold": "Folded away by day.", "lamp": "A lamp: lit at night."}.get(f, str(f).capitalize()))
		c.toggled.connect(func(on):
			var nd := current()
			if on:
				nd["flags"][f] = true
			else:
				(nd["flags"] as Dictionary).erase(f)
			edit(nd, "Material " + str(f)))
		fl.add_child(c)
	return cb[0]


func _layer_card(d: Dictionary, i: int) -> Control:
	var L: Dictionary = d["layers"][i]
	var kind := str(L.get("kind", "solid"))
	var cb := _card_box()
	var v: VBoxContainer = cb[1]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	v.add_child(h)
	var fold := Button.new()
	var folded := bool(_folded.get("%s|%d" % [picked, i], true))
	EditorIcons.small(fold, "next" if folded else "down", EditorIcons.tip("Fold", "", "Its parameters shown or hidden."), 24)
	fold.pressed.connect(func():
		_folded["%s|%d" % [picked, i]] = not folded
		_cards_due = true)
	h.add_child(fold)
	var ic := TextureRect.new()
	ic.texture = _kind_icon(kind)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	h.add_child(ic)
	var nm := UI.label(kind.capitalize(), 14, NeonTheme.TEXT)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	h.add_child(nm)
	var eye := Button.new()
	EditorIcons.small(eye, "visible" if bool(L.get("on", true)) else "eye_off", EditorIcons.tip("Shown", "", "The layer on or off."), 24)
	eye.pressed.connect(func(): _layer_set(i, "on", not bool(L.get("on", true)), "Layer shown", "", true))
	h.add_child(eye)
	var blend := OptionButton.new()
	blend.add_theme_font_size_override("font_size", 14)
	blend.get_popup().add_theme_font_size_override("font_size", 14)
	for bl in MAT.BLENDS:
		blend.add_item(str(bl).capitalize())
	blend.select(maxi(MAT.BLENDS.find(str(L.get("blend", "mix"))), 0))
	blend.tooltip_text = EditorIcons.tip("Blend", "", "How it goes over what's under it (Height: only its relief).")
	blend.item_selected.connect(func(b): _layer_set(i, "blend", MAT.BLENDS[b], "Layer blend"))
	h.add_child(blend)
	var op := HSlider.new()
	op.min_value = 0.0
	op.max_value = 1.0
	op.step = 0.01
	op.value = float(L.get("opacity", 1.0))
	op.custom_minimum_size.x = 56
	op.tooltip_text = EditorIcons.tip("Opacity", "", "How much of it shows.")
	op.value_changed.connect(func(x): _layer_set(i, "opacity", x, "Layer opacity", "op%d" % i))
	h.add_child(op)
	for mv: Array in [["up", 1, "Up the stack (over the one above)."], ["down", -1, "Down the stack."]]:
		var mb := Button.new()
		EditorIcons.small(mb, str(mv[0]), EditorIcons.tip(str(mv[0]).capitalize(), "", str(mv[2])), 24)
		var j: int = i + int(mv[1])
		mb.disabled = j < 0 or j >= (d["layers"] as Array).size()
		mb.pressed.connect(func():
			var nd := current()
			var ls: Array = nd["layers"]
			var t: Variant = ls[i]
			ls[i] = ls[j]
			ls[j] = t
			edit(nd, "Layer moved", "", true))
		h.add_child(mb)
	var menu := MenuButton.new()
	menu.icon = EditorIcons.get_icon("menu")
	menu.flat = false
	menu.tooltip_text = EditorIcons.tip("Layer", "", "Duplicate or delete it.")
	menu.get_popup().add_theme_font_size_override("font_size", 14)
	menu.get_popup().add_icon_item(EditorIcons.get_icon("duplicate"), "Duplicate", 0)
	menu.get_popup().add_icon_item(EditorIcons.get_icon("delete"), "Delete", 1)
	menu.get_popup().id_pressed.connect(func(k: int):
		var nd := current()
		var ls: Array = nd["layers"]
		if k == 0 and ls.size() < MAT.MAX_LAYERS:
			ls.insert(i + 1, (ls[i] as Dictionary).duplicate(true))
		elif k == 1:
			ls.remove_at(i)
		edit(nd, "Layer " + ("duplicated" if k == 0 else "deleted"), "", true))
	h.add_child(menu)
	if folded:
		return cb[0]
	# the body: colours, parameters, channels, the mask
	v.add_child(_colour_row("Colour", L.get("color", Color(1, 1, 1)), func(c): _layer_set(i, "color", c, "Layer colour", "c%d" % i)))
	if kind in SECOND_COLOUR:
		v.add_child(_colour_row("Colour 2", L.get("color2", Color(0, 0, 0)), func(c): _layer_set(i, "color2", c, "Layer colour", "c2%d" % i)))
	var p: Dictionary = L.get("params", {})
	var dflt: Dictionary = MAT.DEFAULTS.get(kind, {})
	for pn: String in MAT.PARAMS.get(kind, []):
		var val := float(p.get(pn, dflt.get(pn, 0.0)))
		var labels := _choices(kind, pn)
		if not labels.is_empty():
			var off := 2 if kind == "frieze" and pn == "index" else (1 if kind == "emblem" and pn == "index" else 0)
			v.add_child(_choice_row(pn.capitalize(), labels, int(round(val)) + off, func(k): _param_set(i, pn, float(k - off))))
		else:
			var rg := _param_range(val, float(dflt.get(pn, 0.0)))
			v.add_child(_num_row(pn.capitalize(), val, rg.x, rg.y, func(x): _param_set(i, pn, x, true), _layer_default(picked, i, kind, pn)))
	var chr := HFlowContainer.new()
	v.add_child(chr)
	var chans: Array = L.get("channels", ["albedo"])
	for c in MAT.CHANNELS:
		var cbx := CheckBox.new()
		cbx.text = str(c).capitalize()
		cbx.add_theme_font_size_override("font_size", 14)
		cbx.button_pressed = chans.has(c)
		cbx.tooltip_text = EditorIcons.tip(str(c).capitalize(), "", "Whether the layer writes this channel.")
		cbx.toggled.connect(func(on):
			var nd := current()
			var ch: Array = nd["layers"][i].get("channels", [])
			if on and not ch.has(c):
				ch.append(c)
			elif not on:
				ch.erase(c)
			nd["layers"][i]["channels"] = ch
			edit(nd, "Layer channels"))
		chr.add_child(cbx)
	v.add_child(_mask_card(i, L.get("mask")))
	return cb[0]


func _choices(kind: String, pn: String) -> Array:
	if pn == "coord":
		return GRADIENT_COORDS if kind == "gradient" else (STRIPE_COORDS if kind == "stripes" else CHOICES["coord"])
	if pn == "style" and STYLES.has(kind):
		return STYLES[kind]
	if pn == "index" and kind == "emblem":
		return EMBLEMS
	if pn == "index" and kind == "frieze":
		return FRIEZES
	if CHOICES.has(pn) and pn != "coord":
		return CHOICES[pn] if (pn != "mode" or kind == "gradient") and (pn != "type" or kind == "noise") else []
	return []


func _mask_card(i: int, m: Variant) -> Control:
	var cb := _card_box()
	var v: VBoxContainer = cb[1]
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(UI.label("Mask", 14, NeonTheme.TEXT_DIM))
	var kinds := ["none"] + MAT.MASK_KINDS
	var mk := str((m as Dictionary).get("kind", "none")) if m is Dictionary else "none"
	var ob := OptionButton.new()
	ob.add_theme_font_size_override("font_size", 14)
	ob.get_popup().add_theme_font_size_override("font_size", 14)
	var mask_names := {"solid": "Facing up", "gradient": "Height", "wear": "Grime"}
	for k in kinds:
		ob.add_item(str(mask_names.get(k, str(k).capitalize())))
	ob.select(maxi(kinds.find(mk), 0))
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.tooltip_text = EditorIcons.tip("Mask", "", "Where the layer shows: everywhere, or by a shape, noise, height, facing.")
	ob.item_selected.connect(func(k):
		var nd := current()
		nd["layers"][i]["mask"] = null if k == 0 else MAT.mask(kinds[k], 0.5, 0.1)
		edit(nd, "Layer mask", "", true))
	h.add_child(ob)
	if not (m is Dictionary):
		return cb[0]
	var inv := CheckBox.new()
	inv.text = "Invert"
	inv.add_theme_font_size_override("font_size", 14)
	inv.button_pressed = bool(m.get("invert", false))
	inv.tooltip_text = EditorIcons.tip("Invert", "", "The mask turned inside out.")
	inv.toggled.connect(func(on):
		var nd := current()
		nd["layers"][i]["mask"]["invert"] = on
		edit(nd, "Mask inverted"))
	h.add_child(inv)
	var mp: Array = m.get("params", [0.0, 0.0])
	for k in 2:
		var mv := float(mp[k]) if k < mp.size() else 0.0
		var mr := _param_range(mv, 0.0)
		v.add_child(_num_row("Value %d" % (k + 1), mv, mr.x, mr.y, func(x):
			var nd := current()
			var pp: Array = nd["layers"][i]["mask"].get("params", [0.0, 0.0])
			while pp.size() < 2:
				pp.append(0.0)
			pp[k] = x
			nd["layers"][i]["mask"]["params"] = pp
			edit(nd, "Mask", "m%d%d" % [i, k])))
	return cb[0]


func _layer_set(i: int, key: String, value: Variant, what: String, tag := "", rebuild := false) -> void:
	var nd := current()
	nd["layers"][i][key] = value
	edit(nd, what, tag, rebuild)


func _param_set(i: int, pn: String, x: float, drag := false) -> void:
	var nd := current()
	var p: Dictionary = nd["layers"][i].get("params", {})
	p[pn] = x
	nd["layers"][i]["params"] = p
	edit(nd, "Layer " + pn, "p%d%s" % [i, pn] if drag else "")


func _row(label: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 4)
	var l := UI.label(label, 14, NeonTheme.TEXT)
	l.custom_minimum_size.x = 92
	l.clip_text = true
	r.add_child(l)
	return r


## A number: a slider for quick edits (the user, 2026-12-10: "make material properties into sliders for quick edits")
## and a field to type it exactly (past the slider's ends too); the material changes live as it moves.
## `dflt` (not NAN): a reset button puts it back to that (the user, 2026-12-10: "add also buttons for reseting them to
## their default values") - the material as it ships, else the layer kind's default.
func _num_row(label: String, val: float, lo: float, hi: float, on_change: Callable, dflt := NAN) -> Control:
	var r := _row(label)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.001
	s.allow_greater = true
	s.allow_lesser = true
	s.value = val
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.tooltip_text = EditorIcons.tip(label, "", "Drag for a quick change; the material changes live.")
	var f := LineEdit.new()
	f.custom_minimum_size.x = 64
	f.add_theme_font_size_override("font_size", 14)
	f.text = "%.3f" % val
	f.tooltip_text = EditorIcons.tip(label, "", "Type an exact value (Enter).")
	s.value_changed.connect(func(x: float):
		f.text = "%.3f" % x
		on_change.call(x))
	f.text_submitted.connect(func(t: String):
		if t.is_valid_float():
			s.value = float(t)   # (past the ends too: allow_greater / allow_lesser)
		f.text = "%.3f" % s.value)
	r.add_child(s)
	r.add_child(f)
	if not is_nan(dflt):
		var rb := Button.new()
		rb.name = "Reset"
		EditorIcons.small(rb, "undo", EditorIcons.tip("Reset " + label, "", "Back to its default: %.3f." % dflt))
		rb.pressed.connect(func(): s.value = dflt)
		r.add_child(rb)
	return r


## Base setting `key` of material `id` as it ships (a material of your own: the usual values).
static func _base_default(id: String, key: String) -> float:
	var b: Variant = MAT.builtin(id).get("base") if MAT.builtin(id) is Dictionary else null
	if b is Dictionary and (b as Dictionary).has(key):
		return float(b[key])
	return float({"metal": 0.0, "rough": 0.5, "emit": 0.0, "alpha": 1.0}.get(key, 0.0))


## Layer `i`'s parameter `pn` (kind `kind`) as the material ships, else the kind's default.
static func _layer_default(id: String, i: int, kind: String, pn: String) -> float:
	var ls: Variant = MAT.builtin(id).get("layers") if MAT.builtin(id) is Dictionary else null
	if ls is Array and i < (ls as Array).size() and (ls[i] as Dictionary).get("kind", "") == kind:
		var pp: Variant = (ls[i] as Dictionary).get("params", {})
		if pp is Dictionary and (pp as Dictionary).has(pn):
			return float(pp[pn])
	return float((MAT.DEFAULTS.get(kind, {}) as Dictionary).get(pn, 0.0))


## A layer parameter's slider range: 0..1 for the usual 0..1 knobs, else wide enough for its value and default (a
## negative one both sides of zero).
static func _param_range(val: float, dflt: float) -> Vector2:
	if val >= 0.0 and val <= 1.0 and dflt >= 0.0 and dflt <= 1.0:
		return Vector2(0.0, 1.0)
	var span := maxf(1.0, maxf(absf(val), absf(dflt)) * 2.0)
	return Vector2(-span if val < 0.0 or dflt < 0.0 else 0.0, span)


func _choice_row(label: String, labels: Array, at: int, on_pick: Callable) -> Control:
	var r := _row(label)
	var ob := OptionButton.new()
	ob.add_theme_font_size_override("font_size", 14)
	ob.get_popup().add_theme_font_size_override("font_size", 14)
	for t in labels:
		ob.add_item(str(t))
	ob.select(clampi(at, 0, labels.size() - 1))
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.tooltip_text = EditorIcons.tip(label, "", "Pick one; the material changes live.")
	ob.item_selected.connect(on_pick)
	r.add_child(ob)
	return r


## A colour: a picker and a palette-slot drop-down ("Colour" = the picker's own; a slot = the palette's colour).
func _colour_row(label: String, c: Variant, on_change: Callable) -> Control:
	var r := _row(label)
	var slot := str(c).substr(2) if c is String and (c as String).begins_with("p:") else ""
	var pick_b := ColorPickerButton.new()
	pick_b.custom_minimum_size = Vector2(56, 26)
	var code := MAT.colour_code(c)
	pick_b.color = MAT.palette_of(pal[0], pal[1]).get(slot, Color(0.5, 0.5, 0.5)) if slot != "" else Color(code.r, code.g, code.b)
	pick_b.disabled = slot != ""
	pick_b.tooltip_text = EditorIcons.tip(label, "", "Its colour (a palette slot: the palette's, set per empire / town / character).")
	pick_b.color_changed.connect(func(x): on_change.call(Color(x.r, x.g, x.b)))
	r.add_child(pick_b)
	var ob := OptionButton.new()
	ob.add_theme_font_size_override("font_size", 14)
	ob.get_popup().add_theme_font_size_override("font_size", 14)
	ob.add_item("Own colour")
	for s in MAT.PALETTE:
		ob.add_item("Palette: " + str(s).replace("_", " "))
	ob.select(MAT.PALETTE.find(slot) + 1 if slot != "" else 0)
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.clip_text = true
	ob.tooltip_text = EditorIcons.tip("Palette slot", "", "Its own colour, or one of the palette's - so each empire's model keeps its colours.")
	ob.item_selected.connect(func(k):
		on_change.call(pick_b.color if k == 0 else "p:" + str(MAT.PALETTE[k - 1]))
		_cards_due = true)
	r.add_child(ob)
	return r


# --- the preview and the palette -----------------------------------------------------------------------------

func _set_palette(key: String) -> void:
	pal = [key.get_slice("|", 0), key.get_slice("|", 1)]
	_update_preview()
	_part_key = ""
	_cards_due = true


func _build_preview(tex: TextureRect) -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(PREVIEW, PREVIEW)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 2.4)
	cam.fov = 40.0
	_vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, -0.6, 0)
	sun.light_energy = 1.5
	_vp.add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.6, 0.7)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	_vp.add_child(env)
	_ball = MeshInstance3D.new()
	_ball.rotation = Vector3(0.3, -0.5, 0)
	_vp.add_child(_ball)
	tex.texture = _vp.get_texture()


## The ball (a quad sphere meshed once, its CUSTOM0 renumbered a material) in the picked palette.
func _update_preview() -> void:
	if _ball == null:
		return
	if _ball_mesh == null:
		_ball_mesh = MESHER.to_mesh(MESHER.mesh_object(K.quad_sphere("ball", 0.8, Transform3D.IDENTITY, 3, {"mats": PackedStringArray(["default"]), "level": 2}), {"lods": false})["surfaces"])
		_ball_id = "default"
	if _ball_id != picked:
		_ball.mesh = recoded(_ball_mesh, MAT.number_of("default"), MAT.number_of(picked))
		_ball_id = picked
	# (the palette picked - unless the material wants another kind: a building's a town's, a character's a skin's)
	var want := MAT.palette_kind_for(picked)
	var kind := str(pal[1]) if want == "hull" or want == str(pal[1]) else want
	var name_ := str(pal[0]) if kind == str(pal[1]) else ("minoa" if kind == "town" else "minoan")
	_ball.material_override = _preview_mat(name_, kind)


func _preview_mat(name_: String, kind: String) -> ShaderMaterial:
	if MAT.is_glass(picked):
		return MAT.palette_mat(name_, "glass" if kind == "hull" else kind + "_glass")
	return MAT.palette_mat(name_, kind)


# --- what the selection is about (Tools > Materials shows only this; "Edit material" opens the full editor) ------
# State in metas (live reload: no new member variables): "mat_full" (the full editor open), "focus_sig" (the
# selection's signature - the view is rebuilt only when it changes), "focus_ids" (the materials shown).

## The selected faces (Edit mode), when the object's ECO tells their materials.
func _sel_faces(p: MeshInstance3D) -> PackedInt32Array:
	var ct: Variant = ed.get("curve_tools") if ed else null
	if ct != null and not bool(ct.get("ec_edit")):
		return PackedInt32Array()
	if not (_meta(p, "eco") is Dictionary):
		return PackedInt32Array()
	if ct != null and p != null and (ct as Object).has_method("sel_of"):   # (Edit mode's own selection - the copy in a meta went stale)
		return PackedInt32Array(((ct as Object).call("sel_of", p) as Dictionary).get("f", PackedInt32Array()))
	return selected_faces(p)


## The materials of faces `fs` of `eco`: id -> faces.
static func _faces_by_material(eco: Dictionary, fs: PackedInt32Array) -> Dictionary:
	var mats := PackedStringArray(eco.get("mats", PackedStringArray()))
	if mats.is_empty():
		mats.append("default")
	var fm := PackedInt32Array(eco.get("fm", PackedInt32Array()))
	fm.append_array(PackedInt32Array(eco.get("ngm", PackedInt32Array())))   # (the knife's triangles and n-gons after the quads)
	var out := {}
	for f in fs:
		var id := str(mats[clampi(fm[f] if f >= 0 and f < fm.size() else 0, 0, mats.size() - 1)])
		if not out.has(id):
			out[id] = 0
		out[id] += 1
	return out


static func _source_of(p: MeshInstance3D) -> Material:
	var src: Variant = _meta(p, "ec_source")
	return (src as Dictionary).get("material") as Material if src is Dictionary else null


static func source_name(m: Material) -> String:
	if m == null:
		return ""
	if m.resource_name != "":
		return m.resource_name
	if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.resource_path != "":
		return (m as ShaderMaterial).shader.resource_path.get_file()
	return m.resource_path.get_file() if m.resource_path != "" else m.get_class()


## The signature of what's selected: object, mode, faces and their materials (checked each frame - cheap).
func _focus_sig(p: MeshInstance3D) -> String:
	var eco: Variant = _meta(p, "eco")
	var fs := _sel_faces(p)
	var fm_h := 0
	var mats_h := 0
	if eco is Dictionary:
		fm_h = hash(PackedInt32Array((eco as Dictionary).get("fm", PackedInt32Array())))
		mats_h = ",".join(PackedStringArray((eco as Dictionary).get("mats", PackedStringArray()))).hash()
	return "%d|%d|%d|%d|%d|%d|%s" % [p.get_instance_id() if p else 0, p.mesh.get_instance_id() if p and p.mesh else 0,
		hash(fs), fm_h, mats_h, 1 if has_meta("mat_full") and bool(get_meta("mat_full")) else 0, pal[0]]


func _focus_tick(p: MeshInstance3D) -> void:
	var sig := _focus_sig(p)
	var fv := get_node_or_null("Focus")
	if fv != null and str(get_meta("focus_sig", "")) == sig:
		return
	set_meta("focus_sig", sig)
	_focus_build(p)


## The editor is always open now (the user, 2026-12-10: "i dont want an edit material button put everything in that panel").
func _full() -> bool:
	return true


func _focus_build(p: MeshInstance3D) -> void:
	var fv: VBoxContainer = get_node_or_null("Focus")
	if fv == null:
		fv = VBoxContainer.new()
		fv.name = "Focus"
		fv.add_theme_constant_override("separation", 6)
		add_child(fv)
		move_child(fv, 0)
	UI.clear(fv)
	var top: Control = find_child("Preview", true, false).get_parent()
	_wire_preview(find_child("Preview", true, false))
	_drop_legacy(fv, top)
	var full := _full()
	var src := _source_of(p)
	var eco: Variant = _meta(p, "eco")
	var fs := _sel_faces(p)
	var ids := PackedStringArray()
	# the editor's own controls: shown only in the full editor (an ECurve material's, not a converted source's)
	for c in get_children():
		if c is Control and c != fv:
			c.visible = full and src == null
	if p == null or not is_ec(p):
		top.visible = false
		set_meta("focus_ids", ids)
		return
	(top.get_child(1) as Control).visible = src == null   # (the palette and the title - an ECurve material's)
	if src != null:
		fv.add_child(_source_entry(src, true))
		_ball_preview_source(src)
		top.visible = true
		set_meta("focus_ids", PackedStringArray(["@source"]))
		return
	# A face has one material (the user, 2026-12-10): the last selected face's, and how many of the selected wear it;
	# nothing with no face selected.
	var counts := {}
	if eco is Dictionary and not fs.is_empty():
		var last := PackedInt32Array([fs[fs.size() - 1]])
		var id0: String = _faces_by_material(eco, last).keys()[0]
		counts[id0] = int(_faces_by_material(eco, fs).get(id0, 1))
	for id in counts:
		ids.append(id)
	set_meta("focus_ids", ids)
	top.visible = not ids.is_empty()
	if not ids.is_empty() and not ids.has(picked):
		pick(ids[0])
	elif not ids.is_empty():
		_update_preview()   # (always the ball in this material - not the source material a converted object left on it)
	var compact := fs.is_empty()
	var pc := MAT.palette_of(pal[0], pal[1])
	for id in ids:
		fv.add_child(_entry(id, int(counts[id]), eco, compact, pc))


func _info(text: String, col := NeonTheme.TEXT_DIM) -> Label:
	var l := UI.label(text, 14, col)
	l.clip_text = true
	return l


func _entry(id: String, sel_n: int, eco: Variant, compact: bool, pc: Dictionary) -> Control:
	var d := MAT.def_of(id)
	var box := PanelContainer.new()
	UI.light_panel(box)
	box.set_meta("ec_material", id)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	box.add_child(h)
	# (no swatch button: the preview is always the selected faces' material - the user, 2026-12-10: "remove the button
	# show this material in preview, the material shown should be the material assigned by the face selected")
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 1)
	h.add_child(v)
	var total := MAT.faces_using(eco, id).size() if eco is Dictionary else 0
	var head := UI.label(id, 16, NeonTheme.HEAD)
	head.clip_text = true
	v.add_child(head)
	if compact:
		v.add_child(_info("%d face%s" % [total, "" if total == 1 else "s"] if total > 0 else "an ECurve material"))
	else:
		v.add_child(_info("%s  |  %s  |  %s" % [str(d.get("family", "opaque")).capitalize(), "yours" if MAT.mine_ids().has(id) else "game", "ECurve material"]))
		# (no layer summary: the stack below shows them - the user, 2026-12-10: "no need to show the layer summary info")
		var fl := []
		for f in MAT.FLAGS:
			if bool((d.get("flags", {}) as Dictionary).get(f, false)):
				fl.append(str(f))
		var em := float((d.get("base", {}) as Dictionary).get("emit", 0.0))
		if em > 0.0:
			fl.append("glow %.1f" % em)
		if not fl.is_empty():
			v.add_child(_info(", ".join(fl)))
		v.add_child(_info("%d selected face%s  |  %d on this object" % [sel_n, "" if sel_n == 1 else "s", total]))
	var sb := Button.new()
	sb.name = "SelectUsing"
	EditorIcons.small(sb, "select", EditorIcons.tip("Select faces using it", "", "The object's faces wearing this material, selected."))
	sb.pressed.connect(func(): select_faces_using(_part(), id))
	if compact:
		h.add_child(sb)
	else:
		var row := HBoxContainer.new()
		v.add_child(row)
		row.add_child(sb)
	return box


func _source_entry(m: Material, full: bool) -> Control:
	var box := PanelContainer.new()
	UI.light_panel(box)
	box.name = "SourceEntry"
	var v := VBoxContainer.new()
	box.add_child(v)
	v.add_child(UI.label(source_name(m), 16, NeonTheme.HEAD))
	v.add_child(_info("Converted part's source material  |  " + m.get_class()))
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		v.add_child(_info("%d parameters" % (m as ShaderMaterial).shader.get_shader_uniform_list().size()))
	if not full:
		var eb := Button.new()
		eb.name = "EditMaterial"
		EditorIcons.dress(eb, "knobs", EditorIcons.tip("Edit material", "", "Its shader's parameters."), "Edit material")
		eb.pressed.connect(func():
			set_meta("mat_full", true)
			set_meta("focus_sig", ""))
		v.add_child(eb)
	return box


## The preview ball wearing a converted part's own source material.
func _ball_preview_source(m: Material) -> void:
	if _ball == null:
		return
	_update_preview()
	_ball.material_override = m


## The old library, swatches and Assign row (a running Morpheas made them before the Material browser): removed.
func _drop_legacy(fv: Control, top: Control) -> void:
	var stack := get_node_or_null("Stack")
	if get_node_or_null("Library") == null and get_meta("legacy_gone", false):
		return
	var keep := [fv, top, stack]
	var si := stack.get_index() if stack else -1
	if si > 0 and get_child(si - 1) is Control:
		keep.append(get_child(si - 1))   # (the STACK heading)
	for c in get_children():
		if c is Control and not keep.has(c):
			remove_child(c)
			c.queue_free()
	set_meta("legacy_gone", true)


## The preview: left-drag turns the ball; a click (under 4 px) opens the Material browser.
func _wire_preview(tex: Control) -> void:
	if tex.has_meta("wired"):
		return
	tex.set_meta("wired", true)
	tex.mouse_filter = Control.MOUSE_FILTER_STOP
	tex.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tex.tooltip_text = EditorIcons.tip("Preview", "", "Drag to turn it; click to browse the materials.")
	tex.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				tex.set_meta("press", 0.0)
			elif tex.has_meta("press"):
				var moved := float(tex.get_meta("press"))
				tex.remove_meta("press")
				if moved < 4.0:
					browse()
		elif ev is InputEventMouseMotion and tex.has_meta("press"):
			var r := (ev as InputEventMouseMotion).relative
			tex.set_meta("press", float(tex.get_meta("press")) + r.length())
			if _ball and float(tex.get_meta("press")) >= 4.0:
				_ball.rotate_y(r.x * 0.012)
				_ball.rotate_x(r.y * 0.012))


## The Material browser opened (made when missing).
func browse() -> Control:
	return load("res://scripts/editor/morpheas/morpheas_material_browser.gd").open(self)
