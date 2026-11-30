extends TestCase
## Morpheas (Talos > Morpheas): every adapter of its registry builds headless with
## the generator compiled on the side; a broken edit is caught (its line, its
## message) and never replaces the game's class; New asset makes a generator from
## the template, listed and buildable (into a mod here); the debugger stops at a
## breakpoint, steps, shows the locals, evaluates, and lets a cancelled build go
## without a hang; the screen builds its preview live, picks a part, edits a
## material's parameter and a constant (rewritten in the code: the round trip),
## and sits on Talos's rail first.

const SCENE := "res://scenes/editor/morpheas.tscn"
const PROBE := "res://tests/morpheas_probe.gd"   # (never written: a path for the copies' errors)

var _mod := ""


func teardown() -> void:
	EditTarget.mod_id = ""
	if _mod != "":
		Mods.remove(_mod)
		_mod = ""
	MorpheasDebug.cancel_build()
	MorpheasDebug.end()
	MorpheasDebug.clear_breakpoints()


## (A worker, waited for) One adapter built as Morpheas builds it.
func _build(a: Dictionary, ctx := {}) -> Dictionary:
	var c := {"seed": 7, "emp": str((a["empires"] as Array)[0]) if not (a["empires"] as Array).is_empty() else "", "params": MorpheasAdapters.defaults(a)}
	c.merge(ctx, true)
	var out := {}
	var path := str(a["source"])
	var src := FileAccess.get_file_as_string(path)
	var build: Callable = a["build"]
	var t := WorkerThreadPool.add_task(func(): MorpheasBuild.work(out, path, src, false, build, c), false, "test morpheas")
	await _done(t)
	return out


## A task done, the frames going on meanwhile (a build may need the main thread: never block it).
func _done(t: int, frames := 3000) -> void:
	for i in frames:
		if WorkerThreadPool.is_task_completed(t):
			break
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(t)


func test_every_adapter_builds_headless() -> void:
	var all := MorpheasAdapters.all()
	check(all.size() >= 11, "the registry has the game's generators and the assets (%d)" % all.size())
	var cats := {}
	for a in all:
		cats[a["category"]] = true
		check(ResourceLoader.exists(str(a["source"])), "%s: its source exists" % a["id"])
	for c in ["Ships", "Stations", "Monsters", "Towns", "Roads", "Flora", "Fauna", "Rocks", "Custom"]:
		check(cats.has(c), "a %s adapter" % c)
	var host := Node3D.new()
	tree.root.add_child(host)
	for a in all:
		var t0 := Time.get_ticks_msec()
		var out: Dictionary = await _build(a)
		var c: Dictionary = out.get("compile", {})
		check(c.get("ok", false), "%s compiles on the side (%s)" % [a["id"], str(c.get("errors", []))])
		var r: Dictionary = out.get("result", {})
		check(not r.has("error"), "%s builds (%s)" % [a["id"], str(r.get("error", ""))])
		var tris := 0
		for sf in r.get("surfaces", []):
			for pc in sf["pieces"]:
				tris += int(pc["tris"])
				check(pc.get("tm") is TriangleMesh, "%s: each piece has its picking mesh" % a["id"])
		if r.get("node") is Node3D:
			host.add_child(r["node"])   # (a station's bake waited for as it leaves)
			tris = maxi(tris, 1)
		check(tris > 0, "%s made triangles (%d)" % [a["id"], tris])
		print("    morpheas: %s  %d tris  compile %d ms  build %d ms  (%d ms)" % [a["id"], tris, int(c.get("ms", 0)), int(out.get("build_ms", 0)), Time.get_ticks_msec() - t0])
	await tree.process_frame
	host.free()


func test_each_empire_and_kind() -> void:
	var ship := MorpheasAdapters.find(MorpheasAdapters.all(), "ship")
	for e in ship["empires"]:
		for size in ["small", "big"]:
			var r: Dictionary = (await _build(ship, {"emp": e, "params": {"size": size}})).get("result", {})
			check(not (r.get("surfaces", []) as Array).is_empty(), "a %s %s ship" % [size, e])
	var mon := MorpheasAdapters.find(MorpheasAdapters.all(), "monster")
	for k in CosmosMonster.KINDS:
		var r2: Dictionary = (await _build(mon, {"params": {"kind": k}})).get("result", {})
		check(not (r2.get("surfaces", []) as Array).is_empty(), "the %s" % k)


func test_compile_errors_and_the_real_class_untouched() -> void:
	expect_errors = ["Parse Error", MorpheasCompile.SUFFIX]
	var path := "res://scripts/world/models/empire_hulls.gd"
	var src := FileAccess.get_file_as_string(path)
	var lines := src.split("\n")
	var at := -1
	for i in lines.size():
		if lines[i].begins_with("static func build("):
			at = i + 2
			break
	lines[at] = lines[at] + " +"   # (line `at + 1`: a dangling operator)
	var bad := "\n".join(lines)
	var r := MorpheasCompile.compile(path, bad)
	check(not r["ok"], "the broken edit doesn't compile")
	check(not (r["errors"] as Array).is_empty(), "its errors are caught")
	if not (r["errors"] as Array).is_empty():
		check(absi(int(r["errors"][0][0]) - (at + 1)) <= 1, "at its line (%d, got %d)" % [at + 1, int(r["errors"][0][0])])
		check(str(r["errors"][0][1]) != "", "with a message (%s)" % str(r["errors"][0][1]))
	check(EmpireHulls.build("athens", false, 0).size() == 2, "the game's own class runs on")
	check(FileAccess.get_file_as_string(path) == src, "the file on disk untouched")
	var ok := MorpheasCompile.compile(path, src.replace("const SMALL := 13.0", "const SMALL := 21.0"))
	check(ok["ok"], "an edit that compiles")
	if ok["ok"]:
		check(is_equal_approx(float(ok["script"].get_script_constant_map()["SMALL"]), 21.0), "the copy has the edit")
	check(is_equal_approx(EmpireHulls.SMALL, 13.0), "the game's class doesn't")
	# (its own name rewritten: CosmosTown.Builder is the copy's own)
	var town := MorpheasCompile.trial_source("class_name CosmosTown\nvar b = CosmosTown.Builder.new()\nfunc f(x: CosmosTown) -> CosmosTown:\n\treturn x\n")
	check(not town.contains("class_name") and town.contains("Builder.new()") and not town.contains("CosmosTown"), "self references rewritten (%s)" % town)


func test_new_asset_from_the_template() -> void:
	_mod = Mods.create("morpheas test")
	EditTarget.mod_id = _mod
	var r := MorpheasNew.create("Test Spire")
	check(not r.has("error"), "made (%s)" % str(r.get("error", "")))
	check(str(r.get("id", "")) == "test_spire", "its id from its name (%s)" % str(r.get("id", "")))
	var file := EditTarget.read_path(str(r.get("path", "")))
	check(file.begins_with(Mods.files_dir(_mod)), "into the mod (%s)" % file)
	check(not FileAccess.file_exists("res://scripts/world/assets/test_spire.gd"), "not into the game")
	var reg := EditTarget.read_path(CustomAssets.REGISTRY)
	var info := CustomAssets.info("test_spire", reg)
	check(not info.is_empty() and str(info["script"]) == "res://scripts/world/assets/test_spire.gd", "listed in the mod's data/assets.json")
	var a := MorpheasAdapters.find(MorpheasAdapters.all(reg), "asset:test_spire")
	check(not a.is_empty(), "Morpheas lists it")
	var c := MorpheasCompile.compile("res://scripts/world/assets/test_spire.gd", FileAccess.get_file_as_string(file))
	check(c["ok"], "the template compiles (%s)" % str(c.get("errors")))
	if c["ok"]:
		check(MorpheasAdapters.params_of(c["script"]).size() == 4, "its PARAMS are knobs")
		var made := CustomAssets.make(c["script"], 3)
		check(not made.has("error") and not (made["surfaces"] as Array).is_empty(), "it builds (%s)" % str(made.get("error", "")))
		var n := CustomAssets.node(made)
		check(n.get_child_count() == 1 and (n.get_child(0) as MeshInstance3D).mesh.get_faces().size() > 30, "into meshes")
		n.free()
	var again := MorpheasNew.create("Test Spire")
	check(str(again.get("id", "")) == "test_spire_2", "a second one gets its own id")
	# Duplicate as new asset: a game generator's code copied as a kit.
	var ship := MorpheasAdapters.find(MorpheasAdapters.all(), "ship")
	var d := MorpheasNew.duplicate_adapter(ship, "My hull", "sparta", {"size": "small"})
	check(not d.has("error"), "duplicated (%s)" % str(d.get("error", "")))
	var kit := EditTarget.read_path(str(d.get("kit", "")))
	check(FileAccess.file_exists(kit) and not FileAccess.get_file_as_string(kit).contains("class_name EmpireHulls"), "its kit: the code, without the class_name")
	var ka := MorpheasAdapters.find(MorpheasAdapters.all(reg), "asset:my_hull")
	check(not ka.is_empty() and str(ka["source"]) == str(d["kit"]), "Morpheas edits its kit")
	if not ka.is_empty():
		var out := {}
		var src := FileAccess.get_file_as_string(kit)
		var b: Callable = ka["build"]
		var t := WorkerThreadPool.add_task(func(): MorpheasBuild.work(out, str(ka["source"]), src, false, b, {"seed": 1, "emp": "sparta", "params": {"size": "small"}}))
		await _done(t)
		check(not (out.get("result", {}).get("surfaces", []) as Array).is_empty(), "the kit builds as the original did")


func test_the_registry_hook() -> void:
	var list := CustomAssets.list()
	check(list.any(func(x): return x["id"] == "waystone"), "the game lists the sample asset")
	var host := Node3D.new()
	tree.root.add_child(host)
	var n := CustomAssets.spawn("waystone", host, Transform3D.IDENTITY, 4)
	check(n != null and n.is_in_group(CustomAssets.GROUP), "spawned")
	for i in patience(120):   # (a wait: longer under load)
		await tree.process_frame
		if n.get_child_count() > 0:
			break
	check(n.get_child_count() > 0, "its mesh came in from the worker")
	check(CustomAssets.spawn("no_such", host) == null, "an unknown one: nothing")
	check(CustomAssets.spawn_near(tree, "waystone") == null, "no game: the hook does nothing")
	host.free()


# --- The debugger --------------------------------------------------------------------

const DEBUGGEE := """extends RefCounted

static func build(n: int) -> int:
	var total := 0
	for i in n:
		total += i
		total += _twice(i)
	var done := total * 2
	return done


static func _twice(x: int) -> int:
	var y := x * 2
	return y
"""


func _wait(cond: Callable, frames := 300) -> bool:
	for i in frames:
		if cond.call():
			return true
		await tree.process_frame
	return cond.call()


func _start(s: GDScript, n: int, out: Array) -> int:
	MorpheasDebug.begin(DEBUGGEE.count("\n") + 1)
	return WorkerThreadPool.add_task(func(): out.append(s.call("build", n)), false, "test debuggee")


func test_debugger_breakpoint_step_locals_eval() -> void:
	var stmts := MorpheasDebug.statement_lines(DEBUGGEE)
	check(stmts.has(4) and stmts.has(6) and stmts.has(13) and not stmts.has(3) and not stmts.has(1), "statements found (%s)" % str(stmts.keys()))
	MorpheasDebug.clear_breakpoints()
	MorpheasDebug.set_breakpoint(6, true)
	var c := MorpheasCompile.compile(PROBE, DEBUGGEE, true)
	check(c["ok"] and c["debug"], "compiled instrumented (%s)" % str(c.get("errors", c.get("debug_error", ""))))
	if not c["ok"]:
		return
	MorpheasCompile.keep(c["script"])
	var out: Array = []
	var t := _start(c["script"], 3, out)
	check(await _wait(MorpheasDebug.is_stopped), "stopped at the breakpoint")
	check_eq(int(MorpheasDebug.at.get("line", 0)), 6, "on its line")
	var f0: Dictionary = MorpheasDebug.at["frames"][0]
	check_eq(str(f0["fn"]), "build", "in build()")
	check(f0["locals"].has("n") and int(f0["locals"]["n"]) == 3, "the parameter's value (%s)" % str(f0["locals"]))
	check(f0["locals"].has("i") and int(f0["locals"]["i"]) == 0, "the loop's variable")
	check(f0["locals"].has("total") and int(f0["locals"]["total"]) == 0, "a local")
	var e := MorpheasDebug.evaluate("total + n * 10", f0["locals"], f0["obj"])
	check(e[0] and int(e[1]) == 30, "evaluated at the frame (%s)" % str(e))
	# Step over: the next line, same function.
	MorpheasDebug.resume(MorpheasDebug.STEP_OVER)
	check(await _wait(func(): return MorpheasDebug.is_stopped() and int(MorpheasDebug.at.get("line", 0)) == 7), "stepped over to line 7 (%s)" % str(MorpheasDebug.at.get("line")))
	# Step into: _twice's first line, a frame deeper.
	MorpheasDebug.resume(MorpheasDebug.STEP_INTO)
	check(await _wait(func(): return MorpheasDebug.is_stopped() and int(MorpheasDebug.at.get("line", 0)) == 13), "stepped into _twice (%s)" % str(MorpheasDebug.at.get("line")))
	check_eq((MorpheasDebug.at["frames"] as Array).size(), 2, "two frames on the stack")
	check(int(MorpheasDebug.at["frames"][0]["locals"].get("x", -1)) == 0, "the callee's parameter")
	# Step out: back in build().
	MorpheasDebug.resume(MorpheasDebug.STEP_OUT)
	check(await _wait(func(): return MorpheasDebug.is_stopped() and (MorpheasDebug.at["frames"] as Array).size() == 1), "stepped out")
	# A conditional breakpoint, then on to the end.
	MorpheasDebug.set_condition(6, "i == 2", 0)
	MorpheasDebug.resume(MorpheasDebug.RUN)
	check(await _wait(func(): return MorpheasDebug.is_stopped() and int(MorpheasDebug.at.get("line", 0)) == 6), "the condition's stop")
	if MorpheasDebug.is_stopped():
		check_eq(int(MorpheasDebug.at["frames"][0]["locals"].get("i", -1)), 2, "only when it holds")
	MorpheasDebug.resume(MorpheasDebug.RUN)
	check(await _wait(func(): return WorkerThreadPool.is_task_completed(t)), "ran to its end")
	WorkerThreadPool.wait_for_task_completion(t)
	MorpheasDebug.end()
	check(out.size() == 1 and int(out[0]) == 18, "the right result (%s)" % str(out))


func test_debugger_cancel_without_a_hang() -> void:
	MorpheasDebug.clear_breakpoints()
	MorpheasDebug.set_breakpoint(6, true)
	var c := MorpheasCompile.compile(PROBE, DEBUGGEE, true)
	MorpheasCompile.keep(c["script"])
	var out: Array = []
	var t := _start(c["script"], 50, out)
	check(await _wait(MorpheasDebug.is_stopped), "stopped")
	MorpheasDebug.cancel_build()
	check(await _wait(func(): return WorkerThreadPool.is_task_completed(t), 200), "cancelled: the worker let go and done")
	WorkerThreadPool.wait_for_task_completion(t)
	MorpheasDebug.end()
	check(out.size() == 1 and int(out[0]) > 0, "it ran on to the end (%s)" % str(out))
	# Plain builds: no hooks.
	var plain := MorpheasCompile.compile(PROBE, DEBUGGEE, false)
	check(not plain["debug"] and not (plain["script"] as GDScript).source_code.contains("MorpheasDebug"), "no breakpoints: the plain code")
	# Every generator instruments and compiles.
	for a in MorpheasAdapters.all():
		var src := FileAccess.get_file_as_string(str(a["source"]))
		var d := MorpheasCompile.compile(str(a["source"]), src, true)
		check(d["ok"] and d["debug"], "%s instruments (%s)" % [a["id"], str(d.get("debug_error", ""))])


func test_trace_finds_the_line() -> void:
	var ship := MorpheasAdapters.find(MorpheasAdapters.all(), "ship")
	MorpheasDebug.clear_breakpoints()
	var src := FileAccess.get_file_as_string(str(ship["source"]))
	MorpheasDebug.begin(src.count("\n") + 1, true)
	var out := {}
	var b: Callable = ship["build"]
	var t := WorkerThreadPool.add_task(func(): MorpheasBuild.work(out, str(ship["source"]), src, true, b, {"seed": 0, "emp": "athens", "params": {"size": "small"}}))
	await _done(t)
	var trace := {"records": MorpheasDebug.trace.duplicate(), "surfaces": out.get("surface_tris", [])}
	MorpheasDebug.end()
	check(not (trace["records"] as Array).is_empty(), "the trace recorded the builders (%d)" % (trace["records"] as Array).size())
	var hit := MorpheasBuild.line_for(trace, 0, 10)
	check(not hit.is_empty() and int(hit["line"]) > 0, "a triangle's line (%s)" % str(hit))
	if not hit.is_empty():
		var l: String = src.split("\n")[int(hit["line"]) - 1]
		check(l.contains("(") , "a line that makes something: %s" % l.strip_edges())


# --- The screen --------------------------------------------------------------------------

func _open() -> Control:
	var m: Control = load(SCENE).instantiate()
	tree.root.add_child(m)
	return m


func _built(m: Control, frames := 600) -> bool:
	return await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty(), frames)


func test_screen_builds_live_and_picks() -> void:
	var m := _open()
	check(await _built(m), "the first asset built")
	check(m.view.stats()["tris"] > 100, "the preview has triangles (%s)" % str(m.view.stats()))
	check(m.last.get("ok", false), "its build time known (%s)" % str(m.last))
	# Picking: a ray through the middle of the view.
	m.view.size = Vector2(640, 480)
	m.view.vp.size = Vector2i(640, 480)
	m.view.frame()
	var hit: Dictionary = m.view.pick(Vector2(320, 240))
	check(hit.has("node") and int(hit.get("face", -1)) >= 0, "a click in the middle picks a triangle (%s)" % str(hit))
	if hit.has("node"):
		m._on_picked(hit)
		check(m.inspect.target == hit["node"], "the inspector shows it")
	# A material's parameter, live: on a copy, not the game's shared material.
	var node: GeometryInstance3D = m.view.parts[0]["node"]
	var shared: Material = node.material_override
	m.inspect.select(node, 0)
	var key := "wear" if shared is ShaderMaterial else "roughness"
	m.inspect.apply(["shader" if shared is ShaderMaterial else "std", key], 0.123)
	var now: Material = node.material_override
	check(now != shared and now.has_meta("morpheas_copy"), "the material copied for the preview")
	var v: Variant = (now as ShaderMaterial).get_shader_parameter(key) if now is ShaderMaterial else now.get(key)
	check(is_equal_approx(float(v), 0.123), "the parameter applied (%s)" % str(v))
	if shared is ShaderMaterial:
		check(not is_equal_approx(float((shared as ShaderMaterial).get_shader_parameter(key)), 0.123), "the game's material as it was")
	m.free()


func test_const_round_trip() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("ship")
	check(await _built(m), "the ships built")
	var path := str(m.adapter["source"])
	var before: float = m.view.bounds().size.length()
	var disk := FileAccess.get_file_as_string(path)
	check(m._consts.has("SMALL"), "the script's constants in the inspector (%s)" % str(m._consts.keys()))
	m.inspect.apply(["const", "SMALL"], 26.0)
	check(m.code.text_of(path).contains("const SMALL := 26.0"), "the literal rewritten in the code")
	m.request_build(0.0)
	check(await _built(m), "rebuilt")
	await _wait(func(): return m.view.bounds().size.length() > before * 1.5, 120)
	check(m.view.bounds().size.length() > before * 1.5, "the preview follows the code (%.1f -> %.1f)" % [before, m.view.bounds().size.length()])
	var c: CodeEdit = m.code.edit()
	c.undo()
	check(m.code.text_of(path).contains("const SMALL := 13.0"), "one undo puts it back")
	check(FileAccess.get_file_as_string(path) == disk, "nothing written to disk")
	check(is_equal_approx(EmpireHulls.SMALL, 13.0), "the game's class untouched")
	m.free()


func test_editor_features() -> void:
	expect_errors = ["Parse Error", MorpheasCompile.SUFFIX]
	var m := _open()
	check(await _built(m), "built")
	await _wait(func(): return m._index_task < 0, 600)
	var code: MorpheasCode = m.code
	var c: CodeEdit = code.edit()
	check(c.gutters_draw_line_numbers and c.line_folding and c.auto_brace_completion_enabled and c.minimap_draw and c.caret_multiple and c.indent_automatic, "line numbers, folding, brackets, minimap, carets, indents")
	# Word wrap: on by default, Alt+Z / the toggle turns it off and on again for every open file.
	check(c.wrap_mode == TextEdit.LINE_WRAPPING_BOUNDARY and c.indent_wrapped_lines, "word wrap on, wrapped lines indented")
	code.toggle_wrap()
	check(c.wrap_mode == TextEdit.LINE_WRAPPING_NONE and not MorpheasCode.wrap, "wrap toggled off")
	code.toggle_wrap()
	check(c.wrap_mode == TextEdit.LINE_WRAPPING_BOUNDARY, "and on again")
	check(c.syntax_highlighter is CodeHighlighter and (c.syntax_highlighter as CodeHighlighter).has_keyword_color("func"), "GDScript coloured")
	check(code._outline.item_count > 3, "an outline of the symbols (%d)" % code._outline.item_count)
	# Comment toggle.
	c.set_caret_line(0)
	var l0 := c.get_line(0)
	code.toggle_comment()
	check(c.get_line(0) == "#" + l0, "Ctrl+/ comments")
	code.toggle_comment()
	check(c.get_line(0) == l0, "and uncomments")
	# Find / replace (regex) - then undone.
	code.open_find(false)
	code._find.text = "SMALL"
	code._search_lit()
	check(code.matches(c.text).size() >= 2, "find lights the matches")
	code._regex.button_pressed = true
	code._find.text = "const (SMALL|BIG) :="
	code._replace.text = "const $1 ="
	var n := code.replace_all()
	check(n == 2 and c.text.contains("const SMALL = 13.0"), "regex replace with groups (%d)" % n)
	c.undo()
	check(c.text.contains("const SMALL := 13.0"), "one undo step")
	code.close_find()
	# Completion's sources.
	var mem := code.members_of(code.current, c.text, "EmpireKit", 0)
	check(mem.any(func(x): return x[0] == "mat"), "a project class's members (EmpireKit.mat)")
	var mem2 := code.members_of(code.current, c.text, "ArrayMesh", 0)
	check(mem2.any(func(x): return x[0] == "add_surface_from_arrays"), "an engine class's methods")
	# Go to definition: across files.
	var d := code._definition(code.current, c, "Mesher", -1, -1)
	var line := -1
	for i in c.get_line_count():
		if c.get_line(i).contains("EmpireKit.Mesher.new()"):
			line = i
			break
	if line >= 0:
		var col := c.get_line(line).find("Mesher")
		d = code._definition(code.current, c, "Mesher", line, col)
	check(not d.is_empty() and str(d[0]).ends_with("empire_kit.gd"), "go to definition: EmpireKit.Mesher in its file (%s)" % str(d))
	# Duplicate and move lines, multi-caret.
	var lines := c.get_line_count()
	c.set_caret_line(5)
	c.duplicate_lines()
	check(c.get_line_count() == lines + 1, "duplicate line")
	c.undo()
	c.add_caret(6, 0)
	check(c.get_caret_count() == 2, "several carets")
	c.remove_secondary_carets()
	# A broken edit: marked, the preview kept.
	var tris: int = m.view.stats()["tris"]
	var bl := 0
	for i in c.get_line_count():
		if c.get_line(i).begins_with("static func build("):
			bl = i + 2
	c.set_line(bl, c.get_line(bl) + " +(")
	m.request_build(0.0)
	await _wait(func(): return m._task < 0 and not m._want and not (code.doc().errors as Array).is_empty(), 300)
	check(not (code.doc().errors as Array).is_empty(), "the error marked in the editor")
	check(m.view.stats()["tris"] == tris, "the preview kept on the last good build")
	c.undo()
	check(not code.is_dirty(code.current), "undone: clean again")
	# Find in files.
	m.find_in_files("class_name EmpireHulls")
	await _wait(func(): return m._find_task < 0, 300)
	check(m._find_out.any(func(x): return str(x[0]).ends_with("empire_hulls.gd")), "find in files")
	m.free()


func test_on_talos_rail_first() -> void:
	var first: Variant = null
	for t in TalosNav.TOOLS:
		if t is Array:
			first = t
			break
	check(first != null and first[0] == "morpheas", "the rail's first tool")
	check(TalosNav.PAGES[0] == "morpheas" and "morpheas" in TalosNav.TOOL_IDS and TalosNav.SCENES.has("morpheas"), "Ctrl+1, its own scene")
	check(TalosNav.start == "morpheas", "Talos opens on it")
	check(EditorIcons.get_icon("morpheas") != null, "its own icon")
	EditorDocs.use(EditorDocs.FILE)
	check(FileAccess.get_file_as_string(EditorDocs.FILE).contains("## morpheas |"), "its guide section")


func test_panels_minimise_maximise_restore() -> void:
	var m := _open()
	await _wait(func(): return m.panels.panels.size() == 5, 60)
	var P: MorpheasPanels = m.panels
	check(P.order == ["code", "assets", "preview", "inspector", "dock"], "every panel framed (%s)" % str(P.order))
	for id in P.order:
		var bs: Array = P.panels[id]["buttons"]
		check(bs.size() == 3 and (bs[0] as Button).icon != null and (bs[1] as Button).icon != null and (bs[2] as Button).icon != null, "%s: minimise, maximise, restore" % id)
	await tree.process_frame
	await tree.process_frame
	var code_w: Control = P.panels["code"]["wrap"]
	var wide := code_w.size.x
	# Minimise: folded to its strip, the preview's side takes the room.
	P.minimize("code")
	await tree.process_frame
	await tree.process_frame
	check(P.state("code") == "min" and not (P.panels["code"]["body"] as Control).visible, "code folded")
	check(code_w.size.x <= 64 and code_w.size.x < wide, "to a narrow strip (%.0f of %.0f px)" % [code_w.size.x, wide])
	# Restore: its default size again.
	P.restore("code")
	await tree.process_frame
	await tree.process_frame
	check(P.state("code") == "normal" and (P.panels["code"]["body"] as Control).visible, "code unfolded")
	check(absf(code_w.size.x - wide) <= 2.0, "at its default width (%.0f vs %.0f)" % [code_w.size.x, wide])
	# Maximise: the preview alone; the others hidden.
	P.maximize("preview")
	await tree.process_frame
	check(P.state("preview") == "max" and P.is_shown("preview"), "preview maximised")
	for id in ["code", "assets", "inspector", "dock"]:
		check(not P.is_shown(id), "%s hidden while the preview is maximised" % id)
	P.restore("preview")
	await tree.process_frame
	for id in P.order:
		check(P.is_shown(id) and P.state(id) == "normal", "%s back" % id)
	# A dragged splitter comes back with Restore; the assets' own toggle still works.
	var sp := code_w.get_parent() as SplitContainer
	var d0 := sp.split_offset
	sp.split_offset = d0 + 150
	P.restore("code")
	check(sp.split_offset == d0, "restore puts a dragged splitter back")
	m.toggle_assets()
	check(not P.is_shown("assets"), "Ctrl+B hides the assets")
	m.toggle_assets()
	check(P.is_shown("assets"), "and shows them")
	m.free()


# --- Bones and motion ----------------------------------------------------------------------

## The screen on adapter `id`, its build shown and its motion bound.
func _open_on(id: String, params := {}) -> Control:
	var m := _open()
	await _wait(func(): return m._task < 0 and not m._want and not m.view.busy(), 600)
	m.select(id)
	if not params.is_empty():
		m.params.merge(params, true)
		m.request_build(0.0)
		await tree.process_frame
	await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and m.view.anim._live and str(m.view.anim.owner_id) == id, 900)
	m.view.size = Vector2(640, 480)
	m.view.vp.size = Vector2i(640, 480)
	m.view.frame()
	return m


func _bone_of(m: Control, name: String) -> Dictionary:
	for b in m.view.shown_bones():
		if str(b["name"]) == name:
			return b
	return {}


func test_skeleton_shown_matches_bones() -> void:
	var m: Control = await _open_on("mammoth")
	var shown: Array = m.view.shown_bones()
	check_eq(shown.size(), CosmosMammoth.BONES.size(), "every bone of BONES drawn")
	for i in mini(shown.size(), CosmosMammoth.BONES.size()):
		var row: Array = CosmosMammoth.BONES[i]
		check(str(shown[i]["name"]) == str(row[0]) and int(shown[i]["parent"]) == int(row[1]), "%s: its name and parent" % row[0])
		check((shown[i]["rest"] as Vector3).is_equal_approx(row[2]), "%s: its rest where BONES has it (%s)" % [row[0], shown[i]["rest"]])
	check(m.view._bones != null and m.view._bones.visible, "drawn over the model (one mesh of lines)")
	check(m.view.parts.any(func(p): return (p["node"] as MeshInstance3D).skin != null), "the body skinned to the skeleton")
	check(m.view.anim.kind == "rig" and m.view.anim.bones_editable, "moved by its Rig, its bones the code's")
	# The inspector lists them, each under its parent.
	var n := [0]
	var walk := func(f: Callable, it: TreeItem) -> void:
		if it.get_metadata(0) is Dictionary:
			n[0] += 1
		for c in it.get_children():
			f.call(f, c)
	walk.call(walk, m.inspect.nodes.get_root())
	check_eq(n[0], CosmosMammoth.BONES.size(), "the inspector's tree lists the bones")
	m.view.set_bones(false)
	await tree.process_frame
	check(not m.view._bones.visible and m.view.pick_bone(Vector2(320, 240), 1000.0).is_empty(), "Bones off: none drawn or picked")
	m.free()


func test_pick_a_bone_and_its_pose() -> void:
	var m: Control = await _open_on("mammoth")
	m.view.anim.set_playing(false)
	var head := _bone_of(m, "head")
	var at: Vector2 = m.view.to_view(head["at"])
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = at
	press.pressed = true
	m.view._gui_input(press)
	var rel := press.duplicate()
	rel.pressed = false
	m.view._gui_input(rel)
	check(m.view.bone == int(head["bone"]), "a click on the head's joint picks it (%d)" % m.view.bone)
	check(m.inspect.bone == int(head["bone"]) and m.inspect.target == head["sk"], "the inspector shows it")
	var txt := []
	var it: TreeItem = m.inspect.props.get_root().get_first_child()
	while it:
		txt.append(it.get_text(0))
		for c in it.get_children():
			txt.append("%s=%s" % [c.get_text(0), c.get_text(1)])
		it = it.get_next()
	var all := " ".join(txt)
	check(all.contains("Bone: head") and all.contains("parent=\"neck\"") and all.contains("rest position (BONES)"), "its name, parent and rest (%s)" % all.left(300))
	check(m.inspect._pose_items.has("rotation_degrees"), "its live pose")
	# Picked in the inspector's tree: lit in the preview.
	m.inspect.select_bone(head["sk"], 0)
	m.inspect._on_node_selected()
	m.view.select_bone(head["sk"], 0)
	check(m.view.bone == 0, "picked from the tree")
	m.free()


func test_bone_rest_edit_round_trip() -> void:
	var m: Control = await _open_on("mammoth")
	var path := str(m.adapter["source"])
	var disk := FileAccess.get_file_as_string(path)
	var b := _bone_of(m, "trunk5")
	m.view.select_bone(b["sk"], int(b["bone"]))
	m.inspect.select_bone(b["sk"], int(b["bone"]))
	m.inspect.apply(["bone_rest", int(b["bone"])], Vector3(0.0, 0.2, -1.5))
	check(m.code.text_of(path).contains("[\"trunk5\", 13, Vector3(0.0, 0.2, -1.5)],"), "the BONES row rewritten in the code")
	await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and m.view.anim._live and not _bone_of(m, "trunk5").is_empty() \
		and (_bone_of(m, "trunk5")["rest"] as Vector3).is_equal_approx(Vector3(0.0, 0.2, -1.5)), 600)
	check((_bone_of(m, "trunk5")["rest"] as Vector3).is_equal_approx(Vector3(0.0, 0.2, -1.5)), "rebuilt: the skeleton has it")
	check(m.view.bone >= 0 and m.view.bone_sk.get_bone_name(m.view.bone) == "trunk5", "still picked after the rebuild")
	# The drag gizmo: the picked joint dragged moves its rest as much.
	var moved: Vector3 = m.view.drag_bone_to(m.view.bone_sk.global_transform * m.view.bone_sk.get_bone_global_pose(m.view.bone).origin + Vector3(0, 0.1, 0))
	check(moved.is_equal_approx(Vector3(0.0, 0.3, -1.5)), "a drag up 0.1 m: its rest up 0.1 (%s)" % moved)
	var c: CodeEdit = m.code.edit()
	c.undo()
	check(m.code.text_of(path) == disk, "one undo puts it back")
	check(FileAccess.get_file_as_string(path) == disk, "nothing written to disk")
	check((CosmosMammoth.BONES[14][2] as Vector3).is_equal_approx(Vector3(0, 0.34, -1.28)), "the game's class untouched")
	check(MorpheasInspect.rewrite_bone("const X := 1\n", "head", Vector3.ONE).is_empty(), "no BONES: nothing to rewrite")
	m.free()


func test_playing_advances_the_pose() -> void:
	var m: Control = await _open_on("fox")
	var A: MorpheasAnim = m.view.anim
	check(A.playing and A.kind == "rig", "it plays its Rig")
	A.set_input("speed", 3.0)
	A.set_input("idle", false)
	var leg := _bone_of(m, "fl_up")
	var sk: Skeleton3D = leg["sk"]
	var t0 := A.t
	var q0 := sk.get_bone_pose_rotation(int(leg["bone"]))
	var moved := false
	for i in 60:
		await tree.process_frame
		if not sk.get_bone_pose_rotation(int(leg["bone"])).is_equal_approx(q0):
			moved = true
	check(A.t > t0, "the time runs (%.3f -> %.3f)" % [t0, A.t])
	check(moved, "the leg swings")
	A.set_playing(false)
	var t1 := A.t
	var q1 := sk.get_bone_pose_rotation(int(leg["bone"]))
	for i in 5:
		await tree.process_frame
	check(A.t == t1 and sk.get_bone_pose_rotation(int(leg["bone"])).is_equal_approx(q1), "paused: still")
	check(m.find_child("AnimBar", true, false).visible and A._inputs.size() >= 4 and m.find_child("In_speed", true, false) != null, "its bar: play, rate, the Rig's inputs")
	m.free()


func test_rig_edit_rebuilds_with_the_animation_running() -> void:
	var m: Control = await _open_on("mammoth")
	var A: MorpheasAnim = m.view.anim
	A.set_input("speed", 1.5)
	for i in 30:
		await tree.process_frame
	var t0 := A.t
	var rig0: Object = A._a.get("rig")
	var path := str(m.adapter["source"])
	var c: CodeEdit = m.code.edit()
	var line := -1
	for i in c.get_line_count():
		if c.get_line(i).contains("var stride := 0.6"):
			line = i
	check(line >= 0, "Rig's stride in the code")
	c.set_line(line, c.get_line(line).replace("var stride := 0.6", "var stride := 0.9"))
	m.request_build(0.0)
	await _wait(func(): return A._live and A._a.get("rig") != rig0 and m._task < 0 and not m.view.busy(), 600)
	var rig1: Object = A._a.get("rig")
	check(rig1 != null and rig1 != rig0, "a new Rig from the edited code")
	check(A.playing and A.t >= t0, "still playing, its time kept (%.2f -> %.2f)" % [t0, A.t])
	check(float(rig1.get("t")) > 0.5, "the new rig warmed up to the time (its t %.2f)" % float(rig1.get("t")))
	var leg := _bone_of(m, "fl_up")
	var q0: Quaternion = (leg["sk"] as Skeleton3D).get_bone_pose_rotation(int(leg["bone"]))
	var moved := false
	for i in 40:
		await tree.process_frame
		if not (leg["sk"] as Skeleton3D).get_bone_pose_rotation(int(leg["bone"])).is_equal_approx(q0):
			moved = true
	check(moved, "and moving")
	c.undo()
	check(FileAccess.get_file_as_string(path) == m.code.text_of(path), "undone")
	m.free()


func test_breakpoint_inside_rig_step() -> void:
	var a := MorpheasAdapters.find(MorpheasAdapters.all(), "fox")
	var path := str(a["source"])
	var src := FileAccess.get_file_as_string(path)
	var lines := src.split("\n")
	var bl := -1
	for i in lines.size():
		if lines[i].strip_edges().begins_with("var vu := v / maxf(size, 0.05)"):
			bl = i + 1
	check(bl > 0 and MorpheasDebug.statement_lines(src).has(bl), "a statement of Rig.step (line %d)" % bl)
	MorpheasDebug.clear_breakpoints()
	MorpheasDebug.set_breakpoint(bl, true)
	MorpheasDebug.begin(lines.size())
	var out := {}
	var b: Callable = a["build"]
	var ctx := {"seed": 3, "emp": "", "params": MorpheasAdapters.defaults(a)}
	var t := WorkerThreadPool.add_task(func(): MorpheasBuild.work(out, path, src, true, b, ctx), false, "test rig debug")
	check(await _wait(MorpheasDebug.is_stopped, 600), "the build stopped inside Rig.step")
	check_eq(int(MorpheasDebug.at.get("line", 0)), bl, "on its line")
	var f0: Dictionary = MorpheasDebug.at.get("frames", [{}])[0]
	check(str(f0.get("fn", "")) == "Rig.step" and (f0.get("locals", {}) as Dictionary).has("delta"), "in Rig.step, its locals (%s)" % str(f0.get("fn", "")))
	MorpheasDebug.resume(MorpheasDebug.RUN)
	await _done(t)
	MorpheasDebug.end()
	var r: Dictionary = out.get("result", {})
	check(r.get("anim", {}).get("rig") != null, "built, its rig")
	# The preview's frames run the same instrumented copy on the main thread: never stopping.
	MorpheasDebug.begin(lines.size())
	var rig: Object = r["anim"]["rig"]
	rig.call("step", 0.016, 1.0, 0.5, false, false)
	check(not MorpheasDebug.is_stopped(), "a main-thread step runs through the breakpoint")
	MorpheasDebug.end()
	if r.get("node") is Node:
		(r["node"] as Node).free()


func test_shader_and_kit_motion() -> void:
	var m: Control = await _open_on("dragonfly")
	var A: MorpheasAnim = m.view.anim
	check(A.kind == "shader", "the dragonfly moves in its shader")
	var wing: ShaderMaterial = null
	for e in A._mats:
		if e[1].has("flap"):
			wing = e[0]
	check(wing != null, "its wings' material")
	if wing:
		var p0 := float(wing.get_shader_parameter("phase"))
		for i in 5:
			await tree.process_frame
		check(not is_equal_approx(float(wing.get_shader_parameter("phase")), p0), "their beat driven")
	m.select("monster")
	await _wait(func(): return A._live and A.owner_id == "monster" and m._task < 0 and not m.view.busy(), 600)
	check(A.kind == "clock", "a monster's sway on the preview's clock")
	A.set_playing(false)
	var mats: Array = A._mats.filter(func(e): return e[1].has("clock"))
	await tree.process_frame
	A.set_playing(true)
	for i in 5:
		await tree.process_frame
	check(not mats.is_empty() and float((mats[0][0] as ShaderMaterial).get_shader_parameter("clock")) > 0.0, "its clock set")
	m.select("fauna")
	await _wait(func(): return A._live and A.owner_id == "fauna" and m._task < 0 and not m.view.busy(), 600)
	check(A.kind == "creature", "the kit's animal moves")
	A.set_input("speed", 2.0)
	A.set_input("idle", false)
	var cr: CosmosCreature = m.view.root.get_child(0) as CosmosCreature
	var legs: Array = cr._legs if cr else []
	check(not legs.is_empty(), "its legs on pivots (no skeleton)")
	if not legs.is_empty():
		var r0: float = (legs[0][0] as Node3D).rotation.x
		for i in 10:
			await tree.process_frame
		check(not is_equal_approx((legs[0][0] as Node3D).rotation.x, r0), "swinging with its gait")
	m.free()


func test_character_clips_listed_and_played() -> void:
	var a := MorpheasAdapters.find(MorpheasAdapters.all(), "character")
	check(not a.is_empty() and str(a["category"]) == "Characters", "a Characters adapter")
	check((a["params"][0][2] as Array).has("player") and (a["params"][0][2] as Array).has("pirate"), "the Blender characters listed (%s)" % str(a["params"][0][2]))
	var m: Control = await _open_on("character")
	var A: MorpheasAnim = m.view.anim
	check(A.kind == "clips" and not A.bones_editable, "its clips played, its bones read-only")
	var clips: Array = A.defs[0][2] if not A.defs.is_empty() else []
	check(clips.size() > 3 and clips.has("idle") and clips.has("walk"), "its clips listed (%s)" % str(clips))
	check(m.view.shown_bones().size() > 10, "its skeleton drawn (%d bones)" % m.view.shown_bones().size())
	A.set_input("clip", "walk")
	await tree.process_frame
	var b: Dictionary = m.view.shown_bones()[m.view.shown_bones().size() / 2]
	var q0: Transform3D = (b["sk"] as Skeleton3D).get_bone_global_pose(int(b["bone"]))
	var moved := false
	var foot := {}
	for x in m.view.shown_bones():
		if str(x["name"]).to_lower().contains("foot") or str(x["name"]).to_lower().contains("shin"):
			foot = x
			break
	var f0 := Transform3D()
	if not foot.is_empty():
		f0 = (foot["sk"] as Skeleton3D).get_bone_global_pose(int(foot["bone"]))
	for i in 20:
		await tree.process_frame
		if not foot.is_empty() and not (foot["sk"] as Skeleton3D).get_bone_global_pose(int(foot["bone"])).is_equal_approx(f0):
			moved = true
		if not (b["sk"] as Skeleton3D).get_bone_global_pose(int(b["bone"])).is_equal_approx(q0):
			moved = true
	check(moved, "the walk plays")
	check(A._ap != null and A._ap.current_animation == "walk", "the clip picked")
	m.free()


# --- Materials, shaders and textures ---------------------------------------------------------

const EMPIRE_SHADER := "res://shaders/world/empire.gdshader"
const LOD_INC := "res://shaders/world/lod_morph.gdshaderinc"


## The screen on adapter `id`, built.
func _screen_on(id: String) -> Control:
	var m := _open()
	await _built(m)
	if str(m.adapter.get("id", "")) != id:
		m.select(id)
		await _built(m)
	return m


## The preview's materials running shader file `path` (the game's path).
func _mats_on(m: Control, path: String) -> Array:
	var out: Array = []
	for slot in MorpheasShader.slots(m.view.root):
		var sm := slot[3] as ShaderMaterial
		if sm and sm.shader and str(sm.get_meta("morpheas_shader_path", sm.shader.resource_path)) == path:
			out.append(sm)
	return out


func _live_done(m: Control) -> bool:
	await tree.process_frame   # (the editor's text_changed comes a frame on)
	await tree.process_frame
	return await _wait(func(): return not m.mats.live.busy(), 600)


func test_shader_live_edit_on_the_copy() -> void:
	var m := await _screen_on("ship")
	var game: Shader = load(EMPIRE_SHADER)
	var game_code := game.code
	var before := _mats_on(m, EMPIRE_SHADER)
	check(not before.is_empty(), "the ship's hull runs empire.gdshader")
	# The materials list their shader: the inspector's row opens it.
	var hull: GeometryInstance3D = m.view.parts[0]["node"]
	m.inspect.select(hull, 0)
	m.inspect.shader_open.emit(EMPIRE_SHADER)
	check(m.code.current == EMPIRE_SHADER, "the shader opened in the code editor")
	var c: CodeEdit = m.code.edit()
	check(c.syntax_highlighter is CodeHighlighter and (c.syntax_highlighter as CodeHighlighter).has_keyword_color("uniform") and (c.syntax_highlighter as CodeHighlighter).has_keyword_color("vec3"), "shader code coloured")
	check(not c.gutters_draw_breakpoints_gutter and c.delimiter_comments.has("//"), "its comments, no breakpoints")
	check(m.code._outline.item_count > 10, "an outline of its uniforms and functions (%d)" % m.code._outline.item_count)
	# Completion: keywords, built-ins, the file's uniforms, an include's functions.
	var syms := MorpheasShader.symbols(EMPIRE_SHADER, c.text, m.code.text_of)
	check(syms.any(func(s): return s["name"] == "emblem" and s["kind"] == "uniform"), "its uniforms known")
	check(syms.any(func(s): return str(s["path"]) == LOD_INC), "its include's symbols known")
	# Go to definition: the include line opens the include.
	var inc_line := -1
	for i in c.get_line_count():
		if c.get_line(i).contains("#include"):
			inc_line = i
			break
	var d := MorpheasShader.definition(EMPIRE_SHADER, c.text, "include", inc_line, m.code.text_of)
	check(not d.is_empty() and str(d[0]) == LOD_INC, "the #include goes to its file (%s)" % str(d))
	# A GDScript's preload of a shader: Ctrl+click opens it.
	check(MorpheasShader.path_at("const SHADER := preload(\"%s\")" % EMPIRE_SHADER, 30) == EMPIRE_SHADER, "a preload's path opens the shader")
	# Live: a new uniform appears on the preview's copies, not on the game's shader.
	c.set_line(c.get_line_count() - 1, c.get_line(c.get_line_count() - 1) + "\nuniform float morpheas_probe = 0.25;")
	check(await _live_done(m), "compiled")
	var after := _mats_on(m, EMPIRE_SHADER)
	check(not after.is_empty() and after.all(func(x): return x.has_meta("morpheas_copy") and x.shader != game), "the preview's materials run copies with the new shader")
	check(after.all(func(x): return (x.shader as Shader).get_shader_uniform_list().any(func(u): return u["name"] == "morpheas_probe")), "with the edit")
	check(before.all(func(x): return x.shader == game), "the game's materials keep the game's shader")
	check(game.code == game_code and not game.get_shader_uniform_list().any(func(u): return u["name"] == "morpheas_probe"), "the game's shader untouched")
	check(FileAccess.get_file_as_string(EMPIRE_SHADER) == game_code, "the file on disk untouched")
	var glass := _mats_on(m, "res://shaders/world/glow.gdshader")
	check(glass.all(func(x): return not x.has_meta("morpheas_copy")), "other shaders' materials left alone")
	# A rebuild: the live shader goes on the new build's materials too.
	m.request_build(0.0)
	await _built(m)
	await tree.process_frame
	check(_mats_on(m, EMPIRE_SHADER).all(func(x): return (x.shader as Shader).get_shader_uniform_list().any(func(u): return u["name"] == "morpheas_probe")), "a rebuild keeps the edited shader")
	# Revert: the game's shader back.
	m.code.revert(EMPIRE_SHADER)
	check(await _live_done(m), "reverted")
	check(_mats_on(m, EMPIRE_SHADER).all(func(x): return x.shader == game), "reverted: the game's shader again")
	m.free()


func test_shader_error_on_its_line_and_includes() -> void:
	expect_errors = ["Shader compilation failed", "Expected", "Invalid assignment"]
	var m := await _screen_on("ship")
	m.code.open_file(EMPIRE_SHADER)
	var c: CodeEdit = m.code.edit()
	c.set_line(c.get_line_count() - 1, c.get_line(c.get_line_count() - 1) + "\nuniform float morpheas_good = 1.0;")
	await _live_done(m)
	var good: Shader = _mats_on(m, EMPIRE_SHADER)[0].shader
	var bad_line := -1
	for i in c.get_line_count():
		if c.get_line(i).begins_with("void fragment()"):
			bad_line = i + 2
			break
	c.set_line(bad_line - 2, c.get_line(bad_line - 2) + "\n\tfloat morpheas_bad = ;")   # (a new line after `void fragment() {`)
	check(await _live_done(m), "compiled")
	var errs: Array = m.code.doc().errors
	check(not errs.is_empty(), "the error marked")
	if not errs.is_empty():
		check(absi(int(errs[0][0]) - bad_line) <= 1, "on its line (%d, got %d: %s)" % [bad_line, int(errs[0][0]), str(errs[0][1])])
	check(_mats_on(m, EMPIRE_SHADER).all(func(x): return x.shader == good), "the preview keeps the last good shader")
	c.remove_line_at(bad_line - 1)
	await _live_done(m)
	check((m.code.doc().errors as Array).is_empty(), "fixed: the marks gone")
	m.code.revert(EMPIRE_SHADER)
	# An include: edited, every preview shader that includes it compiles again with it.
	m.code.open_file(LOD_INC)
	var ci: CodeEdit = m.code.edit()
	ci.set_line(0, "uniform float morpheas_inc_probe = 0.5;\n" + ci.get_line(0))
	check(await _live_done(m), "the include compiled into its shaders")
	var on := _mats_on(m, EMPIRE_SHADER)
	check(not on.is_empty() and on.all(func(x): return x.has_meta("morpheas_copy") and (x.shader as Shader).get_shader_uniform_list().any(func(u): return u["name"] == "morpheas_inc_probe")), "the include's edit in the ship's shader")
	check(not (load(LOD_INC) as ShaderInclude).code.contains("morpheas_inc_probe"), "the game's include untouched")
	# A broken include: its own line marked.
	ci.set_line(0, ci.get_line(0) + "\nfloat morpheas_bad = ;")
	await _live_done(m)
	check(not (m.code.doc().errors as Array).is_empty() and absi(int(m.code.doc().errors[0][0]) - 2) <= 1, "the include's error on its own line (%s)" % str(m.code.doc().errors))
	m.code.revert(LOD_INC)
	await _live_done(m)
	m.free()


func test_shader_saved() -> void:
	_mod = Mods.create("morpheas shader test")
	EditTarget.mod_id = _mod
	var m := await _screen_on("ship")
	m.code.open_file(EMPIRE_SHADER)
	var c: CodeEdit = m.code.edit()
	var disk := FileAccess.get_file_as_string(EMPIRE_SHADER)
	c.set_line(c.get_line_count() - 1, c.get_line(c.get_line_count() - 1) + "\nuniform float morpheas_saved = 0.5;")
	await _live_done(m)
	check(m.save(), "saved")
	var into := EditTarget.write_path(EMPIRE_SHADER)
	check(into.begins_with(Mods.files_dir(_mod)) and FileAccess.get_file_as_string(into).contains("morpheas_saved"), "into the mod (%s)" % into)
	check(FileAccess.get_file_as_string(EMPIRE_SHADER) == disk, "the game's file untouched")
	check(not m.code.is_dirty(EMPIRE_SHADER), "clean after the save")
	await tree.process_frame
	await _live_done(m)
	check(_mats_on(m, EMPIRE_SHADER).all(func(x): return (x.shader as Shader).get_shader_uniform_list().any(func(u): return u["name"] == "morpheas_saved")), "the preview runs what was saved")
	m.free()


func test_material_value_written_back() -> void:
	var m := await _screen_on("town")
	var node: GeometryInstance3D = m.view.parts[0]["node"]
	m.inspect.select(node, 0)
	var src_path := str(m.adapter["source"])
	# A literal in the generator's code: set_shader_parameter("glow_color", Color(...)).
	var home: Array = m.mats.home_of("shader", "glow_color", node.material_override)
	check(home[0] and str(home[1]).contains("cosmos_town.gd"), "glow_color's home: the code (%s)" % str(home))
	var p: Dictionary = m.mats.write_back("shader", "glow_color", Color(0.2, 0.4, 0.6))
	check(p.get("ok", false), "written (%s)" % str(p.get("why", "")))
	check(m.code.text_of(src_path).contains("set_shader_parameter(\"glow_color\", Color(0.2, 0.4, 0.6))"), "the literal rewritten in the code")
	m.code.show_file(src_path)
	m.code.edit().undo()
	check(m.code.text_of(src_path).contains("set_shader_parameter(\"glow_color\", Color(1.0, 0.55, 0.18))"), "one undo puts it back")
	# Set by code that isn't a literal: live only, said so.
	var h2: Array = m.mats.home_of("shader", "cyclopean", node.material_override)
	check(not h2[0] and str(h2[1]) != "", "a computed value can't be written (%s)" % str(h2[1]))
	# A uniform's default in the shader: one the code never sets (a ship's hull, empire.gdshader).
	m.select("ship")
	await _built(m)
	node = m.view.parts[0]["node"]
	m.inspect.select(node, 0)
	var mat: ShaderMaterial = node.material_override
	var uname := ""
	for u in mat.shader.get_shader_uniform_list():
		if int(u["type"]) == TYPE_FLOAT:
			var pl: Dictionary = m.mats.plan("shader", str(u["name"]), mat, 0.5, false)
			if pl.get("ok", false) and str(pl["path"]).ends_with(".gdshader"):
				uname = str(u["name"])
				break
	check(uname != "", "a uniform whose default can be written")
	if uname != "":
		var sp := str(mat.get_meta("morpheas_shader_path", mat.shader.resource_path))
		var shader_disk := FileAccess.get_file_as_string(sp)
		var w: Dictionary = m.mats.write_back("shader", uname, 0.375)
		check(w.get("ok", false) and m.code.text_of(sp).contains(uname) and RegEx.create_from_string("uniform\\s+float\\s+" + uname + "\\b[^;]*=\\s*0\\.375;").search(m.code.text_of(sp)) != null, "the uniform's default rewritten (%s)" % str(w))
		check(m.code.current == sp, "its shader shown")
		m.code.edit().undo()
		check(m.code.text_of(sp) == shader_disk, "one undo puts it back")
		check(FileAccess.get_file_as_string(sp) == shader_disk, "nothing written to disk")
	# The pure helpers.
	check(str(MorpheasShader.rewrite_uniform_default("uniform vec3 tint : source_color = vec3(1.0, 0.5, 0.2); // x", "tint", Color(0.1, 0.2, 0.3))[1]) == "uniform vec3 tint : source_color = vec3(0.1, 0.2, 0.3); // x", "a vec3 default from a colour")
	check(str(MorpheasShader.rewrite_uniform_default("uniform float k;", "k", 2.0)[1]) == "uniform float k = 2.0;", "a default added")
	var rw: Variant = MorpheasShader.rewrite_code_param("\tm.set_shader_parameter(\"tex\", preload(\"res://a.png\"))", "shader", "tex", load("res://data/sprites/fx_android_arrow.png"))
	check(rw is Array and str(rw[1]).contains("preload(\"res://data/sprites/fx_android_arrow.png\")"), "a preload's path rewritten (%s)" % str(rw))
	m.free()


func test_texture_adapters_and_2d_preview() -> void:
	var all := MorpheasAdapters.all()
	check(MorpheasAdapters.CATEGORIES.has("Textures"), "a Textures category")
	var noise := MorpheasAdapters.find(all, "tex_noise")
	check(not noise.is_empty() and noise["category"] == "Textures", "the shared noise's adapter")
	var out: Dictionary = await _build(noise)
	var r: Dictionary = out.get("result", {})
	check(not r.has("error") and (r.get("textures", []) as Array).size() == 1, "it builds (%s)" % str(r.get("error", "")))
	if (r.get("textures", []) as Array).size() == 1:
		check(r["textures"][0]["kind"] == "3d" and (r["textures"][0]["images"] as Array).size() == 64, "64 slices")
	var imp: Dictionary = (await _build(MorpheasAdapters.find(all, "tex_impostors"))).get("result", {})
	check((imp.get("textures", []) as Array).size() == 2 and imp["textures"][0]["image"] is Image, "the impostors' colours and normals (%s)" % str(imp.get("error", "")))
	for id in ["tex_planet", "tex_star", "tex_sky"]:
		var rr: Dictionary = (await _build(MorpheasAdapters.find(all, id))).get("result", {})
		check((rr.get("textures", []) as Array).size() == 1 and rr["textures"][0]["kind"] == "viewport", "%s drawn into a viewport (%s)" % [id, str(rr.get("error", ""))])
	# The screen: a texture generator shows in 2D, its slices, channels, tiling.
	var m := await _screen_on("tex_noise")
	await _wait(func(): return m.mats.textures.visible and m.mats.textures.tex is Texture2D, 120)
	var T: MorpheasTextures = m.mats.textures
	check(T.visible and not m.view.visible, "shown in 2D")
	check(T.tex is Texture2D and (T.tex as Texture2D).get_width() == 64, "a slice drawn (%s)" % str(T.tex))
	check(T._slice_box.visible and int(T._slice.max_value) == 63, "a slice slider for its depth")
	T.set_slice(5)
	check(T.slice == 5 and T._info.text.contains("slice 6 of 64"), "another slice (%s)" % T._info.text)
	T.set_channel(1)
	check(int((T._pic.material as ShaderMaterial).get_shader_parameter("channel")) == 1, "the red channel alone")
	T.set_tiling(true)
	check(T.tiling, "tiled")
	check(m.view.stats()["tris"] == 2, "its quad in 3D")
	# Its code edited: a rebuild with the edit (the noise's size).
	var c: CodeEdit = m.code.edit()
	var src: String = c.text
	c.text = src.replace("const NOISE_SIZE := 64", "const NOISE_SIZE := 32")
	m.request_build(0.0)
	await _built(m)
	await _wait(func(): return T.tex is Texture2D and (T.tex as Texture2D).get_width() == 32, 300)
	check(T.tex is Texture2D and (T.tex as Texture2D).get_width() == 32, "the edit rebuilt it (%s)" % str(T.tex))
	check(Cosmos.NOISE_SIZE == 64, "the game's class untouched")
	c.text = src
	m.select("ship")
	await _built(m)
	check(not T.visible and m.view.visible, "another asset: back to 3D")
	m.free()


func test_texture_swapped_on_a_material() -> void:
	var m := await _screen_on("ship")
	# A file on a standard material (the windows' albedo).
	var glass_node: GeometryInstance3D = null
	for p in m.view.parts:
		if p["node"].material_override is BaseMaterial3D:
			glass_node = p["node"]
	check(glass_node != null, "the ship's windows: a standard material")
	if glass_node:
		var game_glass: Material = glass_node.material_override
		m.inspect.select(glass_node, 0)
		m.mats.swap("std", "albedo_texture", "file", "res://data/sprites/fx_android_arrow.png")
		var now: BaseMaterial3D = glass_node.material_override
		check(now != game_glass and now.has_meta("morpheas_copy") and now.albedo_texture != null and now.albedo_texture.resource_path == "res://data/sprites/fx_android_arrow.png", "the file on the preview's copy")
		check((game_glass as BaseMaterial3D).albedo_texture == null, "the game's material as it was")
		var row: TreeItem = null
		for it in m.inspect.props.get_root().get_children():
			for k in it.get_children():
				if k.get_text(0) == "albedo_texture":
					row = k
		check(row != null and row.get_icon(1) != null, "its thumbnail in the inspector")
	# A procedural one on a shader's sampler: the shared noise into the hull's noise_tex.
	var hull: GeometryInstance3D = m.view.parts[0]["node"]
	m.inspect.select(hull, 0)
	m.mats.swap("shader", "noise_tex", "adapter", "tex_noise")
	await _wait(func(): return m.mats._swap_task < 0, 600)
	await tree.process_frame
	var hm: ShaderMaterial = hull.material_override
	check(hm.has_meta("morpheas_copy") and hm.get_shader_parameter("noise_tex") is ImageTexture3D and hm.get_shader_parameter("noise_tex") != Cosmos.noise_ready(), "the procedural texture on the copy (%s)" % str(hm.get_shader_parameter("noise_tex")))
	# A 2D picture can't go in a 3D sampler.
	var before: Variant = hm.get_shader_parameter("noise_tex")
	m.mats.swap("shader", "noise_tex", "file", "res://data/sprites/fx_android_arrow.png")
	check(hm.get_shader_parameter("noise_tex") == before, "a 2D picture refused for a 3D sampler")
	# A material's texture opened in 2D.
	m.inspect.texture_view.emit(before, "noise_tex", EMPIRE_SHADER)
	check(m.mats.textures.visible and m.mats.textures._slice_box.visible, "opened in 2D, its slices")
	m.free()
