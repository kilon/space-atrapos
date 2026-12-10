@abstract
extends "res://scripts/editor/mesh_editor/me_model.gd"
## MeshEditor 3/7 - files: open, save (over the model's own file or its variant), variants, undo / redo, the status line,
## several parts selected, the shapes and models dropped into the view.
## MeshEditor is one class in a chain of files, each extending the one before (scripts/editor/mesh_editor/):
## me_base < me_model < me_files < me_edit < me_input < me_screen < mesh_editor.gd - the class the scene uses.
## A function may call any in its own file or below; one defined higher up but called lower down is declared
## @abstract at the end of me_base.

const LAYOUT := "user://editor_layout.cfg"
var _auto_btn: Button
var _toolbar: HFlowContainer


func undo() -> void:
	if curve_tools:
		curve_tools._knife_step(true)   # (a knife cut still being finished: its step made first)
		curve_tools._settle_finish()   # (a drag let go still settling: its step made first)
	knife_cancel()
	if curve_tools.active():
		curve_tools.cancel_op()
		curve_tools.stop()
		return
	if not xf.is_empty():
		_cancel_xf()
		return
	var stack := _eundo if mode == "edit" else _undo
	if stack.is_empty():
		_say("Nothing to undo.")
		return
	var e: Dictionary = stack.pop_back()
	(e["undo"] as Callable).call()
	(_eredo if mode == "edit" else _redo).append(e)
	dirty = true
	_say("Undone: " + str(e["name"]))
	_update_ui()


## (The header's Undo / Redo - TalosNav) The steps Undo and Redo would take now, by name - null: none (Edit mode's
## own while editing).
func undo_steps() -> Array:
	var u: Array = _eundo if mode == "edit" else _undo
	var r: Array = _eredo if mode == "edit" else _redo
	return [str(u.back()["name"]) if not u.is_empty() else null, str(r.back()["name"]) if not r.is_empty() else null]


func redo() -> void:
	if curve_tools:
		curve_tools._knife_step(true)   # (a knife cut still being finished: its step made first)
		curve_tools._settle_finish()   # (a drag let go still settling: its step made first)
	knife_cancel()
	var stack := _eredo if mode == "edit" else _redo
	if stack.is_empty():
		_say("Nothing to redo.")
		return
	var e: Dictionary = stack.pop_back()
	(e["redo"] as Callable).call()
	(_eundo if mode == "edit" else _undo).append(e)
	dirty = true
	_say("Redone: " + str(e["name"]))
	_update_ui()


# --- files -------------------------------------------------------------------

## A character's materials as the game uses them: the game merges a character into one surface and
## takes each material's colour - and, edited here, its metal, roughness and glow - from its
## model.json table by name; so the materials edited (or newly given) here are written there (the
## game's copy, or the mod's), and the running game's cache of that character forgotten.
func _write_material_table(res_path: String) -> void:
	var json_path := res_path.get_base_dir() + "/model.json"
	var src := _read_source(res_path, "model.json")
	var d = JSON.parse_string(FileAccess.get_file_as_string(src)) if FileAccess.file_exists(src) else null
	if not d is Dictionary:
		return
	var table: Dictionary = d.get("materials", {})
	var n := 0
	var seen := {}
	for p: MeshInstance3D in parts():
		if p.mesh == null:
			continue
		for i in p.mesh.get_surface_count():
			var m := p.get_surface_override_material(i)
			if m == null:
				m = p.mesh.surface_get_material(i)
			var bm := m as BaseMaterial3D
			if bm == null or bm.resource_name == "" or seen.has(bm.resource_name):
				continue
			seen[bm.resource_name] = true
			if not bm.has_meta("mesh_editor_own") and table.has(bm.resource_name):
				continue   # (not edited, already known: as it was)
			var row: Dictionary = table.get(bm.resource_name, {}).duplicate()
			var c := bm.albedo_color
			row["color"] = [snappedf(c.r, 0.001), snappedf(c.g, 0.001), snappedf(c.b, 0.001)]
			row["metal"] = snappedf(bm.metallic, 0.01)
			row["rough"] = snappedf(bm.roughness, 0.01)
			row["emit"] = snappedf(bm.emission_energy_multiplier if bm.emission_enabled else 0.0, 0.01)
			if not row.has("kind"):
				row["kind"] = "toon"
			table[bm.resource_name] = row
			n += 1
	if n == 0:
		return
	d["materials"] = table
	var f := FileAccess.open(_write_target(res_path, "model.json"), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	var id := res_path.get_file().get_basename()
	CosmosModels.forget(id)
	_say("Saved - and %d material%s into %s (the game's look of it)." % [n, "" if n == 1 else "s", json_path.get_file()])


# --- saving: over the file the model was opened from (its variant, or its own) --------------

const ModelOverride := preload("res://scripts/world/models/model_override.gd")


## Where saving `model_path`'s file `name` (the model's own if none) writes: in a mod, the mod's copy
## (it overrides the game's); in the game, the open variant of its override (art/overrides/; a new
## variant if the original is open) - the original kept as it was. A model new to the game is
## written where it's saved (there's nothing to override).
## Saving writes over the file the model was opened from (as a 3D suite does): the open variant's, else
## the model's own file; a file outside the game's folder as it is. (In a mod: the mod's copy.)
func _write_target(model_path: String, name := "") -> String:
	var file := model_path.get_base_dir().path_join(name) if name != "" else model_path
	if EditTarget.is_mod() and model_path.begins_with("res://"):
		return EditTarget.write_path(file)
	if not model_path.begins_with("res://"):
		return file
	if variant > 0 and variant in ModelOverride.variants(model_path):
		return ModelOverride.file_of(model_path, variant, name)
	variant = 0
	return file


## What `model_path`'s file `name` reads as: the mod's copy, else the open variant's, else the original.
func _read_source(model_path: String, name := "") -> String:
	var file := model_path.get_base_dir().path_join(name) if name != "" else model_path
	if EditTarget.is_mod():
		return EditTarget.read_path(file) if EditTarget.overridden(file) else file
	return ModelOverride.read(model_path, name, variant)


## The model file to open for variant `v`.
func _model_source(res_path: String, v: int) -> String:
	if EditTarget.is_mod():
		return EditTarget.read_path(res_path) if EditTarget.overridden(res_path) else res_path
	return ModelOverride.read(res_path, "", v)


## The variant opening `res_path` means: `v`, or (-1) the active one - none in a mod.
func _variant_to_open(res_path: String, v: int) -> int:
	if EditTarget.is_mod() or res_path == "":
		return 0
	return ModelOverride.active(res_path) if v < 0 else v


func _refresh_variants(res_path := path) -> void:
	_variants = [] if EditTarget.is_mod() or res_path == "" else ModelOverride.variants(res_path)
	_fill_variants()
	fill_variant_browser(res_path)


## The variants' list: Original, then each variant (the latest marked active), the open one picked.
func _fill_variants() -> void:
	if _variant_opt == null:
		return
	_variant_opt.clear()
	_variant_opt.add_item("Original", 0)
	for n in _variants:
		var t := ModelOverride.saved_at(path, n)
		_variant_opt.add_item("Variant %d%s" % [n, "  · active" if n == _variants[-1] else ""], n)
		_variant_opt.set_item_tooltip(_variant_opt.item_count - 1, ("Saved %s" % Time.get_datetime_string_from_unix_time(t, true)) if t > 0 else "Not saved yet: the original's mesh")
	_variant_opt.select(maxi(0, _variant_opt.get_item_index(variant)))
	_variant_state()


func _variant_state() -> void:
	if _variant_opt == null:
		return
	var game := not EditTarget.is_mod() and path != "" and EditTarget.writable()
	_variant_opt.disabled = not game
	(_variant_btns[0] as Button).disabled = not game
	(_variant_btns[1] as Button).disabled = not game or model == null
	(_variant_btns[2] as Button).disabled = not game or variant <= 0


## The running game's copies of `res_path` forgotten: it draws the active variant (or the original).
func _forget_game(res_path: String) -> void:
	ModelOverride.forget(res_path)
	if MeshIO.is_character(res_path):
		var id := res_path.get_file().get_basename()
		Stage3D._scenes.erase(id)
		CosmosModels.forget(id)


## Opens variant `n` of the open model (0 - the original).
func open_variant(n: int) -> void:
	if n == variant or path == "":
		_fill_variants()
		return
	_ask_unsaved(func(): _open(path, n))
	_fill_variants.call_deferred()   # (kept on the open one till the other is in)


## A new variant starting from the original: the latest, so the game uses it.
func add_variant() -> void:
	if path == "" or EditTarget.is_mod():
		return
	_ask_unsaved(func():
		var n := ModelOverride.add(path)
		_forget_game(path)
		dirty = false
		open_now(path, n)
		_fill_files()
		_update_ui()
		_say("Variant %d of %s: from the original - the active one now. Save to keep your edits in it." % [n, path.get_file()]))


## The open variant - unsaved edits and all - copied as a new variant (the latest: the game uses it).
func duplicate_variant() -> void:
	if path == "" or model == null or EditTarget.is_mod():
		return
	var from := variant
	variant = ModelOverride.add(path, from)
	if write_to(path) == OK:
		_say("Variant %d: a copy of %s - the active one now." % [variant, "the original" if from <= 0 else "variant %d" % from])


## The open variant deleted (asks first); the active one (or the original) opened.
func erase_variant(ask := true) -> void:
	if path == "" or variant <= 0 or EditTarget.is_mod():
		return
	var go := func():
		var gone := variant
		ModelOverride.erase(path, gone)
		_forget_game(path)
		dirty = false
		open_now(path)
		_fill_files()
		_update_ui()
		_say("Variant %d erased - %s." % [gone, ("variant %d is active" % variant) if variant > 0 else "the game uses the original"])
	if ask:
		UI.confirm(self, "ERASE THE VARIANT", "Delete variant %d of %s?%s" % [variant, path.get_file(), "\nIt's the active one: the game goes back to %s." % (("variant %d" % _variants[-2]) if _variants.size() > 1 else "the original") if variant == _variants.back() else ""], go, "Erase", "Keep")
	else:
		go.call()


## The open model has an override (or, in a mod, the mod's copy).
func has_override() -> bool:
	if path == "":
		return false
	return EditTarget.overridden(path) if EditTarget.is_mod() else ModelOverride.has(path)


## Revert to the original: every variant of the override (in a mod, the mod's copies) deleted, the
## original opened again, the running game's copies of it forgotten - it draws the original again.
func revert_to_original(ask := true) -> void:
	if not has_override():
		_say("This model has no override - it's the original.")
		return
	var many := ModelOverride.variants(path).size() if not EditTarget.is_mod() else 1
	var go := func():
		if EditTarget.is_mod():
			for p in [path, path.get_base_dir() + "/model.json"]:
				if FileAccess.file_exists(EditTarget.write_path(p)) and (p == path or MeshIO.is_character(path)):
					DirAccess.remove_absolute(EditTarget.write_path(p))
		else:
			for n in ModelOverride.variants(path):
				ModelOverride.erase(path, n)
		_forget_game(path)
		dirty = false
		var was := path
		open_now(was, 0)
		_fill_files()
		_update_ui()
		_say("Back to the original %s (the override deleted)." % was.get_file())
	if ask:
		UI.confirm(self, "REVERT TO THE ORIGINAL", "Delete your saved changes to %s%s and go back to the original?" % [path.get_file(), "" if many <= 1 else " - all %d variants -" % many], go, "Revert", "Keep")
	else:
		go.call()


func _start_scan() -> void:
	if _scan_task >= 0:
		return
	var root := EditTarget.root() if EditTarget.is_mod() else ""
	_scan_out = []
	_scan_task = WorkerThreadPool.add_task(func(): _scan_out = [MeshIO.scan(root)], false, "ECurves editor: scan")


## The models list as "icons" (a picture of each, its name under it) or "details" (paths).
func set_list_view(v: String) -> void:
	list_view = v
	for k in _view_btns:
		(_view_btns[k] as Button).set_pressed_no_signal(k == v)
	if v == "icons":
		_files.icon_mode = ItemList.ICON_MODE_TOP
		_files.max_columns = 0
		_files.fixed_icon_size = Vector2i(72, 72)
		_files.fixed_column_width = 84
		_files.same_column_width = true
	else:
		_files.icon_mode = ItemList.ICON_MODE_LEFT
		_files.max_columns = 1
		_files.fixed_icon_size = Vector2i(28, 28)
		_files.fixed_column_width = 0
		_files.same_column_width = false
	var c := ConfigFile.new()
	c.load(LAYOUT)
	c.set_value("mesh", "list_view", v)
	c.save(LAYOUT)
	_fill_files()
	if host != null and host.has_method("ecurves_list_view"):
		host.ecurves_list_view(v)   # (the host's lists in the browser: the same view)


var list_view := "icons"
var _view_btns := {}
var _thumbs: Node


func _thumb_made(path: String, tex: Texture2D) -> void:
	for i in _files.item_count:
		if str(_files.get_item_metadata(i)) == path:
			_files.set_item_icon(i, tex)
			return


func _fill_files() -> void:
	if _thumbs != null and not _thumbs.has_meta("size"):
		# (made before its pictures were sharp on a big screen: made again)
		_thumbs.queue_free()
		_thumbs.name = "ThumbsOld"
		_thumbs = null
	if _thumbs == null:
		_thumbs = preload("res://scripts/editor/mesh/mesh_thumbs.gd").new()
		_thumbs.set_meta("size", 160)   # (shown 72 px - on a 4K screen 144 of its pixels: never stretched)
		_thumbs.name = "Thumbs"
		add_child(_thumbs)
		_thumbs.made.connect(_thumb_made)
		_thumbs.gate = func(): return _files != null and is_instance_valid(_files) and _files.is_visible_in_tree()   # (made while the models are shown)
		if _files.get_node_or_null("TurntableHover") == null:
			TurntableHover.attach(_files, func(meta): return _thumbs.frames(str(meta), EditTarget.read_path(str(meta))) if _thumbs else [])
	_thumbs.clear_queue()
	_files.clear()
	var words := _filter.text.to_lower().split(" ", false)
	_model_cats_bar()
	var cat := str(get_meta("model_cat", "all"))
	for p in _all_files:
		var ok := cat == "all" or model_category(p) == cat
		for w in words:
			if not p.to_lower().contains(w):
				ok = false
		if not ok:
			continue
		var label := p.get_file().get_basename() if list_view == "icons" else p.trim_prefix("res://")
		var file := EditTarget.read_path(p)
		var tex: Texture2D = _thumbs.get_thumb(p, file)
		if tex == null:
			_thumbs.ask(p, file)
		var i := _files.add_item(label, tex if tex else EditorIcons.get_icon("mesh"))
		_files.set_item_metadata(i, p)
		if MeshIO.is_character(p):
			_files.set_item_custom_fg_color(i, Color(1.0, 0.85, 0.55))
		if EditTarget.overridden(p) or (not EditTarget.is_mod() and ModelOverride.has(p)):
			_files.set_item_custom_fg_color(i, Color(0.55, 1.0, 0.6))   # (edited: an override of it is used)
		_files.set_item_tooltip(i, EditorIcons.tip(p.get_file().get_basename().capitalize(), "double-click", p + ("\nA character's model file." if MeshIO.is_character(p) else "") + ("\nYour mod has its own copy." if EditTarget.overridden(p) else "") + ("\nEdited: your version is the one the game uses." if not EditTarget.is_mod() and ModelOverride.has(p) else "")))


## Saves the model as glb at its path (Save as, if it has none), then `then`.
func save(then := Callable()) -> void:
	if model == null:
		return
	if curve_tools:
		curve_tools._knife_step(true)   # (a knife cut still being finished: saved finished)
		curve_tools._settle_finish()   # (a drag let go still settling: saved settled)
	if not EditTarget.writable():
		_say("Saving isn't possible here (an exported game).")
		return
	if mat_tools.lib.dirty or not mat_tools.lib.pending.is_empty():
		if mat_tools.save_library() == OK and parts().is_empty():
			dirty = false
			_update_ui()
			_say("Saved the material library to %s." % EditTarget.label())
			return
	if path.ends_with(".ecm.json"):   # (an ECurve model of your own: the ECM itself - ec_io.gd)
		var e: int = curve_tools.save_beside(path)
		if e == OK:
			dirty = false
			_update_ui()
			_say("Saved %s." % path)
			if then.is_valid():
				then.call()
		else:
			_say("Couldn't save %s (%s)." % [path, error_string(e)])
		return
	if path == "" or not path.get_extension().to_lower() in ["glb", "gltf"]:
		save_as(then)
		return
	var err := write_to(path)
	if err == OK:
		if then.is_valid():
			then.call()


## Writes the model to `res_path` (through EditTarget) - its mirror modifiers
## applied; dirty cleared. The error code.
func write_to(res_path: String) -> int:
	if res_path != path:
		variant = 0   # (saved as another model: its own override)
	var file := _write_target(res_path)
	SelectOutline.show(_outlined, false, Color.WHITE, false)   # (not saved with it)
	_outlined = null
	for p in _outlined_more:
		if is_instance_valid(p):
			SelectOutline.show(p, false, Color.WHITE, false)
	_outlined_more = []
	curve_tools.rebase_edges()   # (baked solids: their edges as they are now - opened again as saved)
	for p: MeshInstance3D in parts():   # (a part's shape recipe kept in the glb's extras)
		var ex: Dictionary = p.get_meta("extras", {}).duplicate()
		if p.has_meta("mesh_shape"):
			ex["atrapos_shape"] = p.get_meta("mesh_shape")
		else:
			ex.erase("atrapos_shape")
		if p.has_meta("curve_solid"):   # (a solid made from curves: its recipe, made again from them when opened)
			ex["atrapos_curves"] = p.get_meta("curve_solid")
		else:
			ex.erase("atrapos_curves")
		if p.has_meta("curve_solid") and p.has_meta(ECurveKit.META):   # (how it's made - an ECurveKit recipe's finish: kept)
			ex["atrapos_ecurve"] = ECurveKit.lean(p.get_meta(ECurveKit.META))
		else:
			ex.erase("atrapos_ecurve")
		if p.has_meta("morpheas_part"):   # (a generator's part: a plain mesh when opened again - not made a solid)
			ex["morpheas_part"] = true
		else:
			ex.erase("morpheas_part")
		if is_mesh_object(p):   # (a mesh object: one when opened again)
			ex["mesh_object"] = true
		else:
			ex.erase("mesh_object")
		if ex.is_empty():
			p.remove_meta("extras")
		else:
			p.set_meta("extras", ex)
	# Each part written as the model is: its hidden weapons put back in, a T-posed one in its
	# own pose (its skin back) - and all as it was again after.
	var saved := []
	for p: MeshInstance3D in parts():
		var w: MeshInstance3D = p.get_meta("weapons_part") if p.has_meta("weapons_part") else null
		if w == null and not p.has_meta("tpose"):
			continue
		saved.append([p, p.mesh, p.skin, p.skeleton, w])
		var m: ArrayMesh = p.mesh
		if w:
			m = TPose.join(m, w.mesh)
			if w.get_parent():
				w.get_parent().remove_child(w)
		if p.has_meta("tpose"):
			m = TPose.mesh_from(TPose.bake(m, p.get_meta("tpose_mats"), true))
			p.skin = p.get_meta("tpose_skin")
			p.skeleton = p.get_meta("tpose_skel")
		p.mesh = m
	var modded := mods.before_write()   # (each solid with modifiers written as it's drawn: its stack worked out)
	var boned := _apply_bone_links()   # (ECurve objects written skinned to the bones they're associated with)
	var unposed := []
	for p: MeshInstance3D in parts():
		if p.has_meta("tpose_xf"):
			unposed.append([p, p.transform])
			p.transform = p.get_meta("tpose_xf")   # (written in its own pose)
	var unhid := []
	for p: MeshInstance3D in parts():
		if p.has_meta("weapon_hidden"):
			p.visible = true   # (a hidden weapon solid written as it is in the game: shown)
			unhid.append(p)
	var draws := []   # (a generated part's per-instance drawing - its MultiMesh: the part itself is written)
	for d in model.find_children("Draw", "MultiMeshInstance3D", true, false):
		if d.has_meta("morpheas_part"):
			draws.append([d, d.get_parent(), d.get_index()])
			d.get_parent().remove_child(d)
	var inked := ModelLooks.strip(model)   # (the ink's own material written, not the editor's hiding)
	mods.take_out(modded)   # (the operands no solid shows: kept beside it, not in what the game draws)
	var err := MeshIO.write(model, file)
	mods.after_write(modded)
	ModelLooks.unstrip(inked)
	for d in draws:
		d[1].add_child(d[0])
		d[1].move_child(d[0], d[2])
	for p in unhid:
		p.visible = false
	for e in unposed:
		e[0].transform = e[1]
	for b in boned:
		_set_bind_state(b[0], b[1])
	if err == OK:
		_forget_game(res_path)
		curve_tools.save_beside(file)   # (your own ECurve model: <file>.ecm.json beside it - ec_io.gd)
		mods.save_beside(file, modded)   # (the stacked solids' own meshes and hidden operands: <file>.mods.scn)
		if host != null and host.has_method("model_saved"):
			host.model_saved(res_path, file)   # (Morpheas: the asset's recipe beside it - <file>.recipe.json)
	if err == OK and MeshIO.is_character(res_path):
		_write_material_table(res_path)
	if err == OK:
		mat_tools.save_library()
	for e in saved:
		e[0].mesh = e[1]
		e[0].skin = e[2]
		e[0].skeleton = e[3]
		if e[4] and (e[4] as Node).get_parent() == null:
			(e[0] as Node).get_parent().add_child(e[4])
	if err != OK:
		_say("Couldn't save %s (%s)." % [file, error_string(err)])
		return err
	path = res_path
	dirty = false
	_refresh_variants()
	_update_ui()
	var note := ""
	if not EditTarget.is_mod() and res_path.begins_with("res://"):
		if variant > 0:
			note = " (variant %d%s)" % [variant, ", active: the game uses it" if variant == _variants.back() else " - not the latest: the game uses variant %d" % _variants.back()]
		elif ModelOverride.has(res_path):
			note = " - the game uses its variant %d (the latest); Revert to original to use this" % ModelOverride.active(res_path)
	_say("Saved %s%s." % [file if not res_path.begins_with("res://") or EditTarget.is_mod() else res_path, note])
	_start_scan()
	return OK


## Save as: a file browser (scripts/ui/file_browser.gd) - the folder and name it's saved under now; a name
## that's there is overwritten (shown red). Saved there, and that file is the model's from then on.
func save_as(then := Callable()) -> void:
	if model == null:
		return
	var nm := str(model.name).to_snake_case()
	if nm == "" or nm.begins_with("@") or nm.begins_with("node"):
		nm = "untitled"   # (a new model: no name of its own yet)
	var start := path if path != "" else "res://models/%s.glb" % nm
	if not start.get_extension().to_lower() in ["glb", "gltf"]:
		start = start.get_basename() + ".glb"
	var d := start.get_base_dir()
	if not DirAccess.dir_exists_absolute(d):
		d = "res://models" if DirAccess.dir_exists_absolute("res://models") else "res://"
	FileBrowser.open(self, {"title": "Save As", "action": "Save As", "dir": d, "file": start.get_file(),
		"filters": ["glb", "gltf"],
		"thumb": func(f: String):
			var tex: Texture2D = _thumbs.get_thumb(f, f)
			if tex == null:
				_thumbs.ask(f, f)
			return tex,
		"done": func(f: String):
			save_to_path(f, then)})


## Saves the model as file `f` (res:// - the game's - or anywhere on disk), the model's file from then on.
func save_to_path(f: String, then := Callable()) -> void:
	if model == null:
		return
	var loc := ProjectSettings.localize_path(f)
	if loc.begins_with("res://"):
		f = loc
	if not f.get_extension().to_lower() in ["glb", "gltf"]:
		f += ".glb"
	if f.begins_with("res://.godot"):
		_say("Not there: that folder is the engine's.")
		return
	if f != path:
		variant = 0   # (another file: written as it is, no variant)
	path = f
	save(then)


func _import() -> void:
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.filters = PackedStringArray(["*.glb, *.gltf, *.obj ; 3D models"])
	fd.title = "Import a model"
	fd.use_native_dialog = true
	add_child(fd)
	fd.file_selected.connect(func(f: String):
		fd.queue_free()
		_ask_unsaved(func():
			var n := MeshIO.read(f)
			if n == null:
				_say("Couldn't read %s." % f)
				return
			_set_model(n, "")
			dirty = true
			_update_ui()
			_say("Imported %s - Save as puts it into %s." % [f.get_file(), EditTarget.label()])))
	fd.canceled.connect(fd.queue_free)
	fd.popup_centered_ratio(0.6)


## Asks about unsaved changes (save / discard / stay), then `next`.
func guard(next: Callable, stay := Callable()) -> void:
	if not dirty:
		next.call()
		return
	UI.choice(self, "Unsaved changes", "The ECurve object has unsaved changes%s. Save them first?" % (" to " + path if path != "" else ""), [
		["Stay", stay],   # (`stay`: what the asker shows again - Morpheas's focus as it was)
		["Discard", func(): dirty = false; next.call()],
		["Save", func(): save(next)],
	])


## The model's stats in the view's corner: object mode - the model, its parts, points and
## triangles, the selected part's; edit mode - the part's points, edges, faces, triangles and
## what's selected of each.
func show_stats() -> void:
	if view == null:
		return
	var lines := PackedStringArray()
	var ec_lines: PackedStringArray = curve_tools.stats_lines(part) if curve_tools and part and curve_tools.has_method("stats_lines") else PackedStringArray()
	if curve_tools and curve_tools.ec_edit and not ec_lines.is_empty():
		lines.append_array(ec_lines)   # (an ECurve object's Edit mode: its cage's counts)
	elif mode == "edit" and em and part:
		var sp := 0
		for b in sel_p:
			sp += b
		var se := 0
		for b in sel_e:
			se += b
		var faces := {}
		for t in mini(sel_t.size(), em.tri_count()):
			if sel_t[t]:
				faces[em.tri_face[t]] = true
		lines.append(str(part.name) + "  (edit)")
		lines.append("Points  %d   selected %d" % [em.points.size(), sp])
		lines.append("Edges  %d   selected %d" % [em.edge_count(), se])
		lines.append("Faces  %d   selected %d" % [em.poly_count(), faces.size()])
		lines.append("Triangles  %d" % em.tri_count())
	elif model:
		var ps := parts()
		var nv := 0
		var nt := 0
		var pv := 0
		var pt := 0
		for p: MeshInstance3D in ps:
			var v := 0
			var t := 0
			if p.mesh:
				# (a converted part's painted copy: counted as its edges made it, not its colour-border splits)
				var sm: Mesh = p.mesh.get_meta("paint_of") if p.mesh.has_meta("paint_of") and p.mesh.get_meta("paint_of") is Mesh else p.mesh
				for i in sm.get_surface_count():
					if not sm is ArrayMesh:   # (a generator's part may be a primitive mesh)
						var st := MorpheasView.mesh_surface_stats(sm, i)
						v += int(st[1])
						t += int(st[0])
						continue
					v += LodKit.verts(sm, i)
					t += LodKit.tris(sm, i)
			nv += v
			nt += t
			if p == part:
				pv = v
				pt = t
		var shown: String = str(host.call("view_name")) if host != null and host.has_method("view_name") else ""   # (Morpheas: the generated asset's name)
		if shown == "":
			shown = path.get_file() if path != "" else "New model"
		elif path != "":
			shown += "   (%s)" % path.get_file()
		lines.append(shown + "   %d ECurve object%s" % [ps.size(), "" if ps.size() == 1 else "s"])
		lines.append("Vertices  %d   Triangles  %d" % [nv, nt])
		if part and not ec_lines.is_empty():
			lines.append(ec_lines[0])   # (an ECurve object: its cage's points and faces, its meshing's triangles)
		elif part:
			lines.append("%s:  %d vertices, %d triangles" % [part.name, pv, pt])
	view.stats = "\n".join(lines)
	view.queue_redraw()


## The mode drop-down (Object / Edit Mode) and, editing, the select modes (vertex / edge / face / auto) as
## the mode is - ECurves' Edit mode (curve_tools.ec_edit), or a plain mesh's.
func _sync_ec_mode() -> void:
	_sync_prop_ui()
	if _mode_btn == null or not is_instance_valid(_mode_btn):
		return
	var ct = curve_tools
	var editing: bool = (ct != null and ct.ec_edit) or mode == "edit"
	var kind: int = ct.ec_kind if ct != null and ct.ec_edit else sel_kind
	if _mode_btn is OptionButton:
		(_mode_btn as OptionButton).select(1 if editing else 0)
	else:
		_mode_btn.set_pressed_no_signal(editing)
	for i in _kind_btns.size():
		(_kind_btns[i] as Button).visible = editing
		(_kind_btns[i] as Button).set_pressed_no_signal(editing and kind == i)
	if _auto_btn and is_instance_valid(_auto_btn):
		_auto_btn.visible = editing
		_auto_btn.set_pressed_no_signal(editing and kind == 3)


## The toolbar's proportional editing (its toggle, falloff, radius and Connected only) shown in Edit mode only -
## a mesh object's or an ECurve object's - the toggle pressed as prop_on is. Cheap (set only on a change): also
## called every frame, so an editor open before a live reload heals.
func _sync_prop_ui() -> void:
	if _prop_btn == null or not is_instance_valid(_prop_btn):
		return
	var ct = curve_tools
	var editing: bool = mode == "edit" or (ct != null and ct.ec_edit)
	var sep: Node = _prop_btn.get_parent().get_child(_prop_btn.get_index() - 1) if _prop_btn.get_parent() and _prop_btn.get_index() > 0 else null
	for c in [_prop_btn, _falloff, _radius, _connected, sep if sep is VSeparator else null]:
		if c != null and is_instance_valid(c) and (c as Control).visible != editing:
			(c as Control).visible = editing
	if _prop_btn.button_pressed != prop_on:
		_prop_btn.set_pressed_no_signal(prop_on)
	if _connected and is_instance_valid(_connected) and _connected.button_pressed != prop_connected:
		_connected.set_pressed_no_signal(prop_connected)
	if _falloff and is_instance_valid(_falloff) and _falloff.selected != EditMesh.FALLOFFS.find(prop_falloff):
		_falloff.select(EditMesh.FALLOFFS.find(prop_falloff))
	if _radius and is_instance_valid(_radius) and not is_equal_approx(_radius.value, prop_radius):
		_radius.set_value_no_signal(prop_radius)
	# (nothing moving: the proportional circle gone)
	if view and view.circle_r > 0.0 and xf.is_empty() and (ct == null or not ct.prop_moving()):
		view.circle_r = 0.0
		view.queue_redraw()


func _update_ui() -> void:
	show_stats()
	update_side_panel()
	var pv: Button = _toolbar.get_node_or_null("PreviewInGame") if _toolbar else null
	if pv:
		pv.disabled = model == null
	if curve_tools:
		curve_tools._refresh_panel()
	_outline_part()
	if shape_tools and shape_tools.panel:
		shape_tools.refresh()
	if mat_tools:
		mat_tools.refresh_model()
	_sync_gizmo()
	if _mode_btn == null:
		return
	_sync_ec_mode()
	for a in 3:
		(_sym_btns[a] as Button).set_pressed_no_signal(sym[a])
	_save_btn.disabled = not EditTarget.writable()
	if _revert_btn:
		_revert_btn.disabled = not has_override()
	_variant_state()
	if _tpose_btn:
		_tpose_btn.set_pressed_no_signal(is_tposed())
		_weapons_btn.set_pressed_no_signal(weapons_shown)
	_edit_box.modulate.a = 1.0 if mode == "edit" else 0.6


# --- several parts selected; the shapes tab; booleans ------------------------------------

var _tree_active: MeshInstance3D
var _tree_due := false


## The parts list's selection (several, with Ctrl / Shift) made the editor's.
func _sync_tree_selection() -> void:
	_tree_due = false
	var picked := []
	var it := _parts.get_next_selected(null)
	while it:
		var n = it.get_metadata(0)
		if n is MeshInstance3D:
			if not n in picked:
				picked.append(n)
		elif n is Node:
			for q in curve_tools.group_parts(n):   # (a part - a group: all its solids)
				if not q in picked:
					picked.append(q)
		it = _parts.get_next_selected(it)
	if picked.is_empty():
		return
	var active: MeshInstance3D = _tree_active if _tree_active in picked else picked.back()
	var order := selected_parts().filter(func(p): return p in picked and p != active)
	for p in picked:
		if not p in order and p != active:
			order.append(p)
	order.append(active)
	if mode == "edit" and active != part:
		_leave_edit(true)
	sel_parts = order
	part = active
	_menu_prev = null
	_show_part()
	_show_material_list()
	_update_ui()
	view.request()
	curve_tools.solid_chosen(active if picked.size() == 1 else null)


## The left panel shows "models" (the files), "shapes" (the shape library) or "materials" (the material library).
func set_left_tab(t: String) -> void:
	if not _tab_btns.has(t):   # (a host's tab remembered, opened on its own - or the models', in a host without them)
		t = "models" if _tab_btns.has("models") else ("code" if _tab_btns.has("code") else "shapes")
	left_tab = t
	for k in _tab_btns:
		(_tab_btns[k] as Button).set_pressed_no_signal(k == t)
	_models_box.visible = t == "models"
	var extra: Dictionary = get_meta("extra_tabs", {})
	for k in extra:
		if is_instance_valid(extra[k]):
			(extra[k] as Control).visible = t == k   # (a host's tab: Morpheas's generators)
	for k in _view_btns:
		(_view_btns[k] as Button).visible = t == "models" or (extra.has(t) and (extra[t] as Node).has_meta("list_view"))
	var vb = get_meta("variant_browser") if has_meta("variant_browser") else null
	if vb is Control and is_instance_valid(vb):
		(vb as Control).get_parent().visible = not extra.has(t)   # (a host's tab: no model's variants under it)
	shape_tools.browser.visible = false   # (the old shape library: the primitives' tab shows ECurve primitives)
	if has_meta("prims") and is_instance_valid(get_meta("prims")):
		(get_meta("prims") as Control).visible = t == "shapes"
	mat_tools.browser.visible = t == "materials"
	if t == "materials":
		mat_tools.refresh_model()
		mat_tools.browser.refill()
	var c := ConfigFile.new()
	c.load(LAYOUT)
	c.set_value("mesh", "left_tab", t)
	c.save(LAYOUT)


## A Boolean modifier on `a` (null: the active solid) with `b` its operand (null: the other selected) - `op`
## "union", "difference" or "intersection"; `now`: its result worked out here (else on a worker). MeshMods.boolean.
func boolean(op: String, a: MeshInstance3D = null, b: MeshInstance3D = null, now := false) -> bool:
	if a == null or b == null:
		var sel := selected_parts()
		if sel.size() < 2:
			_say("A boolean needs two ECurve objects: select the operand, then Ctrl+click the ECurve object it works on (that one last).")
			return false
		a = sel[sel.size() - 1]
		b = sel[sel.size() - 2]
	return mods.boolean(a, b, op, now)


## Adds shape `id` of the library as a part, now (the browser makes it on a worker).
func add_shape_now(id: String, at := Vector3.INF) -> MeshInstance3D:
	return shape_tools.add_shape_now(id, at)


func _can_drop_shape(at: Vector2, data: Variant) -> bool:
	var ok: bool = data is Dictionary and (data.has("mesh_shape") or data.has("ecurve_prim") or data.has("mesh_prim") or data.has("ecurve_model"))
	if ok:
		_drop_marker(at, data)   # (where it will land, shown while it's dragged)
	return ok or mat_tools.can_drop(data)


# --- the drop marker: where a dragged shape or object will land ---------------------------

const DROP_COL := Color(0.35, 0.9, 1.0)


## A shape, primitive or ECurve object dragged over the view: a ring on the surface under the pointer
## (lying on it), a stem up from it to the point and, for an ECurve object, its bounds as they'll stand
## there (the object read on a worker the first time - the drop then uses that read, no wait).
func _drop_marker(at: Vector2, data: Dictionary) -> void:
	if view == null or view.world == null:
		return
	var mk = (get_meta("drop_marker") if has_meta("drop_marker") else null)
	if mk == null or not is_instance_valid(mk):
		mk = _make_drop_marker()
		set_meta("drop_marker", mk)
	var hit: Array = shape_tools.drop_hit(at)
	var p: Vector3 = hit[0]
	var n: Vector3 = hit[1]
	var ring := mk.get_node("Ring") as MeshInstance3D
	var x := n.cross(Vector3.FORWARD if absf(n.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var s := maxf(view.dist * 0.03, 0.002)   # (the same size on screen at any zoom)
	ring.global_transform = Transform3D(Basis(x, n, x.cross(n)).scaled(Vector3.ONE * s), p)
	var bx := mk.get_node("Bounds") as MeshInstance3D
	bx.visible = false
	if data.has("ecurve_model"):
		var b = _drop_bounds(str(data["ecurve_model"]))
		if b is AABB:
			bx.mesh = _box_lines(b)
			bx.global_transform = Transform3D(Basis(), p)
			bx.visible = true
	(mk as Node3D).visible = true


func _make_drop_marker() -> Node3D:
	var mk := Node3D.new()
	mk.name = "DropMarker"
	var line := StandardMaterial3D.new()
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.no_depth_test = true
	line.cull_mode = BaseMaterial3D.CULL_DISABLED
	line.render_priority = 10
	line.albedo_color = DROP_COL
	var fill := line.duplicate() as StandardMaterial3D
	fill.albedo_color = Color(DROP_COL, 0.22)
	# the ring: a circle, a filled disc, four ticks out from it and a stem along the normal (radius 1)
	var am := ArrayMesh.new()
	var lv := PackedVector3Array()
	var dv := PackedVector3Array()
	var k := 48
	for i in k:
		var a0 := TAU * i / k
		var a1 := TAU * (i + 1) / k
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		lv.append_array([p0, p1])
		dv.append_array([Vector3.ZERO, p1, p0])
	for dd in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		lv.append_array([dd * 0.55, dd * 1.45])
	lv.append_array([Vector3.ZERO, Vector3.UP * 2.0])
	var la := []
	la.resize(Mesh.ARRAY_MAX)
	la[Mesh.ARRAY_VERTEX] = lv
	am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, la)
	am.surface_set_material(0, line)
	var da := []
	da.resize(Mesh.ARRAY_MAX)
	da[Mesh.ARRAY_VERTEX] = dv
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, da)
	am.surface_set_material(1, fill)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = am
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mk.add_child(ring)
	var bx := MeshInstance3D.new()
	bx.name = "Bounds"
	bx.material_override = line
	bx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mk.add_child(bx)
	view.world.add_child(mk)
	return mk


## An AABB's twelve edges as lines.
static func _box_lines(b: AABB) -> ArrayMesh:
	var v := PackedVector3Array()
	for e in [[0, 1], [1, 3], [3, 2], [2, 0], [4, 5], [5, 7], [7, 6], [6, 4], [0, 4], [1, 5], [2, 6], [3, 7]]:
		v.append_array([b.get_endpoint(e[0]), b.get_endpoint(e[1])])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, a)
	return m


## A dragged ECurve object's bounds (in its own space - where it's set down, its origin): read on a worker
## the first time (null until then). The read object is kept for the drop.
func _drop_bounds(res_path: String) -> Variant:
	var c: Dictionary = get_meta("drop_reads", {})
	if not c.has(res_path):
		var file := _model_source(res_path, _variant_to_open(res_path, -1))
		var h := [null, null]
		var id := WorkerThreadPool.add_task(func():
			var src: Node3D = MeshIO.read(file)
			var bb = null
			if src != null:
				for m in src.find_children("*", "MeshInstance3D", true, false):
					if (m as MeshInstance3D).mesh == null:
						continue
					var ab: AABB = _rel_xf(src, m) * (m as MeshInstance3D).mesh.get_aabb()
					bb = ab if bb == null else (bb as AABB).merge(ab)
			h[0] = src
			h[1] = bb, false, "ECurves: read a dragged object")
		c[res_path] = [id, h]
		set_meta("drop_reads", c)
		return null
	if not _read_done(c[res_path]):
		return null
	return c[res_path][1][1]


## A drop read's task finished (waited for once, its id then -1).
static func _read_done(e: Array) -> bool:
	if int(e[0]) < 0:
		return true
	if not WorkerThreadPool.is_task_completed(int(e[0])):
		return false
	WorkerThreadPool.wait_for_task_completion(int(e[0]))
	e[0] = -1
	return true


## The drag over: the marker hidden, the objects read for it and not dropped let go.
func _drop_marker_end() -> void:
	var mk = (get_meta("drop_marker") if has_meta("drop_marker") else null)
	if mk != null and is_instance_valid(mk):
		(mk as Node3D).visible = false
	var c: Dictionary = get_meta("drop_reads", {})
	for k in c.keys():
		var e: Array = c[k]
		if not _read_done(e):
			continue   # (still reading: let go once it's done - never waited for here)
		if e[1][0] != null and is_instance_valid(e[1][0]):
			(e[1][0] as Node).free()
		c.erase(k)
	if c.is_empty():
		remove_meta("drop_reads")


## The object read for the marker while it was dragged, taken for the drop (null: not read yet).
func _take_drop_read(res_path: String) -> Node3D:
	var c: Dictionary = get_meta("drop_reads", {})
	if not c.has(res_path):
		return null
	var e: Array = c[res_path]
	if not _read_done(e):
		return null
	c.erase(res_path)
	return e[1][0]


## A shape dropped in the view: added there; a material: given to the surface under it.
func _drop_shape(at: Vector2, data: Variant) -> void:
	if mat_tools.can_drop(data):
		mat_tools.drop(at, data)
		return
	if (data as Dictionary).has("ecurve_prim"):
		curve_tools.add_curve_primitive(str(data["ecurve_prim"]), shape_tools.drop_point(at))
		return
	if (data as Dictionary).has("mesh_prim"):
		add_primitive(str(data["mesh_prim"]), shape_tools.drop_point(at))
		return
	if (data as Dictionary).has("ecurve_model"):
		var pre := _take_drop_read(str(data["ecurve_model"]))
		if pre != null:
			_add_read_model(pre, str(data["ecurve_model"]), shape_tools.drop_point(at))   # (read while it was dragged)
		else:
			add_model_into(str(data["ecurve_model"]), shape_tools.drop_point(at))
		_drop_marker_end()
		return
	shape_tools.add_shape(str(data["mesh_shape"]), shape_tools.drop_point(at))


## ECurve object `res_path` added into the open one at `at` (model space; INF - the middle): its parts in a
## new collection of their own, made ECurve objects (one undo step for the adding).
func add_model_into(res_path: String, at := Vector3.INF, now := false) -> Node3D:
	if model == null:
		new_model(true)
	var file := _model_source(res_path, _variant_to_open(res_path, -1))
	if not now:
		# (read on a worker - a big model doesn't stop the editor; added once it's read)
		if has_meta("drop_job"):
			return null
		var h := [null]
		var id := WorkerThreadPool.add_task(func(): h[0] = MeshIO.read(file), false, "ECurves: read a dropped object")
		set_meta("drop_job", [id, h, res_path, at])
		_say("Reading %s..." % res_path.get_file())
		return null
	return _add_read_model(MeshIO.read(file), res_path, at)


## (each frame) A conversion's storing, first: its skinned solids' meshes read, ~4 ms of them a frame; then
## their weights worked out on a worker (each solid's new mesh made there too).
func _store_gather_step() -> void:
	var b: Dictionary = get_meta("store_gather")
	var ga: Dictionary = b["gather"]
	var qs: Array = ga["qs"]
	var t0 := Time.get_ticks_usec()
	while int(ga["i"]) < qs.size() and Time.get_ticks_usec() - t0 < 4000:
		var q = qs[int(ga["i"])]
		ga["i"] = int(ga["i"]) + 1
		if not (q is MeshInstance3D) or not is_instance_valid(q) or not (q as Node).has_meta("weight_src") or (q as MeshInstance3D).mesh == null:
			continue
		var mq := q as MeshInstance3D
		var ms := []
		var mats := []
		for si in mq.mesh.get_surface_count():
			ms.append(mq.mesh.surface_get_arrays(si))
			mats.append(mq.mesh.surface_get_material(si))
		var src: Mesh = mq.get_meta("weight_src")
		var ss := []
		for si in src.get_surface_count():
			ss.append(src.surface_get_arrays(si))
		(ga["pieces"] as Array).append([mq, mq.mesh, ms, ss, mats])
	if int(ga["i"]) < qs.size():
		return
	remove_meta("store_gather")
	b.erase("gather")
	var pieces: Array = ga["pieces"]
	var h := [null]
	var jobs := pieces.map(func(e): return [e[2], e[3], e[4]])
	var id := WorkerThreadPool.add_task(func():
		var res := []
		for jb in jobs:
			var wa: Array = MeshBind.weighted_arrays(jb[0], jb[1])
			res.append([wa, MeshBind.mesh_of(wa, jb[2]) if not wa.is_empty() else null])
		h[0] = res, false, "ECurves: weights")
	b["weighted"] = [id, h, pieces]
	set_meta("store_job", b)


## (each frame) A conversion's storing: once its weights are worked out, the solids given them and the
## object written.
func _store_step() -> void:
	var b: Dictionary = get_meta("store_job")
	var w: Array = b["weighted"]
	if not WorkerThreadPool.is_task_completed(int(w[0])):
		return
	WorkerThreadPool.wait_for_task_completion(int(w[0]))
	remove_meta("store_job")
	var res: Array = w[1][0]
	for i in (w[2] as Array).size():
		var e: Array = w[2][i]
		var q = e[0]
		if is_instance_valid(q) and (q as MeshInstance3D).mesh == e[1] and res[i][1] != null:
			(q as MeshInstance3D).set_meta("weighted", [e[1], res[i][1]])
	store_converted(b)


## (each frame) A dropped object read on a worker: added once it's in.
func _drop_step() -> void:
	if not has_meta("drop_job"):
		return
	var j: Array = get_meta("drop_job")
	if not WorkerThreadPool.is_task_completed(int(j[0])):
		return
	WorkerThreadPool.wait_for_task_completion(int(j[0]))
	remove_meta("drop_job")
	_add_read_model(j[1][0], str(j[2]), j[3])


func _add_read_model(src: Node3D, res_path: String, at: Vector3) -> Node3D:
	if src == null:
		_say("Couldn't read %s." % res_path)
		return null
	var ps: Array = []
	for m in src.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).mesh != null:
			ps.append(m)
	if ps.is_empty():
		_say("%s has no ECurve objects to add." % res_path.get_file())
		return null
	var g := Node3D.new()
	g.name = _unique(res_path.get_file().get_basename().capitalize())
	curve_tools._mark_group(g)
	if at != Vector3.INF:
		g.position = at
	var copies := []
	for m: MeshInstance3D in ps:
		var c := MeshInstance3D.new()
		c.name = str(m.name)
		c.mesh = m.mesh
		c.material_override = m.material_override   # (its looks: overrides kept)
		if m.skin:
			c.set_meta("src_skin", m.skin)   # (its bones: where its weights belong - kept with it, put back when it's stored)
			var sk0 := m.get_node_or_null(m.skeleton) as Skeleton3D
			if sk0:
				var bn := PackedStringArray()
				for bi in m.skin.get_bind_count():
					var b0 := m.skin.get_bind_bone(bi)
					var nm0 := str(m.skin.get_bind_name(bi))
					bn.append(nm0 if nm0 != "" else (sk0.get_bone_name(b0) if b0 >= 0 and b0 < sk0.get_bone_count() else ""))
				c.set_meta("src_bones", bn)   # (each bind's bone by name: its solids named after them)
		for si in m.mesh.get_surface_count():
			if m.get_surface_override_material(si):
				c.set_surface_override_material(si, m.get_surface_override_material(si))
		c.transform = src.global_transform.affine_inverse() * m.global_transform if src.is_inside_tree() else _rel_xf(src, m)
		for k in ["curve_solid", "extras"]:
			if m.has_meta(k):
				c.set_meta(k, m.get_meta(k))
		var ex = m.get_meta("extras", {})
		if ex is Dictionary and ex.get("atrapos_curves") is Dictionary:
			c.set_meta("curve_solid", ex["atrapos_curves"])
			if ex.get("atrapos_ecurve") is Dictionary:
				c.set_meta(ECurveKit.META, ECurveKit.unlean(ex["atrapos_ecurve"]))   # (made as it was: its finish too)
		if c.has_meta("curve_solid") and m.skin:
			c.set_meta("weight_src", m.mesh)   # (a stored skinned ECurve object: its weights, put back when stored)
			c.set_meta("ecurve_skin", m.skin)
		copies.append(c)
	# (a character's skeleton: its bones copied beside its solids - the T-pose turns each solid by its
	# bone; not one of the solids, never stored with them)
	var rig: Skeleton3D = null
	for m: MeshInstance3D in ps:
		var sk0 := m.get_node_or_null(m.skeleton) as Skeleton3D if m.skin else null
		if sk0 == null:
			continue
		rig = Skeleton3D.new()
		rig.name = "Rig"
		rig.set_meta("ecurve_rig", true)
		for bi in sk0.get_bone_count():
			rig.add_bone(sk0.get_bone_name(bi))
		for bi in sk0.get_bone_count():
			rig.set_bone_parent(bi, sk0.get_bone_parent(bi))
			rig.set_bone_rest(bi, sk0.get_bone_rest(bi))
		rig.reset_bone_poses()
		rig.transform = src.global_transform.affine_inverse() * sk0.global_transform if src.is_inside_tree() else _rel_xf(src, sk0)
		break
	src.free()
	# (an ECurve object stored before: its edges come with it - their ids made new, so they don't meet
	# the open object's)
	# (beside the file it was read from - the model's active variant, not the open object's)
	var cf := _model_source(res_path, _variant_to_open(res_path, -1)) + ".curves.json"
	if FileAccess.file_exists(cf):
		var jd = JSON.parse_string(FileAccess.get_file_as_string(cf))
		if jd is Dictionary:
			var idmap := {}
			for c in curve_tools.from_json(jd.get("curves", [])):
				var old_id := int(c.get("id", -1))
				curve_tools._fresh(c)
				idmap[old_id] = int(c["id"])
				curve_tools.curves.append(c)
			for c in copies:
				if c.has_meta("curve_solid"):
					c.set_meta("curve_solid", curve_tools.remap_spec(c.get_meta("curve_solid"), idmap))
	var mdl := model
	_do("Add " + str(g.name), func():
		mdl.add_child(g)
		g.owner = mdl
		for c in copies:
			g.add_child(c)
			c.owner = mdl
		if rig and rig.get_parent() == null:
			g.add_child(rig)
			rig.owner = mdl
		_fill_parts()
		curve_tools.refresh_solids()
		curve_tools._refresh_panel()
		view.request(), func():
		mdl.remove_child(g)
		_fill_parts()
		curve_tools._refresh_panel()
		view.request(), [g] + ([rig] if rig else []))
	mark_mesh_objects(copies)   # (meshes as they are: Convert to ECurve objects (the toolbar) makes them ECurve objects)
	_say("%s added: %d ECurve object%s in a collection of their own." % [res_path.get_file(), copies.size(), "" if copies.size() == 1 else "s"])
	return g


## A finished conversion batch stored, so the object isn't converted again: the open object (`kind`
## "open") saved as it is now - a new variant of a game model, which the game then uses; a dropped object
## ("drop") written as its source model's new variant - its converted solids in place of its meshes, each
## with its materials and, a skinned one, its skin and the weights its old mesh had.
func store_converted(b: Dictionary) -> void:
	var pth := str(b.get("path", ""))
	if pth == "" or not EditTarget.writable():
		return
	if not b.has("weighted"):
		# (first the skinned solids' weights, on a worker - hundreds of them: never on this thread; their
		# meshes read here a few a frame first - _store_gather_step)
		var root_n: Node = b.get("group") if b.get("group") is Node else model
		if root_n == null or not is_instance_valid(root_n):
			return
		b["gather"] = {"qs": root_n.find_children("*", "MeshInstance3D", true, false), "i": 0, "pieces": []}
		set_meta("store_gather", b)
		_say("Storing %s as an ECurve object..." % pth.get_file())
		return
	if str(b.get("kind", "")) == "open":
		if pth != path or model == null:
			return
		# (written on a worker: a copy of the object as it is - its skinned solids given their weights
		# and skins, every solid's recipe and every collection in its extras)
		var cp: Node3D = model.duplicate()
		for q: MeshInstance3D in cp.find_children("*", "MeshInstance3D", true, false):
			var wc0: Array = q.get_meta("weighted", [])
			if wc0.size() == 2 and q.has_meta("ecurve_skin"):
				q.mesh = wc0[1]
				q.skin = q.get_meta("ecurve_skin")
			var ex0: Dictionary = (q.get_meta("extras", {}) as Dictionary).duplicate() if q.get_meta("extras", {}) is Dictionary else {}
			if q.has_meta("curve_solid"):
				ex0["atrapos_curves"] = q.get_meta("curve_solid")
			q.set_meta("extras", ex0)
		for n0 in cp.find_children("*", "Node3D", true, false):
			if n0.has_meta("part_group"):
				var ex1: Dictionary = (n0.get_meta("extras", {}) as Dictionary).duplicate() if n0.get_meta("extras", {}) is Dictionary else {}
				ex1["atrapos_group"] = true
				n0.set_meta("extras", ex1)
		if variant == 0 and path.begins_with("res://") and not EditTarget.is_mod():
			variant = ModelOverride.add(path)   # (stored as a new variant - the game's own file never written over)
		var ofile := _write_target(path)
		var ocs: Array = curve_tools.to_json(curve_tools.curves)
		var oh := [null]
		var oid := WorkerThreadPool.add_task(func():
			var ocjson := JSON.stringify({"curves": ocs}, "\t")   # (turned to text there: thousands of edges)
			ModelLooks.strip(cp)   # (a copy: the ink's own material written)
			var e := MeshIO.write(cp, ofile)
			if e == OK:
				var fa := FileAccess.open(ofile + ".curves.json", FileAccess.WRITE)
				if fa:
					fa.store_string(ocjson)
			oh[0] = e, false, "ECurves: store")
		set_meta("store_write", [oid, oh, pth, cp, "open"])
		return
	var g = b.get("group")
	if not (g is Node3D) or not is_instance_valid(g):
		return
	# (written on a worker: its copy made here, the model read, put together and written there)
	var copy: Node3D = (g as Node3D).duplicate()
	for q: MeshInstance3D in copy.find_children("*", "MeshInstance3D", true, false):
		var wc: Array = q.get_meta("weighted", [])
		if wc.size() == 2:
			q.mesh = wc[1]
			q.set_meta("weighted", [wc[1], wc[1]])
	var ids := {}
	for q: MeshInstance3D in copy.find_children("*", "MeshInstance3D", true, false):
		for id in curve_tools.spec_ids(q.get_meta("curve_solid", {})):
			ids[int(id)] = true
	var cs := []
	for c in curve_tools.curves:
		if ids.has(int(c.get("id", -1))):
			cs.append(c)
	var cjs: Array = curve_tools.to_json(cs)
	var n := ModelOverride.add(pth)
	var file := ModelOverride.file_of(pth, n)
	var src_file := _model_source(pth, _variant_to_open(pth, n - 1) if n > 1 else 0)
	var h := [null]
	var id2 := WorkerThreadPool.add_task(func(): h[0] = _store_ecurve_work(src_file, copy, file, JSON.stringify({"curves": cjs}, "\t")), false, "ECurves: store")
	set_meta("store_write", [id2, h, pth, copy])


## (each frame) A dropped object's store being written on a worker: done - the game told.
func _store_write_step() -> void:
	var w: Array = get_meta("store_write")
	if not WorkerThreadPool.is_task_completed(int(w[0])):
		return
	WorkerThreadPool.wait_for_task_completion(int(w[0]))
	remove_meta("store_write")
	if is_instance_valid(w[3]):
		(w[3] as Node).free()
	if int(w[1][0]) == OK:
		_forget_game(str(w[2]))
		if w.size() > 4 and str(w[2]) == path:
			if MeshIO.is_character(path):
				_write_material_table(path)
			dirty = false
			_refresh_variants()
			_update_ui()
		_start_scan()
		_say("%s stored as an ECurve object - %s again, it needn't be converted." % [str(w[2]).get_file(), "opened" if w.size() > 4 else "added"])
	else:
		_say("Couldn't store %s (%s)." % [str(w[2]).get_file(), error_string(int(w[1][0]))])


## (on a worker: nothing here is in the scene) Model `src_file` read, its meshes replaced by their
## converted counterparts in `g` (by name - a solid, or a collection of its pieces), skinned ones bound
## back to its skeleton, written to `file` with its edges (`cjson`) beside it.
static func _store_ecurve_work(src_file: String, g: Node3D, file: String, cjson: String) -> int:
	var root := MeshIO.read(src_file)
	if root == null:
		return FAILED
	var by_name := {}
	for c in g.get_children():
		# (a mesh made pieces: its collection - "Body ECurve objects" for a character's Body; "Body solids" in older files)
		by_name[str(c.name).trim_suffix(" ECurve objects").trim_suffix(" solids")] = c
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var c = by_name.get(str(m.name))
		if c == null:
			continue
		var skel: Node = m.get_node_or_null(m.skeleton) if m.skin != null else null
		var dup: Node3D = (c as Node3D).duplicate()
		var parent := m.get_parent()
		var at := m.get_index()
		var xf := m.transform
		parent.remove_child(m)
		dup.name = str(c.name)
		parent.add_child(dup)
		parent.move_child(dup, at)
		dup.transform = xf
		var pieces: Array = [dup] if dup is MeshInstance3D else []
		pieces.append_array(dup.find_children("*", "MeshInstance3D", true, false))
		for q: MeshInstance3D in pieces:
			var spec: Dictionary = q.get_meta("curve_solid", {})
			var ex: Dictionary = (q.get_meta("extras", {}) as Dictionary).duplicate() if q.get_meta("extras", {}) is Dictionary else {}
			if not spec.is_empty():
				ex["atrapos_curves"] = spec
			q.set_meta("extras", ex)
			var sk: Skin = q.get_meta("ecurve_skin") if q.has_meta("ecurve_skin") else m.skin
			if skel and sk:
				var src: Mesh = q.get_meta("weight_src") if q.has_meta("weight_src") else null
				if src:
					var wc: Array = q.get_meta("weighted", [])
					var wm: ArrayMesh = wc[1] if wc.size() == 2 and wc[0] == q.mesh else MeshBind.transfer_weights(q.mesh, src)
					if wm:
						q.mesh = wm
				q.skin = sk
				q.skeleton = q.get_path_to(skel)
		m.free()
	for n in root.find_children("*", "Node3D", true, false):
		if n.has_meta("part_group"):
			var ex2: Dictionary = (n.get_meta("extras", {}) as Dictionary).duplicate() if n.get_meta("extras", {}) is Dictionary else {}
			ex2["atrapos_group"] = true
			n.set_meta("extras", ex2)
	var err := MeshIO.write(root, file)
	if err == OK:
		var fa := FileAccess.open(file + ".curves.json", FileAccess.WRITE)
		if fa:
			fa.store_string(cjson)
	root.free()
	return err


## A stored skinned ECurve object opened: its saved (skinned) mesh where its weights come from, its skin
## kept for saving - while it's edited it's drawn at rest, its mesh made again from its edges.
func _ecurve_skin(p: MeshInstance3D) -> void:
	if p.skin == null or str((p.get_meta("curve_solid", {}) as Dictionary).get("kind", "")) != "edges":
		return
	p.set_meta("weight_src", p.mesh)
	p.set_meta("ecurve_skin", p.skin)
	p.skin = null


## `n`'s transform relative to `root` (neither in the tree).
static func _rel_xf(root: Node, n: Node) -> Transform3D:
	var x := Transform3D()
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			x = (cur as Node3D).transform * x
		cur = cur.get_parent()
	return x


## (Track M's Materials tab) ECurve object `part`'s ECO changed there - a material assigned: CurveTools shows it.
func ec_object_changed(p: Node, eco: Dictionary) -> void:
	if curve_tools:
		curve_tools.object_changed(p, eco)


## (Track M's Materials tab) Faces `faces` of ECurve object `p` selected: Edit mode on it, face select.
func ec_select_faces(p: Node, faces: PackedInt32Array) -> void:
	if curve_tools:
		curve_tools.select_faces(p, faces)
