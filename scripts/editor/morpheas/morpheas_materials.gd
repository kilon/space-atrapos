class_name MorpheasMaterials
extends RefCounted
## Morpheas's materials and textures, wired into the screen (morpheas.gd calls the
## hooks below): the shaders live (MorpheasShader - an edited .gdshader or
## .gdshaderinc compiled on a worker, put on the preview's material copies that use
## it), the 2D preview of textures (MorpheasTextures, in the preview's panel: a
## Textures adapter's, or a material's from the inspector), a material's texture
## swapped (the picker: the project's images, or a procedural texture built by its
## adapter on a worker), and an inspector value written back where it comes from -
## a plain value in the generator's code, a const, a preload path, or a uniform's
## default in the shader - each one undo step in the code editor.

var screen                            # Morpheas (morpheas.gd: untyped - its members)
var live := MorpheasShader.new()
var textures: MorpheasTextures
var _toggle: Button
var _swap_task := -1
var _swap_out := {}
var _swap_for := {}                   # {target, surface, kind, name}
var _kept: Array = []                 # the swapped-in procedural textures' viewports


## Wired: the 2D preview beside the 3D one in `box` (after the view), its toggle in `row`.
func attach(m, box: Control, row: Control) -> void:
	screen = m
	textures = MorpheasTextures.new()
	textures.name = "Textures2D"
	textures.visible = false
	textures.size_flags_vertical = Control.SIZE_EXPAND_FILL
	textures.custom_minimum_size = Vector2(260, 200)
	box.add_child(textures)
	box.move_child(textures, m.model.ed.get_index() + 1)   # (in the viewport's place while it's shown)
	textures.back_to_3d.connect(func(): show_2d(false))
	textures.open_shader.connect(open_shader)
	_toggle = UI.button("", func(): show_2d(not textures.visible), 14)
	_toggle.name = "Toggle2D"
	_toggle.focus_mode = Control.FOCUS_NONE
	_toggle.toggle_mode = true
	EditorIcons.small(_toggle, "sprites", EditorIcons.tip("2D preview", "", "The textures in 2D (a texture generator's, or one opened from the inspector) - or back to 3D."))
	row.add_child(_toggle)
	live.code = m.code
	live.roots = func(): return [m.view.root] + textures.roots()
	live.say = func(t): m._say(t)
	var ins: MorpheasInspect = m.inspect
	ins.home_of = home_of
	ins.shader_open.connect(open_shader)
	ins.texture_view.connect(func(t, n, sp): textures.show_texture(t, n, sp); show_2d(true))
	ins.texture_swap.connect(swap_dialog)
	ins.write_back.connect(write_back)


func show_2d(on: bool) -> void:
	textures.visible = on
	var ed: Control = screen.model.ed
	ed.visible = not on   # (the viewport - ECurves' - not drawn behind it)
	if ed.view:
		ed.view.set_off(on)
	_toggle.set_pressed_no_signal(on)


# --- Hooks (morpheas.gd) ---------------------------------------------------------------------

func poll() -> void:
	live.poll()
	if _swap_task >= 0 and WorkerThreadPool.is_task_completed(_swap_task):
		WorkerThreadPool.wait_for_task_completion(_swap_task)
		_swap_task = -1
		_swap_done()


func edited(path: String) -> void:
	if MorpheasShader.is_shader(path):
		live.edited(path)


## A file saved: an include's text given to the game's (its shaders compile again) where the
## window doesn't hot reload it itself; the preview keeps the edited shader till the game has it.
func saved(path: String) -> void:
	if MorpheasShader.is_shader(path):
		live.edited(path)


## A build's result in: its textures made (before the 3D preview's quads need them), shown in 2D
## if it's a texture generator's.
func built(r: Dictionary, adapter: Dictionary) -> void:
	if r.has("textures"):
		textures.prepare(r["textures"])
		if str(adapter.get("category", "")) == MorpheasAdaptersTex.CATEGORY and not textures.visible:
			show_2d(true)


## Every piece of a build shown: the live shaders on its materials again.
func shown() -> void:
	live.apply()


func selected(adapter: Dictionary) -> void:
	if str(adapter.get("category", "")) != MorpheasAdaptersTex.CATEGORY and textures.visible:
		show_2d(false)
	if adapter.has("focus"):   # (a generator inside a bigger file: its code shown, once the file is open)
		_focus.call_deferred(str(adapter["source"]), str(adapter["focus"]))


func _focus(path: String, fn: String) -> void:
	var t: String = screen.code.text_of(path)
	var at := t.find("func " + fn + "(")
	if at >= 0:
		screen.code.goto_line(t.substr(0, at).count("\n") + 1, path)


func stop() -> void:
	live.stop()
	MorpheasBuild.wait_later(_swap_task)
	_swap_task = -1


func open_shader(path: String) -> void:
	if path != "" and FileAccess.file_exists(EditTarget.read_path(path)):
		screen.code.open_file(path)
		screen._say("%s: edits apply to the preview live; Ctrl+S saves" % path.get_file())


# --- Writing a value back ----------------------------------------------------------------------

## Where material value `name` (kind "shader" / "std") of `mat` is written: [ok, where / why not].
func home_of(kind: String, name: String, mat: Material) -> Array:
	var p := plan(kind, name, mat, _value_of(kind, name, mat), true)
	return [bool(p.get("ok", false)), str(p.get("where", p.get("why", "")))]


static func _value_of(kind: String, name: String, mat: Material) -> Variant:
	if mat == null:
		return null
	if kind == "shader" and mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var v: Variant = sm.get_shader_parameter(name)
		if v == null and sm.shader:
			v = RenderingServer.shader_get_parameter_default(sm.shader.get_rid(), name)
		return v
	return mat.get(name)


static func _is_sampler(mat: Material, name: String) -> bool:
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		for u in (mat as ShaderMaterial).shader.get_shader_uniform_list():
			if str(u["name"]) == name:
				return int(u["type"]) == TYPE_OBJECT
	return name.ends_with("_texture")


## Where `v` goes: {ok, path, line, text, where} or {ok: false, why}. `check`: only whether it can.
func plan(kind: String, name: String, mat: Material, v: Variant, check := false) -> Dictionary:
	var src_path := str(screen.adapter.get("source", ""))
	var src: String = screen.code.text_of(src_path) if src_path != "" else ""
	var sampler := _is_sampler(mat, name) or v is Texture
	var loc: Variant = MorpheasShader.locate_code_param(src, kind, name) if src != "" else MorpheasShader.NOT_IN_CODE
	if loc is Array:
		var why := MorpheasShader.code_arg_writable(src, str(loc[3]), sampler)
		if why != "":
			return {"ok": false, "why": why}
		var where := "%s line %d" % [src_path.get_file(), int(loc[0]) + 1]
		if check:
			return {"ok": true, "where": where}
		if sampler and (not v is Texture or (v as Texture).resource_path == "" or (v as Texture).resource_path.contains("::")):
			return {"ok": false, "why": "a texture made by code has no file to write into the code"}
		var rw: Variant = MorpheasShader.rewrite_code_param(src, kind, name, v)
		if rw is String:
			return {"ok": false, "why": rw}
		return {"ok": true, "path": src_path, "line": int(rw[0]), "text": str(rw[1]), "where": "%s line %d" % [src_path.get_file(), int(rw[0])]}
	if str(loc) != MorpheasShader.NOT_IN_CODE:
		return {"ok": false, "why": str(loc)}
	if kind != "shader" or not mat is ShaderMaterial:
		return {"ok": false, "why": "set by the game's code outside %s" % src_path.get_file()}
	var om: Variant = mat.get_meta("morpheas_orig", mat)   # (the Materials tab keeps a Dictionary of first values there)
	var orig: Material = om if om is Material else null
	if orig is ShaderMaterial and (orig as ShaderMaterial).get_shader_parameter(name) != null:
		return {"ok": false, "why": "set by the game's code outside %s (where the material is made)" % src_path.get_file()}
	if sampler:
		return {"ok": false, "why": "a texture uniform has no default to write"}
	var sm := mat as ShaderMaterial
	var sp := str(sm.get_meta("morpheas_shader_path", sm.shader.resource_path if sm.shader else ""))
	if sp == "":
		return {"ok": false, "why": "its shader has no file"}
	var text: String = screen.code.text_of(sp)
	var ru := MorpheasShader.rewrite_uniform_default(text, name, v)
	if ru.is_empty():
		return {"ok": false, "why": "the uniform isn't declared in %s itself (an include?), or its type has no literal" % sp.get_file()}
	return {"ok": true, "path": sp, "line": int(ru[0]), "text": str(ru[1]), "where": "the default of %s in %s (line %d)" % [name, sp.get_file(), int(ru[0])]}


## The inspector's value written where it comes from (one undo step), or why it can't be.
func write_back(kind: String, name: String, v: Variant) -> Dictionary:
	var ins: MorpheasInspect = screen.inspect
	var mat: Material = MorpheasInspect._mat_of(ins.target, maxi(ins.surface, 0)) if is_instance_valid(ins.target) and ins.target is Node else null
	var p := plan(kind, name, mat, v)
	if not p.get("ok", false):
		screen._say("%s: not saved - %s (the preview has it, live)" % [name, str(p.get("why", ""))])
		return p
	var path := str(p["path"])
	if MorpheasShader.is_shader(path):
		screen.code.open_file(path)
	screen.code.rewrite_line(path, int(p["line"]), str(p["text"]))
	screen._say("%s written into %s - Ctrl+S saves the file" % [name, str(p["where"])])
	return p


# --- Swapping a texture -----------------------------------------------------------------------

func swap_dialog(kind: String, name: String) -> void:
	var pk := MorpheasTextures.Picker.new()
	pk.procedural = screen.adapters.filter(func(a): return str(a.get("category", "")) == MorpheasAdaptersTex.CATEGORY).map(func(a): return [a["id"], a["label"]])
	pk.done = func(what: String, value: String): swap(kind, name, what, value)
	screen.add_child(pk)
	pk.popup_centered()


## Texture `name` of the inspected material swapped: for file `value` ("file"), or a procedural
## texture adapter's first texture ("adapter": built on a worker first).
func swap(kind: String, name: String, what: String, value: String) -> void:
	var ins: MorpheasInspect = screen.inspect
	if what == "file":
		var t: Resource = load(value)
		if not t is Texture:
			screen._say("%s isn't a texture" % value.get_file())
			return
		_put(kind, name, t, ins.target, ins.surface)
		return
	var a := MorpheasAdapters.find(screen.adapters, value)
	if a.is_empty() or _swap_task >= 0:
		return
	_swap_for = {"target": ins.target, "surface": ins.surface, "kind": kind, "name": name}
	var out := {}
	_swap_out = out
	var path := str(a["source"])
	var src: String = screen.code.text_of(path)
	var build: Callable = a["build"]
	var ctx := {"seed": screen.seed, "emp": "minoa", "params": MorpheasAdapters.defaults(a)}
	_swap_task = WorkerThreadPool.add_task(func(): MorpheasBuild.work(out, path, src, false, build, ctx), false, "morpheas texture")
	screen._say("making %s..." % str(a["label"]))


func _swap_done() -> void:
	var r: Dictionary = _swap_out.get("result", {})
	var ts: Array = r.get("textures", [])
	if ts.is_empty():
		screen._say("the texture generator failed: %s" % str(r.get("error", "no texture")))
		return
	var t := MorpheasTextures.make_texture(ts[0], textures)
	if (ts[0] as Dictionary).get("_vp") is SubViewport:
		_kept.append(ts[0]["_vp"])
	_put(str(_swap_for["kind"]), str(_swap_for["name"]), t, _swap_for["target"], int(_swap_for["surface"]))


func _put(kind: String, name: String, t: Texture, target: Object, surface: int) -> void:
	var ins: MorpheasInspect = screen.inspect
	if not is_instance_valid(target) or not target is Node:
		return
	var mat := MorpheasInspect._mat_of(target, maxi(surface, 0))
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		for u in (mat as ShaderMaterial).shader.get_shader_uniform_list():
			if str(u["name"]) == name and str(u.get("hint_string", "")) != "" and not t.is_class(str(u["hint_string"])):
				screen._say("%s takes a %s, not a %s" % [name, str(u["hint_string"]), t.get_class()])
				return
	var was_t: Object = ins.target
	var was_s := ins.surface
	ins.target = target
	ins.surface = surface
	ins.apply([kind, name], t)
	ins.target = was_t
	ins.surface = was_s
	ins.show_props()
	var home := home_of(kind, name, MorpheasInspect._mat_of(target, maxi(surface, 0)))
	screen._say("%s: %s on the preview%s" % [name, t.resource_path.get_file() if t.resource_path != "" and not t.resource_path.contains("::") else "a procedural texture",
		(" - Write it back saves it into " + str(home[1])) if home[0] and t.resource_path != "" else " (live only)"])
