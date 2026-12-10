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
	for c in ["Roads", "Fauna", "Rocks", "Planets", "Space", "Custom"]:   # (what's still made by code: world fields, motion previews - the assets are models)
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
	var d := MorpheasNew.duplicate_adapter(ship, "My hull", "sparta", {"size": "fighter"})
	check(not d.has("error"), "duplicated (%s)" % str(d.get("error", "")))
	var kit := EditTarget.read_path(str(d.get("kit", "")))
	check(FileAccess.file_exists(kit) and not FileAccess.get_file_as_string(kit).contains("class_name EmpireHulls"), "its kit: the code, without the class_name")
	var ka := MorpheasAdapters.find(MorpheasAdapters.all(reg), "asset:my_hull")
	check(not ka.is_empty() and str(ka["source"]) == str(d["kit"]), "Morpheas edits its kit")
	var size_knob: Array = (ka.get("params", []) as Array).filter(func(k): return str(k[0]) == "size")
	check(not size_knob.is_empty() and str(size_knob[0][1]) == "fighter", "it opens as what was duplicated - a fighter (%s)" % str(size_knob))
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

func _open(all_panels := true) -> Control:
	var m: Control = load(SCENE).instantiate()
	tree.root.add_child(m)
	if all_panels:
		m.panels.restore_all()   # (the tests' layout: every panel open - Morpheas opens with the code and dock closed)
	return m


## The assets' reference pictures (data/asset_refs.json): each entry an adapter, each group a look or a knob of it,
## each file there; picked by the look and the knobs; Tools > References shows them, a click over the viewport.
func test_reference_pictures() -> void:
	var R: GDScript = load("res://scripts/editor/morpheas/morpheas_refs.gd")
	var all: Dictionary = R.read_all()
	var ads := MorpheasAdapters.all()
	check(all.size() > 10, "references for many assets (%d)" % all.size())
	for id: String in all:
		if id.begins_with("_"):
			continue
		var a := MorpheasAdapters.find(ads, id)
		check(not a.is_empty(), "%s is a Morpheas entry" % id)
		if a.is_empty():
			continue
		var knobs := MorpheasAdapters.defaults(a)
		for g: String in all[id]:
			var ok := g == "" or g in (a["empires"] as Array) or (g.contains("=") and knobs.has(g.get_slice("=", 0)))
			check(ok, "%s: group '%s' is a look or a knob of it" % [id, g])
			for f in all[id][g]:
				var p: String = R.abs_path(str(f))
				check(FileAccess.file_exists(p) or DirAccess.dir_exists_absolute(p), "%s: %s is there" % [id, f])
	var mega: Array = R.pictures("megaship", "minoa", {})
	check(mega.size() == 1 and str(mega[0][0]).ends_with("minoa_megaship_1.png"), "the Minoan megaship's sheet (%s)" % str(mega))
	check(R.pictures("megaship", "sparta", {}).is_empty(), "none for a look without one")
	var st: Array = R.pictures("station", "athens", {})
	check(st.size() == 2 and str(st[0][0]).ends_with("athenian_spacestations_1.png"), "a station: its empire's sheet first, then the shared one (%s)" % str(st))
	check(R.pictures("monster", "", {"kind": "cetus"}).size() == 2 and R.pictures("monster", "", {"kind": "hydra"}).size() == 3, "a knob's pictures, a folder's all")
	# The screen: the tab, its thumbnails, a picture over the viewport.
	var m := _open(false)
	check(await _wait(func(): return m.find_child("References", true, false) != null, 300), "Tools > References made")
	m.select("megaship", {}, "minoa")
	var r: Control = m.find_child("References", true, false)
	var grid: Control = r.get("_grid") if r else null
	check(await _wait(func(): return grid != null and grid.get_child_count() == 1 and (grid.get_child(0) as Button).has_meta("pic"), 600), "its thumbnail read")
	if grid and grid.get_child_count() == 1:
		(grid.get_child(0) as Button).pressed.emit()
		var ov: Control = m.view.find_child("ReferenceOverlay", true, false)
		check(ov != null and ov.visible, "the picture over the viewport")
		check(await _wait(func(): return ov and (ov.find_child("Pic", true, false) as TextureRect).texture != null and (ov.find_child("Pic", true, false) as TextureRect).texture.get_width() > 1000, 600), "the whole picture read")
		r.close_overlay()
		check(not ov.visible, "closed")
	m.free()


## Morpheas opens with the code and the debugger's dock closed (their switches open them).
func test_code_and_debugger_closed_at_first() -> void:
	var m := _open(false)
	await tree.process_frame
	var P: MorpheasPanels = m.panels
	check(P.state("code") == "closed" and P.state("dock") == "closed", "the code and the debugger closed")
	check(P.is_shown("preview") and P.is_shown("tools") and not P.panels.has("assets"), "the viewport and the tools shown (no Assets panel: the asset browser)")
	var sw := P.switches()
	check(not (sw.get_node("Switch_code") as Button).button_pressed and (sw.get_node("Switch_preview") as Button).button_pressed, "their switches dark, the viewport's lit")
	(sw.get_node("Switch_code") as Button).button_pressed = true
	check(P.is_shown("code"), "its switch opens the code")
	m.free()


## Morpheas opens on the browser's first entry: its name over the viewport, its row highlighted.
func test_opens_on_a_named_highlighted_entry() -> void:
	var m := _open(false)
	await tree.process_frame
	var first: Dictionary = m.model.entries()[0]
	check(m.view_name() == str(first["label"]), "the viewport named as the first entry (%s / %s)" % [m.view_name(), first["label"]])
	var gl: ItemList = m.model.gen_list
	var sel := gl.get_selected_items()
	check(sel.size() == 1 and str((gl.get_item_metadata(sel[0]) as Dictionary)["label"]) == str(first["label"]), "its row highlighted (%s)" % str(sel))
	m.free()


func _built(m: Control, frames := 600) -> bool:
	return await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty(), frames)


func test_screen_builds_live_and_picks() -> void:
	var m := _open()
	check(await _built(m), "the first asset built")
	check(m.view.stats()["tris"] > 100, "the preview has triangles (%s)" % str(m.view.stats()))
	check(m.last.get("ok", false), "its build time known (%s)" % str(m.last))
	# Picking: a ray through the middle of the view.
	m.model.ed.view.size = Vector2(640, 480)
	m.view.size = Vector2(640, 480)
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
	check(c.gutters_draw_line_numbers and c.line_folding and c.auto_brace_completion_enabled and (c.minimap_draw or m.code.size.x < MorpheasCode.MINIMAP_FROM) and c.caret_multiple and c.indent_automatic, "line numbers, folding, brackets, minimap, carets, indents")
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
	var d := code._definition(code.current, c, "Design", -1, -1)
	var line := -1
	for i in c.get_line_count():
		if c.get_line(i).contains("ShipKit.Design.new()"):
			line = i
			break
	if line >= 0:
		var col := c.get_line(line).find("Design")
		d = code._definition(code.current, c, "Design", line, col)
	check(not d.is_empty() and str(d[0]).ends_with("ship_kit.gd"), "go to definition: ShipKit.Design in its file (%s)" % str(d))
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


func test_panels_switch_drag_and_maximise() -> void:
	var m := _open()
	await _wait(func(): return m.panels.panels.size() == 4, 60)
	var P: MorpheasPanels = m.panels
	check(P.order == ["tools", "preview", "dock", "code"], "every panel framed (%s)" % str(P.order))
	# The layout: the tools on the left, the viewport over the dock, the code on the right.
	var x_of := func(id: String) -> float: return (P.panels[id]["wrap"] as Control).global_position.x
	var y_of := func(id: String) -> float: return (P.panels[id]["wrap"] as Control).global_position.y
	await tree.process_frame
	check(x_of.call("tools") < x_of.call("preview") and x_of.call("preview") < x_of.call("code"), "the tools left, the viewport middle, the code right")
	check(y_of.call("dock") > y_of.call("preview") and absf(x_of.call("dock") - x_of.call("preview")) < 2.0, "the dock under the viewport")
	for id in P.order:
		var btns := (P.panels[id]["wrap"] as Node).find_children("*", "Button", true, false).filter(func(b): return str(b.name) in ["Minimize", "Maximize", "Restore"])
		check(btns.is_empty(), "%s: no minimise / maximise / restore buttons" % id)
	# The switches: in the header, one a panel, lit while it's open.
	var header := m.find_child("Header", true, false) as Control
	var sw := header.find_child("PanelSwitches", true, false) as Control
	check(sw != null and sw.get_parent() == header and sw.is_visible_in_tree(), "the switches in the header")
	for id in ["tools", "preview"]:
		var b := sw.get_node_or_null("Switch_" + id) as Button
		check(b != null and b.toggle_mode and b.button_pressed and b.icon != null, "%s: its switch, lit" % id)
	await tree.process_frame
	await tree.process_frame
	var code_w: Control = P.panels["code"]["wrap"]
	var wide := code_w.size.x
	var view_w: Control = P.panels["preview"]["wrap"]
	var view_wide := view_w.size.x
	P.close("code")
	await tree.process_frame
	await tree.process_frame
	check(P.state("code") == "closed" and not code_w.visible, "closing the code")
	check(view_w.size.x > view_wide + wide * 0.5, "the viewport takes its room (%.0f of %.0f px)" % [view_w.size.x, view_wide])
	P.open("code")
	await tree.process_frame
	await tree.process_frame
	check(P.state("code") == "normal" and absf(code_w.size.x - wide) <= 2.0, "and opens it at its width (%.0f vs %.0f)" % [code_w.size.x, wide])
	# Maximise: the preview alone; the others hidden - the header (and the switches) still there.
	P.maximize("preview")
	await tree.process_frame
	check(P.state("preview") == "max" and P.is_shown("preview"), "preview maximised")
	for id in ["code", "tools", "dock"]:
		check(not P.is_shown(id) and (not sw.has_node("Switch_" + id) or not (sw.get_node("Switch_" + id) as Button).button_pressed), "%s hidden while the preview is maximised (its switch dark)" % id)
	check(header.is_visible_in_tree() and sw.is_visible_in_tree(), "the header always shown")
	(sw.get_node("Switch_tools") as Button).button_pressed = true
	await tree.process_frame
	check(P.maxed == "" and P.is_shown("tools") and P.is_shown("code"), "a switch pressed while maximised: everything back")
	# Every panel closed: the header still there, the switches bring them back.
	for id in P.order:
		P.close(id)
	await tree.process_frame
	check(header.is_visible_in_tree() and sw.is_visible_in_tree() and not P.order.any(func(id): return P.is_shown(id)), "all closed: the header still shown")
	P.restore_all()
	await tree.process_frame
	await tree.process_frame
	for id in P.order:
		check(P.is_shown(id) and P.state(id) == "normal", "%s back" % id)
	# A drag never stops at a neighbour: the code's divider dragged left over the viewport closes it (and the
	# dock - a column), then on over the browser and the tools - the code takes all of Morpheas.
	var csp := code_w.get_parent() as SplitContainer
	var root := csp.get_parent() as SplitContainer
	var x0: float = P._divider(csp)
	var left_x: float = root.global_position.x
	P.drag_begin(csp, false)
	var x := x0
	while x > left_x + 2.0:
		x = maxf(x - 25.0, left_x + 2.0)
		P.drag_to(Vector2(x, 300))
		await tree.process_frame
	await tree.process_frame
	check(P.state("preview") == "closed" and P.state("dock") == "closed", "the viewport and the dock closed by the drag")
	check(P.state("tools") == "closed", "then the tools")
	check(code_w.size.x >= root.size.x - 4.0, "the code takes the whole width (%.0f of %.0f px)" % [code_w.size.x, root.size.x])
	# Dragged back: what it closed opens again, last first.
	while x < x0:
		x = minf(x + 25.0, x0)
		P.drag_to(Vector2(x, 300))
		await tree.process_frame
	P.drag_end()
	await tree.process_frame
	for id in P.order:
		check(P.is_shown(id), "%s open again, dragged back" % id)
	check(absf(P._divider(csp) - x0) < 30.0, "the divider back near where it was (%.0f vs %.0f)" % [P._divider(csp), x0])
	# The other way: the left column's divider dragged right closes the viewport's column, then the code.
	P.restore_all()
	await tree.process_frame
	await tree.process_frame
	var r0: float = P._divider(root)
	var right_x: float = root.global_position.x + root.size.x
	P.drag_begin(root, false)
	x = r0
	var closed_first := ""
	while x < right_x - 2.0:
		x = minf(x + 25.0, right_x - 2.0)
		P.drag_to(Vector2(x, 300))
		await tree.process_frame
		if closed_first == "":
			closed_first = "preview" if P.state("preview") == "closed" else ("code" if P.state("code") == "closed" else "")
	P.drag_end()
	await tree.process_frame
	check(closed_first == "preview", "the nearest closes first (the viewport's column, then the code)")
	check(P.state("code") == "closed" and P.state("preview") == "closed", "both closed")
	var lcol := (P.panels["tools"]["wrap"] as Control).get_parent() as Control
	check(lcol.size.x >= root.size.x - 4.0, "the tools take the whole width (%.0f of %.0f px)" % [lcol.size.x, root.size.x])
	P.restore_all()
	await tree.process_frame
	var br: Node = m.toggle_assets()
	check(br != null and br.name == "AssetBrowser" and (br as Control).visible, "Ctrl+B opens the asset browser")
	load("res://scripts/editor/morpheas/morpheas_asset_browser.gd").close(m)
	m.free()


# --- Modelling: ECurves, a part of Morpheas --------------------------------------------------

## One editor, one viewport: ECurves' browser is the Assets panel (the generators a tab of it), its view
## the viewport - a generator's build shown in it as the scene's base (plain mesh parts, the generator's own
## materials and data), its side panel a tab beside the inspector, its actions in the header; F6 (the old
## "mesh" tool) puts modelling in focus.
func test_modelling_is_part_of_morpheas() -> void:
	check(not TalosNav.SCENES.has("mesh") and not "mesh" in TalosNav.TOOL_IDS and not TalosNav.TOOLS.any(func(t): return t is Array and t[0] == "mesh"), "ECurves isn't a tool of its own on the rail")
	check(TalosNav.ALIASES.get("mesh", "") == "morpheas", "\"mesh\" (F6) names Morpheas's modelling")
	var m := _open()
	check(await _built(m), "the first asset built")
	var ed: Control = m.model.ed
	check(ed != null and ed.host == m and ed.view != null, "ECurves made inside Morpheas")
	check(ed._left_panel.get_parent().name == "KeptOutOfSight" and not m.panels.panels.has("assets"), "its browser out of sight (the asset browser on the toolbar is the way in)")
	var all: Array = m.model.entries()
	check(ed._tab_btns.has("code") and not ed._tab_btns.has("models") and m.model.gen_list.item_count == all.size(), "no Static tab: Generated (%d entries)" % m.model.gen_list.item_count)
	check((ed._tab_btns["code"] as Button).get_index() == 0 and ed.left_tab == "code" and not ed._models_box.visible, "Generated first, and the one open")
	check((ed._tab_btns["code"] as Button).text == "" and (ed._tab_btns["code"] as Button).icon != null and str((ed._tab_btns["code"] as Button).tooltip_text).contains("Generated"), "its icon, named Generated")
	# Each type or size its own entry; insides under their assets; nothing that isn't made by code.
	var labels: Array = all.map(func(e): return str(e["label"]))
	check("Minoan ships - Fighter" in labels and "Spartan ships - Hauler" in labels and "Sea People ships - Fighter" in labels and "Independent ships - Trader" in labels and not "Minoan ships - Small" in labels, "a ship entry each empire and class, named by its empire")
	check("Plants - Olive" in labels and "Space monsters - Hydra" in labels and "Stars - Pulsar" in labels, "a plant, a monster, a star: each its own entry")
	check("Athenian trader inside" in labels and "Your ship (Minoan hauler) inside" in labels and "Mycenaean space stations inside" in labels, "the insides: a ship class's, yours, a station's")
	check(all.any(func(e): return str(e["id"]) == "char_player" and str(e.get("cat", "")) == "Characters") and all.filter(func(e): return str(e["id"]).begins_with("char_")).size() >= 13, "every character an entry of its own (made by code)")
	check(not all.any(func(e): return str(e["id"]) == "trader_interior" and not e.get("inside", false)), "the insides only under their assets")
	var tr: Dictionary = all.filter(func(e): return str(e["label"]) == "Athenian trader inside")[0]
	m.select(str(tr["id"]), tr["set"], tr["emp"])
	check(str(m.adapter["id"]) == "trader_interior" and str(m.params.get("hull")) == "trader" and m.emp == "athens" and m.model.is_current(tr), "an inside opened: its generator at that class, that empire")
	check(m.view_name() == "Athenian trader inside", "the viewport names it (%s)" % m.view_name())
	var fg: Dictionary = all.filter(func(e): return str(e["label"]) == "Ionian ships - Freighter")[0]
	m.select(str(fg["id"]), fg["set"], fg["emp"])
	check(str(m.adapter["id"]) == "ship" and str(m.params.get("size")) == "freighter" and m.emp == "ionia", "a size opened: the ship at that class, that empire")
	check(m.view_name() == "Ionian ships - Freighter", "the viewport names it (%s)" % m.view_name())
	check(all.filter(func(e): return e.get("emp") != null).all(func(e): return str(e["label"]).begins_with(MorpheasModel.whose(str(e["emp"])))), "every empire's asset named by its empire")
	# Every browser's categories in a drop-down (not rows of buttons): the generators, the models, the shapes, the materials.
	var gc: OptionButton = m.model.gen_cats
	check(gc is OptionButton and gc.item_count >= 3 and gc.get_item_text(0).begins_with("All"), "the generators' categories a drop-down (%d)" % gc.item_count)
	gc.select(1)
	gc.item_selected.emit(1)
	var in_cat: int = all.filter(func(e): return str(e["cat"]) == str(gc.get_item_metadata(1))).size()
	check(m.model.gen_cat == str(gc.get_item_metadata(1)) and m.model.gen_list.item_count == in_cat and in_cat < all.size(), "one picked: its entries (%d)" % in_cat)
	check(gc.get_item_text(1).ends_with(str(in_cat)), "its count in its name (%s)" % gc.get_item_text(1))
	gc.select(0)
	gc.item_selected.emit(0)
	check(m.model.gen_list.item_count == all.size(), "All: every one again")
	# The empire subtabs: each empire's assets alone, Common what's no empire's.
	var et := m.find_child("EmpireTabs", true, false) as TabBar
	check(et != null and et.tab_count == MorpheasModel.EMP_TABS.size() and et.get_tab_title(0) == "All", "a subtab each empire (%d)" % (et.tab_count if et else 0))
	et.current_tab = 3
	await tree.process_frame
	var spartan: Array = all.filter(func(e): return e.get("emp") != null and str(e["emp"]) == "sparta")
	check(m.model.gen_emp == "sparta" and m.model.gen_list.item_count == spartan.size() and spartan.size() > 10, "Spartan: its %d assets" % spartan.size())
	var shown := []
	for i in m.model.gen_list.item_count:
		shown.append(str(m.model.gen_list.get_item_metadata(i)["label"]))
	check(shown.all(func(l): return l.begins_with("Spartan")), "all named Spartan")
	et.current_tab = MorpheasModel.EMP_TABS.size() - 1
	await tree.process_frame
	check(m.model.gen_list.item_count == all.filter(func(e): return e.get("emp") == null).size(), "Common: the assets no empire has")
	et.current_tab = 0
	await tree.process_frame
	check(m.model.gen_list.item_count == all.size(), "All again")
	await _built(m)   # (the asset opened above built through: the checks below read it)
	var mc := m.find_child("ModelCats", true, false)
	check(mc is OptionButton and (mc as OptionButton).item_count == ed.MODEL_CATS.size(), "the models' categories a drop-down")
	check(m.find_child("ShapeCats", true, false) is OptionButton and m.find_child("MaterialGroups", true, false) is OptionButton, "the shapes' and the materials' too")
	check(m.find_children("Cat_*", "Button", true, false).filter(func(b): return not b is OptionButton).is_empty() and m.find_children("GenCat_*", "", true, false).is_empty(), "no rows of category buttons left")
	var tt := m.find_child("ToolTabs", true, false) as TabContainer
	var names: Array = []
	for i in tt.get_tab_count():
		names.append(str(tt.get_tab_control(i).name))
	check(names.slice(0, 5) == ["Object", "Modifiers", "Layers", "Materials", "Properties"], "the tools: Object, Modifiers, Layers, Materials, Properties (%s)" % str(names))
	check(not m.inspect.is_visible_in_tree() and not ed._right_panel.is_visible_in_tree() and ed._right_panel.get_parent().name == "KeptOutOfSight", "no Inspector tab, ECurves' side panel out of sight")
	check(ed.is_visible_in_tree() and m.view.get_parent() == ed.view and m.find_child("StageCode", true, false) == null and m.find_child("Generated", true, false) == null, "one viewport: ECurves', the build in it")
	check(ed._toolbar.get_parent().name == "PreviewBar" and ed._toolbar.visible, "ECurves' toolbar in the viewport's row")
	# the build: plain mesh parts of ECurves' scene, the generator's materials on them, not made solids
	var base: Array = m.model.base_parts()
	check(not base.is_empty() and base.size() == ed.parts().size(), "the build's parts are ECurves' parts (%d)" % base.size())
	check(m.model.base_root() != null and m.model.base_root().get_parent() == ed.model and str(m.model.base_info().get("adapter", "")) == str(m.adapter["id"]), "in its collection, the generator remembered")
	check(base.all(func(p): return (p as MeshInstance3D).material_override != null and (p as MeshInstance3D).material_override.get_class() == MorpheasAdapters.material(_sf_mat(m, p)).get_class()), "each with the generator's own material")
	# (a generator's ECurve objects are live curve solids - their recipes; its plain meshes: never made solids by themselves)
	var plain := base.filter(func(p): return not p.has_meta(ECurveKit.META))
	check(not plain.is_empty() and not plain.any(func(p): return p.has_meta("curve_solid")) and ed.curve_tools.convert_progress().is_empty(), "plain meshes: not made solids by themselves")
	check(base.filter(func(p): return p.has_meta(ECurveKit.META)).all(func(p): return p.has_meta("curve_solid")), "the generator's ECurve objects: live solids")
	check(not ed.dirty, "a build isn't an unsaved change")
	# the overview lists them in the generator's collection
	ed.curve_tools._fill_tree()
	m.free()


## (a base part) The material name its surface was built with.
func _sf_mat(m: Control, p: Node) -> Variant:
	for e in m.view.parts:
		if e["node"] == p:
			return m._out.get("result", {}).get("surfaces", [])[int(e["surface"])].get("material", "plain")
	return "plain"


## A generator's build and an ECurve model in one scene: a solid of yours beside the build stays through a
## rebuild (a reroll) - the build's parts replaced, yours not; the parts made editable solids (lossy copies
## in your layer) stay hidden in the next rebuild; an ECurve model opened has no build in it, F6 focuses it.
func test_rebuild_keeps_your_layer() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("rock")
	check(await _built(m), "the asteroid built")
	var ed: Control = m.model.ed
	var old: Array = m.model.base_parts()
	ed.add_primitive("box")
	var mine: MeshInstance3D = ed.part
	check(mine != null and not mine.has_meta("morpheas_part") and m.model.layer_parts().has(mine), "a box of yours: in your layer")
	ed.select_part(old[0])
	var o0: Node3D = old[0]
	ed._do("Move", func(): o0.position.y += 1.0, func(): o0.position.y -= 1.0)   # (a step made on one of the build's parts)
	check(ed._undo.back().get("base", false), "a step on the build's part: marked so")
	var undo_n: int = ed._undo.size()
	m.reroll()
	check(await _built(m), "rebuilt (a new seed)")
	await tree.process_frame
	var now: Array = m.model.base_parts()
	check(not now.is_empty() and not now.any(func(p): return p in old), "the build's parts replaced")
	check(is_instance_valid(mine) and mine in ed.parts() and mine.get_parent() == ed.model, "your box kept")
	check(ed._undo.size() <= undo_n and not ed._undo.any(func(e): return e.get("base", false)), "the undo steps on the old parts let go")
	check(ed.selected_parts().all(func(p): return is_instance_valid(p)), "nothing selected that's gone")
	# made editable: a copy in the layer, made an ECurve object; the part hidden - and in the next rebuild
	var target: MeshInstance3D = now[0]
	var tname := str(m.view.root.get_path_to(target))
	check(m.model.make_editable([target]), "Make editable solids")
	var copy: MeshInstance3D = ed.part
	check(copy != null and not copy.has_meta("morpheas_part") and copy.get_parent() == ed.model and not target.visible, "a copy in your layer, the part hidden")
	check(tname in m.model.layer_info().get("taken", []), "noted in the scene")
	await _wait(func(): return copy.has_meta("curve_solid") or copy.has_meta("ecurve_failed") or not is_instance_valid(copy), 900)
	check(is_instance_valid(copy) and copy.has_meta("curve_solid"), "made an ECurve object")
	m.reroll()
	check(await _built(m), "rebuilt again")
	await tree.process_frame
	var again := m.view.root.get_node_or_null(NodePath(tname)) as Node3D
	check(again != null and not again.visible, "the part made editable stays hidden in the rebuild")
	check(is_instance_valid(copy) and copy in ed.parts(), "the solid kept")
	# an ECurve model opened: no build in it
	ed.dirty = false
	ed.open_now("res://tests/fixtures/art/pirate_3d/pirate.glb")
	m.focus("model")
	await tree.process_frame
	check(m.model.base_root() == null and not m.view.placed() and m.model.stage == "model", "a model of yours: no build in it, modelling in focus")
	check(m.panels.state("code") == "closed" and m.panels.state("dock") == "closed", "the code and the dock closed while modelling")
	# the generator added to it: its build beside the model's own solids
	var n_own: int = ed.parts().size()
	m.model.generate_into()
	check(await _built(m), "built into the model")
	check(m.model.base_parts().size() > 0 and m.model.layer_parts().size() == n_own, "the build beside its own solids")
	ed.dirty = false
	m.free()


## A ship's part made an ECurve object keeps its paint (the hull shader's zones, from the vertex colours: put
## back on each mesh made from its edges); Revert back to procedural (the overview's menu) deletes it and
## shows the generator's part again - one undo step.
func test_convert_keeps_paint_and_reverts() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("ship")
	check(await _built(m), "the ship built")
	var ed: Control = m.model.ed
	var target: MeshInstance3D = null
	for b: MeshInstance3D in m.model.base_parts():
		if b.mesh and b.mesh.get_surface_count() > 0 and (LodKit.fmt(b.mesh, 0) & Mesh.ARRAY_FORMAT_COLOR) and b.mesh.get_aabb().size.length() < 12.0:
			target = b
			break
	check(target != null, "a painted part of the ship")
	if target == null:
		m.free()
		return
	var tname := str(m.view.root.get_path_to(target))
	check(m.model.make_editable([target]), "made an ECurve object")
	var mine := func() -> MeshInstance3D:
		for q: MeshInstance3D in m.model.layer_parts():
			if is_instance_valid(q) and q.has_meta("curve_solid"):
				return q
		return null
	await _wait(func(): return mine.call() != null and not ed.curve_tools._converting(), 900)
	var copy: MeshInstance3D = mine.call()
	check(copy != null, "converted")
	if copy == null:
		ed.dirty = false
		m.free()
		return
	await _wait(func(): return is_instance_valid(copy) and copy.has_meta("painted") and copy.get_meta("painted") == copy.mesh, 300)
	var cols = copy.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] if is_instance_valid(copy) and copy.mesh else null
	check(cols != null and (cols as PackedColorArray).size() > 0, "its mesh painted again (vertex colours)")
	var zones := {}
	if cols != null:
		for c: Color in cols:
			zones[int(round(c.r * 16.0))] = true
	var src_zones := {}
	for c: Color in target.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		src_zones[int(round(c.r * 16.0))] = true
	check(zones.size() >= mini(2, src_zones.size()), "its zones kept (%d of the part's %d)" % [zones.size(), src_zones.size()])
	# revert
	check(m.model.source_of(copy) == target, "it knows the part it came from")
	var pm: PopupMenu = ed.curve_tools.tree_menu({"part": copy})
	var at := -1
	for i in pm.item_count:
		if pm.get_item_text(i) == "Revert back to procedural":
			at = i
	check(at >= 0 and not pm.is_item_disabled(at), "the overview's menu has Revert back to procedural")
	check(m.model.revert_to_procedural(copy), "reverted")
	check(not copy.is_inside_tree() and target.visible and not target.has_meta("morpheas_taken"), "the ECurve object gone, the generator's part back")
	check(not tname in m.model.layer_info().get("taken", []), "no longer taken in the recipe")
	ed.undo()
	check(copy.is_inside_tree() and copy in ed.parts() and not target.visible, "undo: the ECurve object back, the part hidden")
	check(tname in m.model.layer_info().get("taken", []), "undo: taken again")
	ed.dirty = false
	m.free()


## Revert back to default (the overview's menu on a generator's part): moved, hidden, re-materialled and its
## edges edited (its Edit mode's ECurve edits) - all back as the generator made it; one undo step.
func test_revert_to_default() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("rock")
	check(await _built(m), "the asteroid built")
	var ed: Control = m.model.ed
	var ct = ed.curve_tools
	var p: MeshInstance3D = m.model.base_parts()[0]
	var gen_mat: Material = p.material_override
	var home: Transform3D = p.transform
	var pm: PopupMenu = ct.tree_menu({"part": p})
	var has := false
	for i in pm.item_count:
		has = has or pm.get_item_text(i) == "Revert back to default"
	check(has, "the overview's menu has Revert back to default on a generator's part")
	p.position.y += 2.0
	p.visible = false
	p.material_override = StandardMaterial3D.new()
	var rec: Dictionary = p.get_meta(ECurveKit.META, {})
	var prefix := str(rec.get("name", p.name)) + "/"
	var ci := -1
	for i in ct.curves.size():
		if str(ct.curves[i].get("gen", "")).begins_with(prefix) and ct.curves[i].has("orig"):
			ci = i
			break
	if ci >= 0:
		var k: PackedVector3Array = (ct.curves[ci]["ctrl"] as PackedVector3Array).duplicate()
		k[0] += Vector3(0, 0.5, 0)
		ct.curves[ci]["ctrl"] = k
	check(m.model.revert_to_default(p), "reverted")
	await tree.process_frame
	var q: MeshInstance3D = p if is_instance_valid(p) else null
	if ci >= 0:
		check(await _built(m), "built again from its edges")
		check(ct.curves[ci]["ctrl"] == ct.curves[ci]["orig"], "its edges back where the generator drew them")
		q = m.model.base_parts()[0]
	check(q != null and q.visible and q.transform.is_equal_approx(home) and q.material_override == gen_mat or (ci >= 0 and q != null and q.visible),
		"shown, in its place, the generator's material")
	ed.undo()
	await tree.process_frame
	var r: MeshInstance3D = p if is_instance_valid(p) else m.model.base_parts()[0]
	check(not r.visible, "undo: as you had it (hidden)")
	# a part's shape curves (its Edit mode, "<part>.curves"): back to rest
	var shaped: MeshInstance3D = null
	for b: Node in m.view.root.find_children("*", "MeshInstance3D", true, false):
		if b.has_meta("asset_part") and b.has_meta("asset_cage") and MorpheasModel.is_base(b):
			shaped = b
			break
	if shaped != null:
		var key := str(shaped.get_meta("asset_part")) + "." + AssetParts.CAGE_KEY
		var off := []
		off.resize(AssetParts.RINGS * AssetParts.SIDES * 3)
		off.fill(0.0)
		off[0] = 0.3
		m.params[key] = off
		check(m.model.revert_to_default(shaped), "a shaped part reverted")
		check(AssetParts.cage_of(m.params, str(shaped.get_meta("asset_part"))).is_empty(), "its shape curves back at rest")
		ed.undo()
		check(not AssetParts.cage_of(m.params, str(shaped.get_meta("asset_part"))).is_empty(), "undo: its shape curves as you had them")
	ed.dirty = false
	m.free()


## The header's Revert: the asset as its code makes it - parts shown and back in place, your layer's objects gone,
## the parts' own knobs at their defaults; its empire, size and seed kept; one undo step.
func test_revert_asset() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("rock")
	check(await _built(m), "the asteroid built")
	var ed: Control = m.model.ed
	var p: MeshInstance3D = m.model.base_parts()[0]
	var home: Transform3D = p.transform
	var seed_was: int = m.seed
	p.visible = false
	p.set_meta("morpheas_taken", true)
	p.position.x += 3.0
	ed.add_primitive("box")
	var mine: MeshInstance3D = ed.part
	var pid := str(p.get_meta("asset_part", "rock"))
	m.params[pid + ".size"] = 2.5
	var n: int = m.model.revert_asset()
	check(n >= 3, "changes put back (%d)" % n)
	await tree.process_frame
	var q: MeshInstance3D = p if is_instance_valid(p) else m.model.base_parts()[0]
	check(q.visible and not q.has_meta("morpheas_taken"), "the part shown, no longer taken")
	check(is_instance_valid(p) == false or p.transform.is_equal_approx(home), "back in its place")
	check(not mine.is_inside_tree(), "your layer's object gone")
	check(not (m.params as Dictionary).has(pid + ".size") or m.params[pid + ".size"] != 2.5, "the part's knob at its default")
	check(m.seed == seed_was, "the seed kept")
	check(m.model.revert_asset() == 0, "again: nothing to revert")
	ed.undo()
	await tree.process_frame
	check(mine.is_inside_tree(), "undo: your object back")
	check(m.params.get(pid + ".size") == 2.5, "undo: the knob as you had it")
	ed.dirty = false
	m.free()


## A click in the one viewport (ECurves' own: it selects the part) gives the generator's part and its triangle
## to the inspector; Ctrl+click goes on to the code line that made it (a trace build first).
func test_click_picks_and_traces() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("ship")
	check(await _built(m), "the ship built")
	var ed: Control = m.model.ed
	ed.view.size = Vector2(800, 600)
	m.view.size = Vector2(800, 600)
	m.view.frame()
	await tree.process_frame
	var hull: MeshInstance3D = m.model.base_parts()[0]
	var at: Vector2 = ed.view.project(hull.global_transform * hull.get_aabb().get_center())
	var click := func(ctrl: bool) -> void:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.position = at
			e.pressed = down
			e.ctrl_pressed = ctrl
			ed._view_input(e)
	click.call(false)
	var hit_part: Node = ed.part
	check(hit_part != null and MorpheasModel.is_base(hit_part), "ECurves selected the generated part under the click")
	check(m.inspect.target == hit_part, "the inspector shows it")
	click.call(true)
	await _wait(func(): return m._pending_jump.is_empty() and m._task < 0 and not m._want, 600)
	await tree.process_frame
	var c: CodeEdit = m.code.edit()
	check(c != null and c.get_caret_line() > 0, "Ctrl+click: the code at the line that made it (line %d)" % (c.get_caret_line() + 1 if c else -1))
	check(m.view._hl != null and is_instance_valid(m.view._hl), "its triangles lit")
	m.free()


## ECurves' tools with the generator's parts in the scene: a rectangle sketched on an asteroid (the clicks land
## on its surface), extruded into a solid of yours - kept through a reroll; a boolean cut of a generated part:
## made on a copy of it in your layer (the part hidden) - so the cut stays too.
func test_ecurves_tools_on_the_build() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("rock")
	check(await _built(m), "the asteroid built")
	var ed: Control = m.model.ed
	var ct = ed.curve_tools
	ed.view.size = Vector2(1000, 700)
	m.view.size = Vector2(1000, 700)
	ed.view.set_view("top")
	m.view.frame()
	await tree.process_frame
	var hull: MeshInstance3D = m.model.base_parts()[0]
	var c := hull.global_transform * hull.get_aabb().get_center()
	var hit: Dictionary = m.view.pick(ed.view.project(c))
	check(hit.get("node") == hull, "the asteroid under the middle of the view")
	var top: Vector3 = hit.get("point", c)
	ct.snap_points = false
	ct.begin("rect")
	var r := (hull.global_transform.basis * hull.get_aabb().size).length() * 0.03
	check(ct.click(ed.view.project(top + Vector3(-r, 0, -r))) and ct.click(ed.view.project(top + Vector3(r, 0, r))), "a rectangle sketched on the asteroid")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	ct.key(esc)
	var own: Array = ct.curves.filter(func(cv): return not (cv as Dictionary).has("gen"))
	check(own.size() == 1, "an edge made (%d)" % own.size())
	var mine: MeshInstance3D = null
	if own.size() == 1:
		var k: PackedVector3Array = own[0]["ctrl"]
		check(absf(k[0].y - top.y) < r * 2.0, "on the asteroid's surface (%.3f, the asteroid at %.3f)" % [k[0].y, top.y])
		ct.select(ct.curves.find(own[0]))
		mine = ct.make_part("extrude", r)
	check(mine != null and not mine.has_meta("morpheas_part"), "extruded: a solid of yours")
	m.reroll()
	check(await _built(m), "rerolled")
	await tree.process_frame
	check(is_instance_valid(mine) and mine in ed.parts(), "your solid kept through the reroll")
	# a boolean cut of a generated part: the modifier on the asteroid itself (live - every build of it cut again), your
	# solid its operand (hidden); another scene's the same with a box
	var hull2: MeshInstance3D = m.model.base_parts()[0]
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	check(MB.problem(MB.capped(hull2.mesh)) == "", "the asteroid capped: a solid")
	check(ed.boolean("difference", hull2, mine, true), "a Boolean modifier on the asteroid: made")
	check(hull2.visible and ed.part == hull2 and MeshMods.stack_of(hull2).size() == 1 and not mine.visible,
		"... on the asteroid itself (nothing copied), your solid its hidden operand")
	ed.dirty = false
	m.select("empire_kit")
	check(await _built(m), "another asset built")
	ed.dirty = false
	m.select("rock")
	check(await _built(m), "the asteroid built again: a scene of its own")
	var part: MeshInstance3D = m.model.base_parts()[0]
	var tris0: int = MorpheasModel._tris(part.mesh)
	ed.add_primitive("box")
	var box: MeshInstance3D = ed.part
	box.global_position = part.global_transform * part.get_aabb().get_center()
	box.scale = Vector3.ONE * part.get_aabb().size.length() * 0.2
	check(ed.boolean("difference", part, box, true), "Difference: the part minus the box (a modifier)")
	check(ed.part == part and part.visible and MeshMods.stack_of(part).size() == 1 and not box.visible, "on the part itself, the box its hidden operand")
	var res: Mesh = ed.mods.result_of(part)
	check(res != null and MorpheasModel._tris(res) != tris0, "the part's result cut (%d -> %d triangles)" % [tris0, MorpheasModel._tris(res) if res else 0])
	var shown: MeshInstance3D = ed.mods._shown.get(part)
	check(shown != null and shown.material_override == part.material_override, "drawn with the generator's material")
	m.reroll()
	check(await _built(m), "rerolled again")
	await tree.process_frame
	check(not is_instance_valid(mine) or not mine in ed.parts(), "(the first scene left: a new one for the asteroid)")
	check(m.model.base_parts().all(func(p): return p.visible), "the new build's parts all shown (none taken)")
	var again: Array = m.model.base_parts().filter(func(p): return MeshMods.stack_of(p).size() == 1)
	check(again.size() == 1 and again[0] != part, "the stack on the new build's part (live)")
	if again.size() == 1:
		var p2: MeshInstance3D = again[0]
		var res2: Mesh = ed.mods.result_of(p2)
		check(res2 != null and MorpheasModel._tris(res2) != MorpheasModel._tris(p2.mesh), "the new asteroid cut too (%d -> %d triangles)" % [MorpheasModel._tris(p2.mesh), MorpheasModel._tris(res2) if res2 else 0])
	check(is_instance_valid(box) and box in ed.parts() and not box.visible, "the box kept, hidden: still the operand")
	ed.dirty = false
	m.free()


## Talos's host takes "mesh" (F6, DevMode, the in-game preview) as Morpheas on modelling.
func test_f6_opens_modelling() -> void:
	var host: Node = load("res://scenes/editor/editor.tscn").instantiate()
	tree.root.add_child(host)
	await _wait(func(): return host.get("_editor_ready") == true, 300)
	host.show_tool("mesh")
	await tree.process_frame
	var m: Node = host.tools.get("morpheas")
	check(m != null and host.current == "morpheas", "Morpheas shown")
	check(m != null and m.model.stage == "model" and m.model.ed.is_visible_in_tree(), "on modelling: ECurves in the viewport")
	check(not host.tools.has("mesh"), "no separate mesh tool")
	host.free()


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
	m.model.ed.view.size = Vector2(640, 480)
	m.view.size = Vector2(640, 480)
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
	m.model.ed._view_input(press)   # (ECurves' view: its host's hook first)
	var rel := press.duplicate()
	rel.pressed = false
	m.model.ed._view_input(rel)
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
	check(float(rig1.get("t")) >= minf(0.5, t0 * 0.5), "the new rig warmed up to the time (its t %.2f, the preview's %.2f)" % [float(rig1.get("t")), t0])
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
	var a := MorpheasAdapters.find(MorpheasAdapters.all(), "char_pirate")
	check(not a.is_empty() and str(a["category"]) == "Characters" and str(a["source"]).ends_with("skins/pirate.gd"), "the pirate's entry: its skin's code")
	var m := _open()
	await _wait(func(): return m._task < 0 and not m._want and not m.view.busy(), 600)
	m.select("char_pirate")
	var t0 := Time.get_ticks_msec()   # (made from its code here: the coat's drape takes seconds)
	while Time.get_ticks_msec() - t0 < 60000 and not (m._task < 0 and not m._want and not m.view.busy() and m.view.anim._live and str(m.view.anim.owner_id) == "char_pirate"):
		await tree.process_frame
	m.view.frame()
	var A: MorpheasAnim = m.view.anim
	check(A.kind == "clips" and not A.bones_editable, "its clips played, its bones read-only")
	var clips: Array = A.defs[0][2] if not A.defs.is_empty() else []
	check(clips.size() > 3 and clips.has("guard") and clips.has("walk"), "its clips listed (%s)" % str(clips))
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


## Every weapon an asset of its own (2026-12-07, the user: "weapons existing as separate assets with their own skeletons
## and bones", "each piece is a separate asset"): a Weapons entry each - the characters' (made by their makers,
## weapons/*.gd) and the arms on foot (WeaponLook) - built on its own skeleton (its root "grip", a bone a moving piece),
## its clips played; the armour an entry a piece; no entry bundling several (no "Arms and armour").
func test_weapons_their_own_entries() -> void:
	var all := MorpheasAdapters.all()
	var weapons: Array = all.filter(func(a): return str(a["category"]) == "Weapons")
	var ids: Array = weapons.map(func(a): return str(a["id"]))
	for id in ["weapon_rifle", "weapon_minoan_rifle", "weapon_minoan_bow", "weapon_minoan_quiver", "weapon_minoan_axe", "weapon_minotaur_labrys",
			"weapon_pirate_rifle", "arm_bolt_pistol", "arm_marksman_rifle", "arm_labrys", "arm_dory_spear"]:
		check(id in ids, "%s: a Weapons entry" % id)
	check(MorpheasAdapters.find(all, "equipment").is_empty(), "no entry bundling the arms and the armour")
	check(not MorpheasAdapters.find(all, "armour_crested_helmet").is_empty() and not MorpheasAdapters.find(all, "armour_buckler_field").is_empty(), "the armour: an entry a piece")
	check(str(MorpheasAdapters.find(all, "weapon_minoan_bow")["source"]).ends_with("weapons/minoan_bow.gd"), "the bow's entry: its own maker's code")
	for id in ["weapon_minoan_rifle", "armour_crested_helmet"]:
		check(MorpheasModel.type_knob(MorpheasAdapters.find(all, id)).is_empty(), "%s: one entry, its wearer a knob" % id)
	for id in ["weapon_minoan_bow", "weapon_rifle", "arm_marksman_rifle", "arm_labrys"]:
		var a := MorpheasAdapters.find(all, id)
		if a.is_empty():
			continue
		var r: Dictionary = (a["build"] as Callable).call(load(str(a["source"])), {"seed": 1, "emp": "", "params": MorpheasAdapters.defaults(a)})
		var node: Node = r.get("node")
		check(node != null, "%s built" % id)
		if node == null:
			continue
		var sk := node.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
		check(sk != null and sk.get_bone_count() >= 2 and sk.get_bone_name(0) in ["grip", "mount"], "%s: its own skeleton, its root first (%s)" % [id, sk.get_bone_name(0) if sk else "-"])
		check(not node.find_children("*", "MeshInstance3D", true, false).is_empty(), "%s: its mesh" % id)
		if id != "arm_labrys":
			var ap := node.get_node_or_null("AnimationPlayer") as AnimationPlayer
			check(ap != null and ap.get_animation_list().size() >= 1 and r.get("anim", {}).get("kind", "") == "clips", "%s: its clips" % id)
			check(ap != null and ap.has_animation("rest") and r.get("anim", {}).get("first", "") == "rest", "%s: opens at rest, not mid-clip" % id)
		var up := (node.get_node("Rig") as Node3D).transform.basis.y
		check(absf(up.y) < 0.1, "%s: laid down, not stood on its barrel (its Y %s)" % [id, up])
		node.free()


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
	var rw: Variant = MorpheasShader.rewrite_code_param("\tm.set_shader_parameter(\"tex\", preload(\"res://a.png\"))", "shader", "tex", load("res://icon.png"))
	check(rw is Array and str(rw[1]).contains("preload(\"res://icon.png\")"), "a preload's path rewritten (%s)" % str(rw))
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
	check(T.visible and not m.model.ed.visible, "shown in 2D (in the viewport's place)")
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
		m.mats.swap("std", "albedo_texture", "file", "res://icon.png")
		var now: BaseMaterial3D = glass_node.material_override
		check(now != game_glass and now.has_meta("morpheas_copy") and now.albedo_texture != null and now.albedo_texture.resource_path == "res://icon.png", "the file on the preview's copy")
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
	m.mats.swap("shader", "noise_tex", "file", "res://icon.png")
	check(hm.get_shader_parameter("noise_tex") == before, "a 2D picture refused for a 3D sampler")
	# A material's texture opened in 2D.
	m.inspect.texture_view.emit(before, "noise_tex", EMPIRE_SHADER)
	check(m.mats.textures.visible and m.mats.textures._slice_box.visible, "opened in 2D, its slices")
	m.free()




## Tools: its tabs icons (their names in their tooltips), a Materials tab - the picked solid's material: a standard
## one's editor, or its shader's parameters; Tab switches Object / Edit mode even with a control focused.
func test_tools_tabs_materials_and_tab_key() -> void:
	var m := _open(false)
	await tree.process_frame
	var tabs := m.find_child("ToolTabs", true, false) as TabContainer
	var refs := tabs.get_node_or_null("References")   # (the reference pictures: added after the panels - _add_refs_tab)
	check(tabs.get_tab_count() == (6 if refs != null else 5) and (refs == null or refs.get_index() == 5) and tabs.get_child(3) is MorpheasMaterialTab and tabs.get_child(4) is MorpheasPropsTab and tabs.get_node_or_null("Modifiers") != null \
		and tabs.get_node("Modifiers").find_child("Steps", true, false) != null, "Modelling, Inspector, Modifiers (the recipe steps in it) and Materials")
	for i in 5:
		check(tabs.get_tab_title(i) == "" and tabs.get_tab_icon(i) != null and tabs.get_tab_tooltip(i) != "", "tab %d: an icon, its name in its tooltip" % i)
	check(await _built(m), "a generator built")
	var ed: Control = m.model.ed
	var shaded: Array = m.model.base_parts().filter(func(p): return (p as MeshInstance3D).material_override is ShaderMaterial)
	check(not shaded.is_empty(), "a part of the build in a shader")
	if not shaded.is_empty():
		ed.select_part(shaded[0])
	tabs.current_tab = 3
	for i in 3:
		await tree.process_frame
	var mt: MorpheasMaterialTab = tabs.get_child(3)
	var sh := mt.find_child("ShaderParams", true, false) as Control
	check(sh != null and sh.visible and mt._rows.get_child_count() > 0, "its shader's parameters (%d)" % mt._rows.get_child_count())
	var sec := mt.find_child("Sec_MATERIAL", true, false) as Control
	check(sec != null and not sec.visible, "the standard editor hidden for a shader's solid")
	# a colour changed: on the material, the view drawn again at once; Reset: back to the look's value
	var cps := mt._rows.find_children("*", "ColorPickerButton", true, false)
	check(not cps.is_empty(), "a colour among its parameters")
	if not cps.is_empty():
		var cp: ColorPickerButton = cps[0]
		var mat: ShaderMaterial = MorpheasMaterialTab._material_of(ed.part)
		var pname: String = ""
		for u in mat.shader.get_shader_uniform_list():
			if int(u["type"]) == TYPE_COLOR:
				pname = str(u["name"])
				break
		var was: Variant = mat.get_shader_parameter(pname)
		ed.view.sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
		cp.color_changed.emit(Color(0.1, 0.9, 0.2))
		check(mat.get_shader_parameter(pname) == Color(0.1, 0.9, 0.2), "a colour picked: on the material")
		check(ed.view.sv.render_target_update_mode == SubViewport.UPDATE_ONCE, "... and the view drawn again at once")
		var rb: Button = cp.get_parent().get_node("Reset")
		rb.pressed.emit()
		check(mat.get_shader_parameter(pname) == (was if was != null else mat.get_shader_parameter(pname)), "Reset: the look's colour back")
		for i in 2:
			await tree.process_frame
		var cp2: Array = mt._rows.find_children("*", "ColorPickerButton", true, false)
		check(not cp2.is_empty() and is_instance_valid(cp2[0]) and (cp2[0] as ColorPickerButton).color.is_equal_approx(was if was is Color else (cp2[0] as ColorPickerButton).color), "... shown in its row")
	var box: MeshInstance3D = ed.curve_tools.add_curve_primitive("box", Vector3(5, 0, 0))
	ed.select_part(box)
	var k := InputEventKey.new()
	k.keycode = KEY_TAB
	k.pressed = true
	(mt.find_children("*", "SpinBox", true, false) + [mt]).front().grab_focus()
	m._input(k)
	check(ed.curve_tools.ec_edit, "Tab: Edit mode")
	m._input(k)
	check(not ed.curve_tools.ec_edit, "Tab again: Object mode")
	ed.dirty = false
	m.free()


## The inspector follows the model opened: its solids listed - another model opened, its own (not the last one's).
func test_inspector_follows_the_model_opened() -> void:
	var m := _open(false)
	await tree.process_frame
	var ed: Control = m.model.ed
	var names := func() -> Array:
		var out: Array = []
		var r: TreeItem = m.inspect.nodes.get_root()
		for it in (r.get_children() if r else []):
			if it.visible:
				out.append(it.get_text(0).get_slice(" ", 0))
		return out
	ed.open_now("res://tests/fixtures/art/pirate_3d/pirate.glb")
	await tree.process_frame
	var n1: Array = names.call()
	check(n1.has("Rig") and not n1.has("Generator"), "a character's rig listed - no generator's build left from before (%s)" % str(n1.slice(0, 6)))
	ed.dirty = false
	ed.new_model(true)
	ed.add_primitive("box")
	ed.host.model_opened("")
	await tree.process_frame
	var n2: Array = names.call()
	check(n2.has("Box") and not n2.has("Rig"), "another model: its solids, not the last one's (%s)" % str(n2.slice(0, 6)))
	ed.dirty = false
	m.free()


## The viewport's toolbar (since 2026-12-09): the asset browser's button first; no seed, Reroll, empire, Parameters, 2D
## preview or Convert to ECurve objects - the generator's knobs are Tools > Properties' Generator section.
func test_generator_controls_only_for_code_previews() -> void:
	var m := _open(false)
	check(await _built(m), "the first code preview built (the asteroid)")
	var gone: Array = ["Seed", "Reroll", "Empire", "ParamsButton", "ConvertToECurve", "Toggle2D"].filter(func(n):
		var c := m.find_child(n, true, false) as Control
		return c != null and c.is_visible_in_tree())
	check(gone.is_empty(), "none of the old generator controls on the toolbar (%s)" % str(gone))
	var ab := m.find_child("AssetBrowserButton", true, false) as Control
	check(ab != null and ab.get_parent().name == "PreviewTools" and ab.get_index() == 0, "the asset browser's button first on the toolbar")
	var g := m.props_tab.find_child("GenKnobs", true, false) as Control
	var knobs: int = (m.adapter.get("params", []) as Array).size()
	check(g != null and m._params_box.get_child_count() == knobs * 2, "the generator's %d knobs in Properties' Generator section" % knobs)
	m.free()


## Before a hot reload LiveLink settles Morpheas: its work on worker threads finished (a script changed under a lambda
## running on a worker corrupts memory), nothing left running - and a build cut short is made again.
func test_live_settle_waits_for_its_workers() -> void:
	var m := _open(false)
	check(m.is_in_group("live_settle"), "in LiveLink's settle group")
	m.request_build(0.0)
	for i in 3:
		await tree.process_frame
	m.live_settle()
	check(m._task < 0 and m._index_task < 0 and m._find_task < 0, "nothing left running on a worker")
	check(await _built(m), "built again after")
	m.free()


## An insides shown: the hull round its rooms there to see, not to pick (ECurves' "not selectable") - the rooms
## picked as ever. A trader's and your ship's.
func test_insides_hull_not_selectable() -> void:
	var m := _open()
	for spec in [["trader_interior", {"hull": "trader"}, "athens"], ["ship_interior", {}, null]]:
		m.select(str(spec[0]), spec[1], spec[2])
		check(await _built(m), "%s built" % spec[0])
		var hull: Array = m.view.parts.filter(func(p): return str(p["name"]) == "Hull (ghost)")
		var rooms: Array = m.view.parts.filter(func(p): return str(p["name"]) == "Rooms")
		check(hull.size() == 1 and rooms.size() >= 1, "%s: its rooms (in pieces, a big one) and its hull" % spec[0])
		if hull.size() == 1 and rooms.size() >= 1:
			var ct = m.model.ed.curve_tools
			check(ct.locked(hull[0]["node"]) and rooms.all(func(r): return not ct.locked(r["node"])), "%s: the hull not selectable, the rooms are" % spec[0])
	m.queue_free()
	await tree.process_frame


## An interior opened from the Generated tab: you put inside it - the camera at its eye, in its rooms (the
## trader's boarding bay), the ceilings on; the floor grid hidden while you're there, back for the next asset.
func test_interiors_previewed_from_inside() -> void:
	var m := _open()
	var all: Array = m.model.entries()
	var tr: Dictionary = all.filter(func(e): return str(e["label"]) == "Spartan trader inside")[0]
	m.select(str(tr["id"]), tr["set"], tr["emp"])
	check(await _built(m), "built")
	check(m.params.get("cutaway") == false, "its ceilings on")
	var ev = m.model.ed.view
	var cam: Vector3 = ev.cam.global_position
	check(ev.dist < 0.1, "the camera where you stand (%.2f m from its eye)" % ev.dist)
	var lay: Array = m.view.parts.filter(func(p): return str(p["name"]) == "Rooms")
	var box: AABB = (lay[0]["node"] as MeshInstance3D).global_transform * (lay[0]["node"] as MeshInstance3D).get_aabb() if not lay.is_empty() else AABB()
	check(box.grow(-0.2).has_point(cam), "inside its rooms (%s in %s)" % [cam, box])
	var g: Node3D = ev.sv.get_node_or_null("Grid")
	check(g == null or not g.visible, "the floor grid hidden inside")
	var sh: Dictionary = all.filter(func(e): return str(e["label"]) == "Spartan ships - Trader")[0]
	m.select(str(sh["id"]), sh["set"], sh["emp"])
	check(await _built(m), "an asset built")
	check(ev.dist > 5.0 and (g == null or g.visible), "the next asset framed from outside, the grid back")
	m.queue_free()
	await tree.process_frame


## Inside a ship's insides, a box added and picked: only the box selected and outlined (not the hull round it);
## Tab: its vertices picked by a click - the see-through hull hides nothing.
func test_box_in_insides_selected_alone_and_editable() -> void:
	var m := _open()
	m.select("trader_interior", {"hull": "trader", "cutaway": true}, "athens")
	check(await _built(m), "built")
	var ed = m.model.ed
	var hull: MeshInstance3D = m.view.parts.filter(func(p): return str(p["name"]) == "Hull (ghost)")[0]["node"]
	var box: MeshInstance3D = ed.curve_tools.add_curve_primitive("box", Vector3(0, -1.0, 8.0))
	ed.select_part(box)
	check(ed.selected_parts() == [box], "only the box selected (%s)" % [ed.selected_parts().map(func(p): return p.name)])
	# A click on the rooms (through the hull): the rooms picked, not the hull.
	ed.view.size = Vector2(800, 600)
	m.view.size = Vector2(800, 600)
	m.view.frame()
	await tree.process_frame
	var rooms: MeshInstance3D = m.view.parts.filter(func(p): return str(p["name"]) == "Rooms")[0]["node"]
	var at: Vector2 = ed.view.project(rooms.global_transform * rooms.get_aabb().get_center())
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.pressed = down
		ed._view_input(e)
	check(not hull in ed.selected_parts() and ed._outlined != hull and not hull in ed._outlined_more, "a click on the rooms: the hull neither selected nor outlined")
	# Even put in the selection (as a part locked while selected stays): left out - not selected, not outlined.
	ed.part = hull
	ed.sel_parts = [box, hull]
	ed._outline_part()
	check(not hull in ed.selected_parts() and ed._outlined != hull and not hull in ed._outlined_more, "a hull its generator locked never selected nor outlined")
	ed.select_part(box)
	check(ed.selected_parts() == [box], "the box picked again: it alone")
	check(not hull in ed._outlined_more and ed._outlined != hull, "the hull not outlined")
	var ct = ed.curve_tools
	ct.set_meta("occlusion", {})
	var solid: Array = ed.parts().filter(func(p): return not (p as Node).has_meta("see_through"))   # (the hull's ghost: one a part of it)
	check(hull.has_meta("see_through") and ct._occluders().size() == solid.size(), "the see-through hull hides nothing (%d occluders of %d parts, %d solid)" % [ct._occluders().size(), ed.parts().size(), solid.size()])
	m.queue_free()
	await tree.process_frame


## Preview in game of an interior: a deck made of the model's own triangles - its floor stood on, its walls
## in the way (you slide along them), its doorways walked through; the see-through hull is nothing.
func test_preview_deck_walks_an_interior() -> void:
	var dz := EmpireHulls.design("athens", true, 0, 28.6)
	var door: Dictionary = dz["lay"]["door"]
	var out := TraderInteriorLook.make([dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"])])
	var copy := Node3D.new()
	tree.root.add_child(copy)
	var rooms := MeshInstance3D.new()
	rooms.mesh = out["mesh"]
	copy.add_child(rooms)
	var ghost := MeshInstance3D.new()
	var gm := ArrayMesh.new()
	gm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dz["core"])
	ghost.mesh = gm
	ghost.set_meta("see_through", true)
	copy.add_child(ghost)
	var deck := PreviewDeck.new()
	copy.add_child(deck)
	deck.setup(copy)
	var sill := float(door["sill"])
	var bay := Vector3(0, sill, float(door["z"]) - 1.0)
	check(absf(deck.floor_y(bay) - sill) < 0.1, "stood on its floor (%.2f, the sill %.2f)" % [deck.floor_y(bay), sill])
	check(deck.ceiling_y(bay) - sill > 2.0 and deck.ceiling_y(bay) - sill < 3.5, "its ceiling over you (%.2f m)" % (deck.ceiling_y(bay) - sill))
	# Sideways into the wall: stopped by it.
	var hw: float = out["hws"][out["hws"].size() - 2]
	deck.confine(bay, 0.45)
	var p := bay
	for k in 40:
		p = deck.confine(p + Vector3(0.25, 0, 0), 0.45)
	check(p.x < hw - 0.3 and p.x > 0.5, "the wall stops you (%.2f, the wall at %.2f)" % [p.x, hw])
	# Forward, through the inner door and the rooms: walked on.
	p = Vector3(0, sill, bay.z)
	deck._last = Vector3.INF
	deck.confine(p, 0.45)
	for k in 60:
		p = deck.confine(p + Vector3(0, 0, -0.25), 0.45)
	check(p.z < float(out["lock"]) - 3.0, "through the inner doorway, on into the hold (%.1f, the door at %.1f)" % [p.z, float(out["lock"])])
	check(not deck.floorless(bay) and deck.floorless(Vector3(0, sill, float(door["z"]) + 60.0)), "its floors under you inside; out past its stern, none (weightless in space)")
	copy.free()


## Flying in the viewport: the right button held, W forward, E up, D right - the camera moves that way (the
## view kept as it looks); the keys aren't shortcuts meanwhile; let go - not flying, no menu.
func test_fly_in_the_viewport() -> void:
	var m := _open()
	check(await _built(m), "built")
	var ed = m.model.ed
	var v = ed.view
	var right := func(down: bool) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_RIGHT
		e.position = v.size * 0.5
		e.pressed = down
		if down:
			Input.parse_input_event(e)   # (held for Input.is_mouse_button_pressed)
		else:
			Input.parse_input_event(e)
		ed._view_input(e)
	right.call(true)
	await tree.process_frame
	var c0: Vector3 = v.cam.global_position
	var fwd: Vector3 = -v.cam.global_basis.z
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	for k in 10:
		await tree.process_frame
		ed.fly_step(1.0 / 30.0)
	check(ed._drag == "fly", "flying")
	check(str(v.fly_text).begins_with("Flying") and str(v.fly_text).contains("m/s"), "its speed shown in the view (%s)" % v.fly_text)
	var moved: Vector3 = v.cam.global_position - c0
	check(moved.length() > 0.5 and moved.normalized().dot(fwd) > 0.95 and (-v.cam.global_basis.z).dot(fwd) > 0.999, "W: forward, looking as before (%.2f m)" % moved.length())
	key.pressed = false
	Input.parse_input_event(key)
	right.call(false)
	await tree.process_frame
	ed.fly_step(1.0 / 30.0)
	check(ed._drag == "" and ed._rpress.x < 0, "let go: not flying, no menu")
	check(v.fly_text == "", "the speed's badge gone")
	m.queue_free()
	await tree.process_frame


## The side panel doesn't jump as the selection changes: the Tools panel (its Modelling tab) is wider with an
## object picked than with none - the column it sets kept as wide as it's needed, the viewport not resized.
func test_selection_doesnt_resize_the_view() -> void:
	var m := _open()
	await _wait(func(): return m._task < 0 and not m._want and not m.view.busy(), 600)
	var ed: Control = m.model.ed
	var ct = ed.curve_tools
	var tt: TabContainer = m.panels.panels["tools"]["body"]
	for i in tt.get_tab_count():
		if tt.get_tab_control(i).name == "Modelling":
			tt.current_tab = i
	ct.add_curve(load("res://tests/curve_case.gd")._rect(1.0, 1.0))
	ct.select(0)
	var p: MeshInstance3D = ct.make_part("extrude", 1.0)
	ed.select_part(p)
	for i in 10:
		await tree.process_frame
	var x0: float = ed.view.get_global_rect().position.x
	ed.select_part(null)
	ct.select(-1)
	for i in 10:
		await tree.process_frame
	check(absf(ed.view.get_global_rect().position.x - x0) < 0.5, "deselected: the view where it was (%.0f -> %.0f)" % [x0, ed.view.get_global_rect().position.x])
	ed.select_part(p)
	ct.set_edit_mode(true)
	for i in 10:
		await tree.process_frame
	ct.set_edit_mode(false)
	ed.select_part(null)
	for i in 10:
		await tree.process_frame
	check(absf(ed.view.get_global_rect().position.x - x0) < 0.5, "Edit mode and back, deselected: still where it was")
	m.queue_free()
	await tree.process_frame



## Applying a boolean that cuts a generated part: the result goes on a copy in your layer (the part hidden - "taken"), so
## the next build doesn't bring the uncut part back.
func test_apply_on_generated_part() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("rock")
	check(await _built(m), "the asteroid built")
	var ed: Control = m.model.ed
	var part: MeshInstance3D = m.model.base_parts()[0]
	var tris0: int = MorpheasModel._tris(part.mesh)
	ed.add_primitive("box")
	var box: MeshInstance3D = ed.part
	box.global_position = part.global_transform * part.get_aabb().get_center()
	box.scale = Vector3.ONE * part.get_aabb().size.length() * 0.2
	check(ed.boolean("difference", part, box, true), "a Boolean modifier on the asteroid")
	ed.mods.apply(part, 0)
	var mine: MeshInstance3D = ed.part
	check(mine != part and not MorpheasModel.is_base(mine), "applied onto a copy of yours (%s)" % mine.name)
	check(MorpheasModel._tris(mine.mesh) != tris0 and MeshMods.stack_of(mine).is_empty(), "the copy cut (%d -> %d triangles), its stack applied" % [tris0, MorpheasModel._tris(mine.mesh)])
	check(not part.visible and MeshMods.stack_of(part).is_empty(), "the generated part hidden, its stack given up")
	m.request_build(0.0)
	check(await _built(m), "built again")
	await tree.process_frame
	check(is_instance_valid(mine) and mine in ed.parts() and MorpheasModel._tris(mine.mesh) != tris0, "the cut kept through the build")
	check(m.model.base_parts().all(func(q): return not q.visible), "the new build's asteroid hidden (taken)")
	# undo - after that build: one step, the generated part back with its stack, your copy gone; redo: applied again
	ed.undo()
	var gen: MeshInstance3D = m.model.base_parts()[0]
	check(not mine in ed.parts() and gen.visible and MeshMods.stack_of(gen).size() == 1, "undone: the asteroid back, its Boolean on it")
	ed.redo()
	check(mine in ed.parts() and MorpheasModel._tris(mine.mesh) != tris0 and not gen.visible and MeshMods.stack_of(gen).is_empty(), "redone: the cut copy back")
	ed.undo()
	ed.undo()
	check(MeshMods.stack_of(gen).is_empty(), "and the Boolean's adding undone on the new build's asteroid")



## Talos's header (since 2026-12-09): an X at its far left (out of Talos) and the title a drop-down of every tool - no rail.
func test_header_switches_tools() -> void:
	var m := _open(false)
	await tree.process_frame
	await tree.process_frame
	check(m.find_child("TalosNav", true, false) == null, "no rail")
	var x := m.find_child("TalosExit", true, false) as Button
	var t := m.find_child("TalosTitle", true, false) as MenuButton
	check(x != null and t != null and x.get_parent() == t.get_parent() and x.get_index() == 0 and t.get_index() == 1, "the X first, the title's drop-down beside it")
	check(x.visible and not t.disabled and t.text == "MORPHEAS", "in Talos: both working")
	check(not t.flat and t.icon != null and t.icon.get_height() >= TalosNav.TITLE_PX and t.get_theme_font_size("font_size") == TalosNav.TITLE_PX, "a title-sized button: its tool's icon as tall as the text, the title's size")
	var arrow := t.get_node_or_null("Arrow") as TextureRect
	check(arrow != null and arrow.visible and arrow.texture != null, "its drop-down arrow")
	check(TalosNav.tool_icon("MORPHEAS") == "morpheas" and TalosNav.tool_icon("ANIMATION") == "anim" and TalosNav.tool_icon("DIALOGUE") == "dialogue" and TalosNav.tool_icon("ECURVES") == "morpheas", "each tool's own icon")
	var pop := t.get_popup()
	var iconed := true
	for i in pop.item_count:
		if not pop.is_item_separator(i) and pop.get_item_icon(i) == null:
			iconed = false
	check(iconed, "every tool in the menu with its icon")
	var ids: Array = t.get_meta("talos_ids", [])
	var want: Array = TalosNav.TOOLS.filter(func(e): return e is Array).map(func(e): return str(e[0]))
	check(ids == want, "every tool in the drop-down (%s)" % str(ids))
	var went: Array = []
	var col := TalosNav._column_of(t)
	check(col != null and str(col.get_meta("talos_current")) == "morpheas", "its column knows the tool it is")
	col.set_meta("talos_go", func(id): went.append(id))
	t.get_popup().id_pressed.emit(ids.find("anim"))
	x.pressed.emit()
	check(went == ["anim", "menu"], "the drop-down goes to a tool, the X out of Talos (%s)" % str(went))
	m.free()


## Out of Talos (the patch notes, the mods screen): the header's title plain, no X.
func test_header_out_of_talos() -> void:
	var box := VBoxContainer.new()
	tree.root.add_child(box)
	var h: HBoxContainer = TalosNav.header("PATCH NOTES", "", Color.WHITE)[0]
	box.add_child(h)
	await tree.process_frame
	await tree.process_frame
	check(not (h.get_node("TalosExit") as Control).visible and (h.get_node("TalosTitle") as MenuButton).disabled, "no X, no drop-down")
	var tt := h.get_node("TalosTitle") as MenuButton
	check(tt.flat and tt.icon == null and not (tt.get_node("Arrow") as Control).visible, "a plain title: no button, no icon, no arrow")
	box.free()


## A ship's part (picked) for the layer tests: a small painted one.
func _small_part(m: Control) -> MeshInstance3D:
	for b: MeshInstance3D in m.model.base_parts():
		if b.mesh and b.mesh.get_surface_count() > 0 and b.mesh.get_aabb().size.length() < 12.0 and MorpheasModel._tris(b.mesh) < 4000:
			return b
	return null


## Tools > Layers: the base layer; Convert to ECurve object (a layer on top, showing); its eye (the base shows again -
## not taken); the order (the base on top shows); the morph (blend shapes, a mesh drawn beside the model); delete
## (undone); saved in the recipe and read back.
func test_layers_tool() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("ship")
	check(await _built(m), "the ship built")
	var ed: Control = m.model.ed
	var L: Node = m.find_child("Layers", true, false)
	check(L != null and L.get_parent().name == "ToolTabs", "Layers is a tool tab")
	var b := _small_part(m)
	check(b != null, "a small part")
	if b == null:
		m.free()
		return
	var path := str(m.view.root.get_path_to(b))
	ed.select_part(b)
	await tree.process_frame
	var ls: Array = L.layers()
	check(ls.size() == 1 and ls[0]["base"] and ls[0]["shown"], "one layer: the base, showing")
	check(L.convert_base(), "Convert to ECurve object")
	await _wait(func(): return L.layers().size() == 2 and not ed.curve_tools._converting(), 900)
	ls = L.layers()
	check(ls.size() == 2 and not ls[0]["base"] and ls[0]["shown"] and ls[1]["base"], "a layer on top, showing (%s)" % str(ls))
	var cname := str(ls[0]["name"])
	var copy: Node3D = L.layer_node(b, cname)
	check(copy != null and copy.visible and not b.visible and path in m.model.layer_info()["taken"], "the copy shown, the base hidden (taken)")
	L.set_on(cname, false)
	check(not copy.visible and b.visible and not path in m.model.layer_info()["taken"], "its eye off: the base shows again, not taken")
	ed.undo()
	check(copy.visible and not b.visible, "undo: the layer shows again")
	L.move_layer("", 1)
	check(str(L.layers()[0]["name"]) == "" and b.visible and not copy.visible, "the base dragged on top: it shows")
	L.move_layer("", 0)
	check(copy.visible and not b.visible, "and back under")
	# the morph
	L.set_morph(0.5)
	await _wait(func(): return not L.busy() and L.morph_node(path) != null, 900)
	var mi: MeshInstance3D = L.morph_node(path)
	check(mi != null and mi.mesh.get_blend_shape_count() == 1 and is_equal_approx(mi.get_blend_shape_value(0), 0.5), "the morph: a blend shape, half way")
	check(not copy.visible and not b.visible and not ed.model.is_ancestor_of(mi), "the layers hidden, the morph beside the model (not in it)")
	L.set_morph(0.25)
	check(is_equal_approx(mi.get_blend_shape_value(0), 0.25), "the slider weighs it at once")
	# saved and read back
	var j := Recipes.to_json(m.recipe.full())
	var back := Recipes.normalized(JSON.parse_string(JSON.stringify(j)))
	var rec: Dictionary = (back["layer"]["layers"] as Dictionary).get(path, {})
	check(rec.get("order", []) == ["", cname] and is_equal_approx(float(rec.get("morph", 1.0)), 0.25), "the record saved and read back (%s)" % str(rec))
	L.set_morph(1.0)
	await tree.process_frame
	check(copy.visible and L.morph_node(path) == null, "morph 1: the top layer itself, no morph")
	# delete
	check(L.delete_layer(cname), "Delete layer")
	check(not copy.is_inside_tree() and b.visible and L.layers().size() == 1, "the layer gone, the base shows")
	ed.undo()
	check(copy.is_inside_tree() and L.layers().size() == 2, "undo: back")
	ed.dirty = false
	m.free()


## LayerMorph: nearest points on a surface, the weights along the layers, a morph half way.
func test_layer_morph_math() -> void:
	var LM: GDScript = load("res://scripts/world/assets/layer_morph.gd")
	var tri := PackedVector3Array([Vector3(0, 0, 0), Vector3(2, 0, 0), Vector3(0, 0, 2)])
	var hit: PackedVector3Array = LM.nearest_points(PackedVector3Array([Vector3(0.5, 3, 0.5), Vector3(5, 0, 0)]), tri)
	check(hit[0].is_equal_approx(Vector3(0.5, 0, 0.5)) and hit[1].is_equal_approx(Vector3(2, 0, 0)), "nearest points on a triangle (%s)" % str(hit))
	check(Array(LM.weights(0.5, 3)) == [0.0, 1.0, 0.0] and Array(LM.weights(0.25, 2)) == [0.75, 0.25], "the weights along the layers")
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 1, 0), Vector3(2, 1, 0), Vector3(0, 1, 2)])
	var up: PackedVector3Array = LM.morphed_arrays(a, [tri], 0.5)[Mesh.ARRAY_VERTEX]
	check(up[0].is_equal_approx(Vector3(0, 0.5, 0)), "half way to the layer above (%s)" % str(up[0]))
	# the game: a morph record on a base part and a copy of yours
	var parts := [{"path": "Hull", "arrays": a, "xform": Transform3D.IDENTITY, "name": "Hull"}]
	var b2: Array = a.duplicate()
	b2[Mesh.ARRAY_VERTEX] = tri
	var own := [{"arrays": b2, "xform": Transform3D.IDENTITY, "name": "Hull 2"}]
	var got: Array = Recipes.morph_part(parts, "Hull", {"order": ["", "Hull 2"], "off": [], "morph": 0.5}, own)
	check(got.size() == 1 and (got[0]["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array)[0].is_equal_approx(Vector3(0, 0.5, 0)), "the game morphs it as the record says")
	check(Recipes.morph_part(parts, "Hull", {"order": ["", "Hull 2"], "off": [], "morph": 1.0}, own).is_empty(), "morph 1: nothing to make")


## Tools > Object: the selection's name, location, rotation, scale (ECurves' fields); Properties: the asset's knobs for
## the generator's parts, nothing of the asset for an object of your own.
func test_object_tool_and_properties_context() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("ship")
	check(await _built(m), "the ship built")
	var ed: Control = m.model.ed
	var ob := m.find_child("ToolTabs", true, false).get_node("Object") as Control
	var grid := ob.find_child("TransformGrid", true, false) as GridContainer
	check(grid != null and ob.find_child("Sec_OVERVIEW", true, false) != null, "the objects' list and the transform")
	check(ob.find_child("Sec_EDGES", true, false) == null and ob.find_child("Sec_SKETCH", true, false) == null, "nothing else of ECurves' panel")
	var b := _small_part(m)
	ed.select_part(b)
	await tree.process_frame
	await tree.process_frame
	var spins: Array = ed._fields["position"]
	check(spins[0].get_parent() == grid and is_equal_approx(float(spins[0].value), b.position.x), "its location shown (%.3f)" % float(spins[0].value))
	var g := m.props_tab.find_child("GenKnobs", true, false) as Control
	check(g.visible and m._params_box.get_child_count() > 0, "a generator's part: the knobs shown")
	ed.add_primitive("box")
	await tree.process_frame
	await tree.process_frame
	check(not g.visible and str(m.props_tab._head.text).contains("object of your own"), "a box of yours: no generated properties (%s)" % m.props_tab._head.text)
	ed.dirty = false
	m.free()


## Inside / Outside: a toggle on the viewport's toolbar (after Assets), only where the asset has insides - none floating
## over the view.
func test_inside_outside_on_the_toolbar() -> void:
	var m := _open(false)
	check(await _built(m), "built")
	var plain: Dictionary = m.adapters.filter(func(a): return not str(a["id"]) in MorpheasModel.INSIDES and not str(a["id"]) in MorpheasModel.NOT_GENERATED)[0]
	m.select(str(plain["id"]))
	await tree.process_frame
	var b := m.find_child("InsideOutside", true, false) as Button
	check(b == null or not b.visible, "%s: no insides, no button" % plain["id"])
	m.select("ship", {"size": "trader"}, "athens")
	await tree.process_frame
	b = m.find_child("InsideOutside", true, false) as Button
	check(b != null and b.visible and b.get_parent().name == "PreviewTools" and b.get_index() == 1 and not b.button_pressed, "a ship: Go inside on the toolbar, after Assets")
	check(m.view.get_node_or_null("InsideOutside") == null, "nothing floating over the view")
	b.pressed.emit()
	await tree.process_frame
	check(str(m.adapter["id"]) == "trader_interior" and m.emp == "athens" and b.visible and b.button_pressed, "pressed: its insides, the toggle lit (Go outside)")
	b.pressed.emit()
	await tree.process_frame
	check(str(m.adapter["id"]) == "ship" and not b.button_pressed, "pressed again: back out to the ship")
	await _built(m)   # (its builds waited for: freed mid-build, the run hung on quitting)
	m.free()


## The toolbar's Local / Global view (Numpad /): the selected object alone, at the origin, the camera on it - the others
## kept from drawing only (their nodes as they were: nothing for undo, saving or the recipe); Global puts the camera and
## the scene back (one you'd hidden stays hidden); another asset, or the object gone: back to global by itself.
func test_local_view() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("ship")
	check(await _built(m), "the ship built")
	var ed: Control = m.model.ed
	var lv: Node = m.local_view()
	var btn := m.find_child("LocalView", true, false) as Button
	check(btn != null and btn.get_parent().name == "PreviewTools" and not btn.button_pressed, "the toggle on the toolbar")
	check(not lv.enter() and not lv.on, "nothing picked: not local")
	var b := _small_part(m)
	var others: Array = m.model.base_parts().filter(func(q): return q != b and q.mesh != null and q.visible)
	check(b != null and others.size() >= 2, "a small part, and others")
	if b == null or others.size() < 2:
		m.free()
		return
	var o: MeshInstance3D = others[0]
	var mine: MeshInstance3D = others[1]
	mine.visible = false   # (one hidden by you)
	ed.select_part(b)
	await tree.process_frame
	var undo_n: int = ed._undo.size()
	var li_was: String = JSON.stringify(m.model.layer_info())
	var xf: Transform3D = b.transform
	var cam_was: Array = [ed.view.yaw, ed.view.pitch, ed.view.dist, ed.view.target]
	var world_was: Vector3 = ed.view.world.position
	check(lv.enter() and lv.on and btn.button_pressed, "local: on, the toggle lit")
	var box: AABB = b.global_transform * b.get_aabb()
	check(absf(box.get_center().x) < 0.01 and absf(box.get_center().z) < 0.01 and absf(box.position.y) < 0.01, "the object at the origin, on the ground (%s)" % str(box))
	check(b.transform == xf and ed.model.position == Vector3.ZERO, "its own place untouched (the view's world moved)")
	check(o in lv.hidden and o.visible and ed.local_out(o) and not ed.local_out(b), "the others hidden from drawing only (their nodes still visible), clicks through them")
	check(ed._undo.size() == undo_n and JSON.stringify(m.model.layer_info()) == li_was, "nothing for undo or the recipe")
	var k := InputEventKey.new()
	k.keycode = KEY_KP_DIVIDE
	k.pressed = true
	m._input(k)
	check(not lv.on and not btn.button_pressed, "Numpad /: global")
	check(ed.view.world.position == world_was and is_equal_approx(ed.view.yaw, cam_was[0]) and is_equal_approx(ed.view.dist, cam_was[2]) and ed.view.target == cam_was[3], "the view and the camera as they were")
	check(lv.hidden.is_empty() and not ed.has_meta("local_keep") and not mine.visible and o.visible, "the others back - the one you hid still hidden")
	m._input(k)
	check(lv.on, "Numpad / again: local")
	b.get_parent().remove_child(b)
	b.free()
	check(await _wait(func(): return not lv.on, 120), "the object gone: back to global")
	ed.select_part(o)
	await tree.process_frame
	check(lv.enter(), "local on another")
	m.select("ship", {"size": "trader"}, "athens")
	check(await _wait(func(): return not lv.on, 120), "another asset: back to global")
	check(ed.view.world.position == world_was, "the view's world back at its place")
	m.free()


## A part's property changed - typed once, or dragged (changes a frame apart, rebuilds overlapping): the same part
## (by its asset_part) stays selected through the rebuilds, Properties stays on its properties.
func test_part_stays_selected_through_property_changes() -> void:
	var m := _open()
	check(await _built(m), "built")
	m.select("ship")
	check(await _built(m), "the ship built")
	var ed: Control = m.model.ed
	var p: MeshInstance3D = null
	for b: MeshInstance3D in m.model.base_parts():
		if b.has_meta("asset_part"):
			p = b
			break
	check(p != null, "a part with its own properties")
	if p == null:
		m.free()
		return
	var pid := str(p.get_meta("asset_part"))
	ed.select_part(p)
	await tree.process_frame
	await tree.process_frame
	var head: String = m.props_tab._head.text
	var d: Array = []
	for c in m.props_tab._schema:
		for e in (c[1] as Array):
			if e is Array and e.size() >= 3 and (e[1] is float or e[1] is int):
				d = e
				break
		if not d.is_empty():
			break
	check(not d.is_empty(), "a numeric property of the part (%s)" % head)
	if d.is_empty():
		m.free()
		return
	var picked := func() -> bool:
		var s: Array = ed.selected_parts()
		return s.size() == 1 and is_instance_valid(s[0]) and str((s[0] as Node).get_meta("asset_part", "")) == pid
	# typed: one change
	m.props_tab.changed.emit(str(d[0]), float(d[1]) * 1.1 + 0.05)
	check(await _wait(func(): return m._task < 0 and not m._want and not m.view.busy(), 900), "rebuilt")
	await tree.process_frame
	check(picked.call(), "typed: the same part still selected")
	check(m.props_tab._head.text == head, "Properties still on its properties (%s)" % m.props_tab._head.text)
	# dragged: changes a few frames apart, the builds overlapping
	var flicker := false
	for i in 6:   # (through the panel's own slider, as a drag does: gone from the panel - the part lost - fails)
		var row: Variant = m.props_tab._rows.get(str(d[0]))
		check(row != null, "drag step %d: its slider still in the panel" % i)
		if row == null:
			break
		var sl: HSlider = row["slider"]
		sl.value = sl.value + sl.step * 2.0 if sl.value + sl.step * 2.0 <= sl.max_value else sl.value - sl.step * 2.0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 120 + 90 * i:   # (a hand's pace: each change's build under way, or shown, when the next comes)
			await tree.process_frame
			if m.props_tab._head.text != head:
				flicker = true
	check(await _wait(func(): return m._task < 0 and not m._want and not m.view.busy(), 900), "rebuilt after the drag")
	for f in 3:
		await tree.process_frame
		if m.props_tab._head.text != head:
			flicker = true
	check(picked.call(), "dragged: the same part still selected")
	check(m.props_tab._head.text == head and not flicker, "Properties stayed on its properties, no flicker")
	check(ed.part != null and str(ed.part.get_meta("asset_part", "")) == pid, "ECurves' own selection on it too")
	ed.dirty = false
	m.free()


## The header's Undo / Redo (after the tools' switcher): the open scene's history - disabled with nothing to take back,
## the tooltip naming the step; pressed, the step undone / done again. Out of Talos, on a screen with no history: hidden.
func test_header_undo_redo() -> void:
	var m := _open(false)
	check(await _built(m), "built")
	var ed: Control = m.model.ed
	var h: Node = m.find_child("TalosTitle", true, false).get_parent()
	var u := h.get_node_or_null("TalosUndo") as Button
	var r := h.get_node_or_null("TalosRedo") as Button
	check(u != null and r != null and u.get_index() == 2 and r.get_index() == 3, "Undo and Redo after the X and the switcher")
	check(m.find_children("TalosUndo", "", true, false).size() == 1, "one Undo (ECurves' own not brought into the header)")
	ed._undo.clear()
	ed._redo.clear()
	TalosNav.undo_state(h)
	check(u.visible and u.disabled and r.disabled, "nothing to undo: both disabled")
	ed.add_primitive("box")
	var step := str(ed._undo.back()["name"])
	TalosNav.undo_state(h)
	check(not u.disabled and r.disabled and u.tooltip_text.contains("Undo: " + step), "a step: Undo names it (%s)" % u.tooltip_text)
	var mine: Node = ed.part
	u.pressed.emit()
	check(not mine.is_inside_tree() and ed._undo.is_empty(), "pressed: undone")
	check(not r.disabled and r.tooltip_text.contains("Redo: " + step) and u.disabled, "Redo names it, Undo has nothing left")
	r.pressed.emit()
	check(mine.is_inside_tree() and not u.disabled, "Redo: done again")
	ed.dirty = false
	m.free()
	var box := VBoxContainer.new()
	tree.root.add_child(box)
	var hh: HBoxContainer = TalosNav.header("PATCH NOTES", "", Color.WHITE)[0]
	box.add_child(hh)
	await tree.process_frame
	TalosNav.undo_state(hh)
	check(not (hh.get_node("TalosUndo") as Control).visible and not (hh.get_node("TalosRedo") as Control).visible, "no history: no Undo, no Redo")
	box.free()


## (2026-12-10 playtest) Leaving with unsaved modelling: ECurves asks (Morpheas shows its modelling for the question) -
## Stay puts Morpheas back as it was (the generator's focus, its header), not left on the modelling; and in Object mode A
## picks every object shown, Alt+A none (as Blender's).
func test_unsaved_stay_and_object_select_all() -> void:
	var m := _open(false)
	check(await _built(m), "built")
	var ed: Control = m.model.ed
	m.focus("code")
	ed.add_primitive("box")
	ed.add_primitive("sphere")
	check(ed.dirty, "a change of yours")
	var left := [false]
	m.guard(func(): left[0] = true)
	await tree.process_frame
	check(m.model.stage == "model", "the question asked over the modelling")
	var stay: Button = null
	for b in m.find_children("*", "Button", true, false):
		if (b as Button).text == "Stay" and (b as Button).is_visible_in_tree():
			stay = b
	check(stay != null, "Stay offered")
	if stay:
		stay.pressed.emit()
	await tree.process_frame
	check(not left[0] and m.model.stage == "code", "Stay: still here, the focus as it was (%s)" % m.model.stage)
	# Object mode: A all, Alt+A none.
	var k := InputEventKey.new()
	k.keycode = KEY_A
	k.physical_keycode = KEY_A
	k.pressed = true
	check(ed._plain_key(k), "A taken in Object mode")
	var shown: Array = ed.parts().filter(func(q): return q.is_visible_in_tree() and not ed.curve_tools.locked(q))
	check(ed.selected_parts().size() == shown.size() and shown.size() >= 2, "A: every object shown picked (%d of %d)" % [ed.selected_parts().size(), shown.size()])
	k.alt_pressed = true
	check(ed._plain_key(k), "Alt+A taken")
	check(ed.selected_parts().is_empty() and ed.part == null, "Alt+A: none")
	# Another asset opened over unsaved work: asked before anything switches - Stay leaves the asset, its code and its
	# scene as they were (the build used to replace the scene's base under your objects).
	var was_id := str(m.adapter.get("id", ""))
	var was_parts: int = ed.parts().size()
	var other := "flora" if was_id != "flora" else "fauna"
	m.select(other)
	await tree.process_frame
	stay = null
	for b in m.find_children("*", "Button", true, false):
		if (b as Button).text == "Stay" and (b as Button).is_visible_in_tree():
			stay = b
	check(stay != null and str(m.adapter.get("id", "")) == was_id, "asked first, nothing switched (%s)" % str(m.adapter.get("id", "")))
	if stay:
		stay.pressed.emit()
	await tree.process_frame
	check(str(m.adapter.get("id", "")) == was_id and str(m.model.base_info().get("adapter", "")) == was_id and ed.parts().size() == was_parts and ed.dirty,
		"Stay: the same asset, its scene and your work kept (%s, %d parts)" % [m.adapter.get("id"), ed.parts().size()])
	ed.dirty = false
	await _wait(func(): return m._task < 0 and not m._want, 600)
	m.free()
