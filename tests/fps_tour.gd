extends SceneTree
## The frame-rate tour: plays every area and way of playing in a real window
## (vsync off, no frame cap) and measures each for a few seconds - title
## screen; space at home and in every empire (idle, flying, a battle, the
## Minotaur, every signal site, the Automaton's tabs, docked at a
## station); landing; every landable planet's surface (idle, a long walk that
## streams the world in, a fight, inside a building, the Field Computer, the
## transfer screen at the ship). A scenario passes when its average is at
## least TARGET FPS (120: the user's bar, 2026-12-06),
## 95% of its frames take at most 1000/SMOOTH ms (60 fps: smooth), and none of its frames
## takes over FREEZE_MS (a stutter). tools/fps_test.py also compares each with
## tests/fps_baseline.json (slower by a quarter: a warning, not a failure).
##
##   python3 tools/fps_test.py [filter]      (runs this in a window, your user data untouched)
##   godot --path . --resolution 1920x1080 -s tests/fps_tour.gd [-- <filter>]
##
## Not headless: rendering is what's measured. Not part of tools/test.py (the
## tests run headless, 12 Godots at once - no frame rate to speak of).

var TARGET := 120.0          # --target=N to judge against another average frame rate (the game's bar: 120, 2026-12-06)
const SMOOTH := 60.0          # 95% of frames at least this fast (16.7 ms)
const SECONDS := 4.0          # measured per scenario
const WARMUP := 0.75          # s run first, not measured (art baked on first use)
const HITCH_MS := 25.0        # a frame this long counts as a hitch
const FREEZE_MS := 50.0       # any frame this long fails a scenario (a stutter you'd see)

var results: Array = []
var _filter := ""             # (several: "a town|a forest")
var _weigh := false           # --weigh: what the drawing goes on, branch by branch
var _shots := false           # --shots: a screenshot of each scenario (user://fps_shots/)
var _ablate_on := false       # --ablate: the frame without each part of the engine's work in turn (animations, the HUD, shadows...)
var _attrib := false          # --attrib: for a slow scenario, what its frame time goes on
var _timed := false           # --timed: each script's _process / _physics_process timed on the main thread
var _scene: Node
var _drive := Callable()      # called every frame while measuring (keeps a scenario going)
var galaxy: Node              # (the autoloads: not known by name in a -s script)
var save: Node
var PlanetsS: GDScript           # (class names that use autoloads: loaded at run time)
var SignalSitesS: GDScript
var SkillsS: GDScript


func _initialize() -> void:
	_run()


func _run() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	_attrib = args.has("--attrib")
	_ablate_on = args.has("--ablate")
	_timed = args.has("--timed")
	_weigh = args.has("--weigh")
	_shots = args.has("--shots")
	for a in args:
		if a.begins_with("--target="):
			TARGET = float(a.trim_prefix("--target="))
	args = args.filter(func(a): return not a.begins_with("--"))   # (--attrib, --mute, --window-at=...)
	_filter = args[0] if not args.is_empty() else ""
	galaxy = root.get_node("Galaxy")
	save = root.get_node("SaveGame")
	PlanetsS = load("res://scripts/sim/planet_data.gd")
	SignalSitesS = load("res://scripts/sim/signal_sites.gd")
	SkillsS = load("res://scripts/sim/skills.gd")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	Engine.max_fps = 0
	for i in 3:
		await process_frame
	var art: Node = root.get_node_or_null("ProcArt")
	while art and not art.ready_done:
		await process_frame
	# As the loading screen does: the main scenes loaded up front, kept.
	for path in ["res://scenes/ui/main_menu.tscn", "res://scenes/world/cosmos.tscn", "res://scenes/ui/station_menu.tscn"]:
		art.scenes[path] = load(path)
	galaxy.new_game(false)
	print("FPS tour: target %d FPS, %s, %s" % [TARGET, DisplayServer.window_get_size(), RenderingServer.get_video_adapter_name()])
	await _title()
	await _space3d()
	await _storms_caves_gas()
	await _sea()
	await _talos()
	await _loading()
	_set_scene(null)
	_report()


## A section runs if the filter names it ("space", "surface", "thalassa") or
## one of its scenarios ("space: battle" - its scenario names begin with it).
## (A filter naming scenarios whole - "3d space: a harbour" - leaves out the parts of the tour with none of them: making
## caves and gas giants to measure a town took a minute.)
func _any_named(names: Array) -> bool:
	if _filter == "" or not _filter.contains(": "):
		return true
	return Array(_filter.split("|")).any(func(f): return names.any(func(n): return f.contains(n)))


func _wanted(section: String) -> bool:
	return _filter == "" or Array(_filter.split("|")).any(func(f): return section.contains(f) or f.contains(section))


## Measures `name` for SECONDS (after WARMUP), calling _drive every frame.
var _sn := 0
var _sr := 0


func _measure(name: String, seconds := SECONDS) -> void:
	if _filter != "" and not Array(_filter.split("|")).any(func(f): return name.contains(f)):
		return
	if _timed and OS.get_environment("ATRAPOS_TIMED_FIRST") != "":   # (what freezes just as you arrive: timed before the measuring)
		await _time_scripts()
	var t_end := Time.get_ticks_usec() + int(WARMUP * 1e6)
	while Time.get_ticks_usec() < t_end:
		await process_frame
		if _drive.is_valid():
			_drive.call()
	if OS.get_environment("ATRAPOS_NO_ORBIT") != "" and current_scene != null and current_scene.get("_bodies") != null:   # (what the worlds' turning costs)
		current_scene.set("_bodies", [])
	print("@@profile " + name)   # (for tools/fps_test.py --profile)
	var frames: Array = []
	var cost := {"script": 0.0, "physics": 0.0, "render_cpu": 0.0, "gpu": 0.0}
	var vp := root.get_viewport_rid()
	var work: Array = []
	var st := _stages()
	var trace: Array = []
	var tr := [0, 0.0, 0.0]
	var tally := {}   # (what the workers were at, by the samples it was seen in)
	var looks := 0
	var last := Time.get_ticks_usec()
	t_end = last + int(seconds * 1e6)
	while last < t_end:
		if frames.size() % 12 == 0:   # (the workers' jobs: a stutter's suspects - not every frame: asking costs 0.3 ms)
			work = load("res://scripts/core/jobs.gd").busy_names()
			looks += 1
			for w: String in work:
				tally[w] = float(tally.get(w, 0.0)) + 1.0
			tally["(ground patches)"] = float(tally.get("(ground patches)", 0.0)) + int(load("res://scripts/world/space/cosmos_planet.gd").tasks)
			tally["(levels of detail)"] = float(tally.get("(levels of detail)", 0.0)) + (load("res://scripts/world/models/lod_kit.gd")._jobs as Array).size()
		await process_frame
		if _drive.is_valid():
			_drive.call()
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		if frames[-1] > 60.0 and "--stutter-look" in OS.get_cmdline_user_args() and not has_meta("stut_" + name.md5_text()) and frames.size() > 1:   # (what was on the screen then)
			set_meta("stut_" + name.md5_text(), true)
			print("       (%d draw calls, %.2fM triangles)" % [int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
			_casters()
			root.get_texture().get_image().save_png("user://fps_shots/stutter_%s.png" % name.validate_filename().replace(" ", "_").replace(":", "_"))
			last = Time.get_ticks_usec()
		if frames[-1] > 30.0:   # (a stutter: what it was - scripts or drawing, and what appeared in it)
			var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			var res := int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
			print("       stutter %.1f ms at %.2f s: scripts %.1f ms, render cpu %.1f ms, gpu %.1f ms; nodes %+d, resources %+d, video mem %.0f MB; at work: %s" % [
				frames[-1], frames.reduce(func(a, b): return a + b, 0.0) / 1000.0,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
				RenderingServer.viewport_get_measured_render_time_gpu(vp), nodes - _sn, res - _sr,
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, work + load("res://scripts/core/jobs.gd").busy_names()])
		if frames[-1] > 120.0 and RenderingServer.viewport_get_measured_render_time_gpu(vp) > 100.0 and OS.get_environment("ATRAPOS_GPU_TRAP") != "":
			await _gpu_trap(vp)
			last = Time.get_ticks_usec()
		_sn = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		_sr = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
		cost["script"] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		cost["physics"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		cost["render_cpu"] += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		cost["gpu"] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		tr[0] += 1
		tr[1] += frames[-1]
		tr[2] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		if tr[1] >= 500.0:
			trace.append("%.1f/%.1f" % [tr[1] / tr[0], tr[2] / tr[0]])
			tr = [0, 0.0, 0.0]
	print("@@profile -")
	_stages_end(st)
	print("       along the way (each half second: ms a frame / the GPU's): " + " ".join(trace))
	var names := tally.keys().filter(func(k): return tally[k] / maxi(looks, 1) >= 0.05)
	names.sort_custom(func(a, b): return tally[a] > tally[b])
	print("       at work meanwhile (jobs at once, on average): " + ", ".join(names.map(func(k): return "%s %.1f" % [k, tally[k] / maxi(looks, 1)])))
	if "--casters" in OS.get_cmdline_user_args():
		_casters()
		_plant_levels()
	if "--gpu" in OS.get_cmdline_user_args() or "--gpu-short" in OS.get_cmdline_user_args():
		await _gpu_parts()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--try="):   # (an experiment of its own: a script's go(tour), everything standing still - _without's before / after)
			await (load(a.trim_prefix("--try=")) as GDScript).new().go(self)
	if "--draws" in OS.get_cmdline_user_args():
		await _draw_calls_by_group()
	if "--weigh" in OS.get_cmdline_user_args():
		await _weigh_process(name)
	if _shots:
		DirAccess.make_dir_recursive_absolute("user://fps_shots")
		root.get_texture().get_image().save_png("user://fps_shots/%s.png" % name.validate_filename().replace(" ", "_"))
	for k in cost:
		cost[k] /= maxf(1.0, frames.size())
	_record(name, frames, cost)
	if _attrib:   # (asked for: every scenario measured attributed)
		await _attribute()
	if _ablate_on:
		await _ablate()
	if _timed:
		await _time_scripts()
	if OS.get_environment("ATRAPOS_DRAW_LOG") != "":
		_draw_log()
	if _weigh:
		await _weigh_scene()


## (--weigh) What the drawing goes on: each branch of the scene hidden in turn - the triangles, draw calls and graphics
## time gone with it -, the heavy ones looked into further.

## Each frame's stages timed (usec): the nodes' processing (process_frame -> the last node's), what's put off till after it
## (deferred calls, transforms, skeletons) up to the drawing, the drawing, and the rest (physics, input) to the next.
class _Last extends Node:
	var st: Dictionary
	func _process(_d: float) -> void:
		st["b"] = Time.get_ticks_usec()


func _stages() -> Dictionary:
	var st := {"a": 0, "b": 0, "c": 0, "d": 0, "list": []}
	var n := _Last.new()
	n.st = st
	n.process_priority = 1 << 30
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(n)
	st["node"] = n
	st["fa"] = func():
		var now := Time.get_ticks_usec()
		if st["a"] > 0 and st["d"] > st["c"] and st["c"] >= st["b"] and st["b"] >= st["a"]:
			st["list"].append([st["b"] - st["a"], st["c"] - st["b"], st["d"] - st["c"], now - st["d"]])
		st["a"] = now
	st["fc"] = func(): st["c"] = Time.get_ticks_usec()
	st["fd"] = func(): st["d"] = Time.get_ticks_usec()
	process_frame.connect(st["fa"])
	RenderingServer.frame_pre_draw.connect(st["fc"])
	RenderingServer.frame_post_draw.connect(st["fd"])
	return st


func _stages_end(st: Dictionary) -> void:
	process_frame.disconnect(st["fa"])
	RenderingServer.frame_pre_draw.disconnect(st["fc"])
	RenderingServer.frame_post_draw.disconnect(st["fd"])
	st["node"].queue_free()
	var out := ""
	for k in 4:
		var v: Array = st["list"].map(func(r): return r[k] / 1000.0)
		if v.is_empty():
			return
		var sum: float = v.reduce(func(a, b): return a + b, 0.0)
		v.sort()
		out += "%s %.2f (half under %.2f, a tenth over %.2f); " % [["nodes", "put off", "drawing", "rest"][k], sum / v.size(), v[v.size() / 2], v[v.size() * 9 / 10]]
	print("       stages, ms: " + out)

func _weigh_scene() -> void:
	var all := await _drawn()
	print("       drawn: %.2fM triangles, %d calls, gpu %.2f ms" % [all[0] / 1e6, all[1], all[2]])
	_plant_levels()
	for c in root.get_children():
		await _weigh_in(c, all, 1)


## (ATRAPOS_GPU_TRAP=1) The graphics card stuck on something (a frame over 100 ms of it): each thing drawn hidden for two
## frames in turn while it lasts - the one it's quick without named, then its own parts.
func _gpu_trap(vp: RID) -> void:
	var cam := root.get_camera_3d()
	print("       TRAP: gpu %.0f ms; camera %s" % [RenderingServer.viewport_get_measured_render_time_gpu(vp), cam.global_transform if cam else null])
	root.get_texture().get_image().save_png("user://fps_shots_trap.png")
	var at: Node = root
	for depth in 7:
		var found: Node = null
		for c in at.get_children():
			var vis: Array = ([c] if c is Node3D or c is CanvasLayer else c.find_children("*", "Node3D", false, false)).filter(func(n): return n.visible)
			if vis.is_empty():
				if c.get_child_count() > 0 and not c is Node3D and depth < 2:
					vis = [c]
				else:
					continue
			for n in vis:
				if "visible" in n:
					n.visible = false
			for i in 3:
				await process_frame
			var g := RenderingServer.viewport_get_measured_render_time_gpu(vp)
			for n in vis:
				if is_instance_valid(n) and "visible" in n:
					n.visible = true
			if g < 60.0:
				for i in 3:
					await process_frame
				var again := RenderingServer.viewport_get_measured_render_time_gpu(vp)
				print("       TRAP: without %s (%s): %.1f ms; back with it %.1f ms" % [c.get_path(), c.get_class(), g, again])
				if again < 60.0:
					return   # (over by itself)
				found = c
				break
		if found == null:
			print("       TRAP: no single child of %s" % at.get_path())
			return
		at = found


## (--weigh) What each kind of node costs a frame, engine work too (animation, skeletons, particles): its processing off for
## a few frames, on for a few, in turns - the main thread's time with it less without it.
func _weigh_process(name: String) -> void:
	var by := {}
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is _Last or n == root:
			continue
		var scr: Script = n.get_script()
		var kind := scr.resource_path.get_file() if scr != null and scr.resource_path != "" else n.get_class()
		if n is SkeletonModifier3D:
			if n.active:
				by.get_or_add(kind + " (skeleton)", []).append([n, 2])
			continue
		if n.is_processing():
			by.get_or_add(kind, []).append([n, 0])
		if n.is_processing_internal():
			by.get_or_add(kind + " (engine)", []).append([n, 1])
	var out: Array = []
	for k: String in by:
		var t := [0.0, 0.0]
		for turn in 6:
			for e: Array in by[k]:
				if is_instance_valid(e[0]):
					_switch(e, turn % 2 == 1)
			await process_frame
			var a := Time.get_ticks_usec()
			for f in 8:
				await process_frame
			t[turn % 2] += (Time.get_ticks_usec() - a) / 24000.0
		out.append([t[1] - t[0], k, by[k].size()])
	out.sort_custom(func(a, b): return a[0] > b[0])
	print("  weighed: " + name)
	for r in out.slice(0, 22):
		print("       weigh %6.2f ms  %4d  %s" % [r[0], r[2], r[1]])


func _switch(e: Array, on: bool) -> void:
	match e[1]:
		0: e[0].set_process(on)
		1: e[0].set_process_internal(on)
		2: e[0].active = on


## (--casters) What casts the sun's shadows within their reach, and what's drawn in view: triangles (each one's own full mesh)
## and draws by kind of thing.
func _casters() -> void:
	var cam := root.get_camera_3d()
	if cam == null:
		return
	var shade := {}
	var seen := {}
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Node3D and not (n as Node3D).visible:
			continue
		stack.append_array(n.get_children())
		if not n is GeometryInstance3D or not (n is MeshInstance3D or n is MultiMeshInstance3D):
			continue
		var g: GeometryInstance3D = n
		var m: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g.multimesh else null)
		if m == null:
			continue
		var box: AABB = g.global_transform * g.get_aabb()
		var d := box.get_center().distance_to(cam.global_position)
		var r := box.size.length() * 0.5
		if g.visibility_range_end > 0.0 and d > g.visibility_range_end or d < g.visibility_range_begin:
			continue
		if not m.has_meta("tris_n"):
			var t := 0
			for si in m.get_surface_count():
				t += int(m.surface_get_array_index_len(si) / 3) if m is ArrayMesh else 100
			m.set_meta("tris_n", t)
		var count: int = 1 if g is MeshInstance3D else (g.multimesh.instance_count if g.multimesh.visible_instance_count < 0 else g.multimesh.visible_instance_count)
		var pa := g.get_parent()
		var k := "%s < %s < %s" % [String(g.name).rstrip("0123456789_@"), String(pa.name).rstrip("0123456789_@"), String(pa.get_parent().name).rstrip("0123456789_@") if pa.get_parent() else ""]
		var tris: float = count * float(m.get_meta("tris_n"))
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and d - r < 150.0:
			var e: Array = shade.get_or_add(k, [0, 0.0])
			e[0] += 1
			e[1] += tris
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and (d < r or cam.is_position_in_frustum(box.get_center())):
			var e: Array = seen.get_or_add(k, [0, 0.0])
			e[0] += 1
			e[1] += tris
	for w: Array in [["casting", shade], ["drawn", seen]]:
		var ks: Array = w[1].keys()
		ks.sort_custom(func(a, b): return w[1][a][1] > w[1][b][1])
		for k in ks.slice(0, 14):
			print("         %s %-70s x%-4d %7.2fM" % [w[0], k.left(70), w[1][k][0], w[1][k][1] / 1e6])


## The plants near you by level of detail: how many of each stand, their triangles (what's behind you too).
func _plant_levels() -> void:
	for p in current_scene.get("planets") if current_scene != null and current_scene.get("planets") != null else []:
		var by := {}
		for key: int in p._nf_mmi:
			var mmi: MultiMeshInstance3D = p._nf_mmi[key]
			if not is_instance_valid(mmi) or not mmi.visible or mmi.multimesh == null or mmi.multimesh.mesh == null:
				continue
			var g: Array = p._nf_groups[key / p.NF_SECTORS]
			var m: Mesh = mmi.multimesh.mesh
			if not m.has_meta("tris_n"):
				var n := 0
				for si in m.get_surface_count():
					n += (m as ArrayMesh).surface_get_array_index_len(si) / 3
				m.set_meta("tris_n", n)
			var k := "%s %s x%.0f-%.0f%s" % [p.flora[g[1]].get("kind", "?"), "far" if int(g[8]) == 1 else "near", float(g[3]), float(g[4]), " casting" if g[5] else ""]
			var e: Array = by.get(k, [0, 0.0])
			e[0] += mmi.multimesh.instance_count
			e[1] += mmi.multimesh.instance_count * float(m.get_meta("tris_n"))
			by[k] = e
		var ks := by.keys()
		ks.sort_custom(func(a, b): return by[a][1] > by[b][1])
		for k in ks.slice(0, 16):
			print("         plants %-40s %6d  %.2fM triangles" % [k, by[k][0], by[k][1] / 1e6])


func _weigh_in(n: Node, all: Array, depth: int) -> void:
	var by := {}   # (children alike weighed together: a name without its number)
	for c in n.get_children():
		if (c is Node3D and c.visible) or not c is Node3D:
			var key := String(c.name).rstrip("0123456789_@")
			if not by.has(key):
				by[key] = []
			by[key].append(c)
	for key: String in by:
		var hid := []
		for c: Node in by[key]:
			var roots: Array = [c] if c is Node3D else c.find_children("*", "Node3D", false, false)
			for r: Node3D in roots:
				if r.visible:
					r.visible = false
					hid.append(r)
		if hid.is_empty():
			continue
		var now := await _drawn()
		for r in hid:
			if is_instance_valid(r):
				r.visible = true
		var tris: float = all[0] - now[0]
		if tris > maxf(1e5, all[0] * 0.05) or all[2] - now[2] > 0.4:
			print("       %s%s x%d: %.2fM triangles, %d calls, gpu %.2f ms" % ["  ".repeat(depth), key, by[key].size(), tris / 1e6, all[1] - now[1], all[2] - now[2]])
			if depth < 6 and by[key].size() == 1:
				await _weigh_in(by[key][0], all, depth + 1)


func _drawn() -> Array:
	var out := [0.0, 0.0, 0.0]
	var vp := root.get_viewport_rid()
	for i in 12:
		await process_frame
		if _drive.is_valid():
			_drive.call()
		if i >= 4:
			out[0] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 8.0
			out[1] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME) / 8.0
			out[2] += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 8.0
	return out


## (--timed) Each script's own processing timed on the main thread: every scripted node's _process
## switched off and called from here instead, each call timed, over 120 frames - its
## ms a frame, summed by script (exact, not a frame-time difference). Then switched back on.
func _time_scripts(frames := 400) -> void:
	var procs: Array = []
	for n in root.find_children("*", "", true, false):
		var sc: Script = n.get_script()
		if sc == null or sc.resource_path.get_file().begins_with("fps_tour"):
			continue
		if n.is_processing() and n.has_method("_process"):
			procs.append([n, sc.resource_path.get_file()])
			n.set_process(false)
	var cost := {}
	var calls := {}
	var CW: GDScript = load("res://scripts/world/space/cosmos.gd")
	CW.set("time_steps", true)
	CW.set("step_us", {})
	var t0 := Time.get_ticks_usec()
	var fresh: Array = []   # (what arrives meanwhile: timed too)
	var on_new := func(n: Node) -> void: fresh.append(n)
	node_added.connect(on_new)
	print("       pipelines before: %s" % [_pipes()])
	var looks := _looks()   # (every shader in use: one that's new just as the engine stalls was compiled there)
	var marks: Array = []   # (what the engine did between two frames, when: a long wait's place found by the biggest gap)
	var mark := func(what: String) -> void: marks.append([Time.get_ticks_usec(), what])
	var m_add := func(n: Node) -> void: mark.call("+ %s (%s)" % [n.name, n.get_parent().name if n.get_parent() != null else ""])
	var m_rem := func(n: Node) -> void: mark.call("- %s (%s)" % [n.name, n.get_parent().name if n.get_parent() != null else ""])
	var m_phys := func() -> void: mark.call("physics step")
	var m_pre := func() -> void: mark.call("draw begins")
	var m_post := func() -> void: mark.call("drawn")
	node_added.connect(m_add)
	node_removed.connect(m_rem)
	physics_frame.connect(m_phys)
	RenderingServer.frame_pre_draw.connect(m_pre)
	RenderingServer.frame_post_draw.connect(m_post)
	for f in frames:
		for n in fresh:
			if is_instance_valid(n) and n.get_script() != null and n.is_processing() and n.has_method("_process"):
				procs.append([n, (n.get_script() as Script).resource_path.get_file()])
				n.set_process(false)
		fresh.clear()
		var w0 := Time.get_ticks_usec()
		marks.clear()
		await process_frame
		var w1 := Time.get_ticks_usec()
		if w1 - w0 > 40000:   # (outside the scripts' processing: the engine, physics, deferred calls, coroutines)
			print("       wait: %.1f ms between frames at %d (physics %.1f ms, pipelines %s)" % [(w1 - w0) / 1000.0, f, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, _pipes()])
			if w1 - w0 > 80000:
				var now := _looks()
				for k in now:
					if not looks.has(k):
						print("         new: %s - %s" % [now[k], str(k).left(400)])
				looks.merge(now)
			var seq: Array = [[w0, "the scripts done"]] + marks + [[w1, "the next frame"]]
			for i in range(1, seq.size()):
				if int(seq[i][0]) - int(seq[i - 1][0]) > 15000:
					print("         %.1f ms from \"%s\" to \"%s\"" % [(int(seq[i][0]) - int(seq[i - 1][0])) / 1000.0, seq[i - 1][1], seq[i][1]])
		if _drive.is_valid():
			_drive.call()
		var dt := root.get_process_delta_time()
		for e in procs:
			if not is_instance_valid(e[0]):
				continue
			var n: Node = e[0]
			if not n.is_inside_tree():
				continue
			var a := Time.get_ticks_usec()
			var before: Dictionary = (CW.get("step_us") as Dictionary).duplicate() if e[1] == "cosmos.gd" else {}
			n._process(dt)
			var us := Time.get_ticks_usec() - a
			cost[e[1]] = cost.get(e[1], 0) + us
			if us > 12000:   # (a hitch: whose, and the frame's own step when it's the world's)
				print("       hitch: %s (%s) %.1f ms at frame %d" % [e[1], n.name, us / 1000.0, f])
				if e[1] == "cosmos.gd":
					var su: Dictionary = CW.get("step_us")
					for k in su:
						if int(su[k]) - int(before.get(k, 0)) > 4000:
							print("         %s: %.1f ms" % [k, (int(su[k]) - int(before.get(k, 0))) / 1000.0])
			calls[e[1]] = calls.get(e[1], 0) + 1
	node_added.disconnect(on_new)
	node_added.disconnect(m_add)
	node_removed.disconnect(m_rem)
	physics_frame.disconnect(m_phys)
	RenderingServer.frame_pre_draw.disconnect(m_pre)
	RenderingServer.frame_post_draw.disconnect(m_post)
	var wall := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	for e in procs:
		if is_instance_valid(e[0]):
			e[0].set_process(true)
	var keys := cost.keys()
	keys.sort_custom(func(a, b): return cost[a] > cost[b])
	var total := 0.0
	for k in keys:
		total += cost[k]
	print("       scripts timed on the main thread: %.2f ms a frame of %.2f (%d nodes):" % [total / 1000.0 / frames, wall, procs.size()])
	for k in keys.slice(0, 45):
		print("         %-32s %6.3f ms  (x%d)" % [k, cost[k] / 1000.0 / frames, calls[k] / frames])
	CW.set("time_steps", false)
	var steps: Dictionary = CW.get("step_us")
	var sk := steps.keys()
	sk.sort_custom(func(a, b): return steps[a] > steps[b])
	print("       cosmos.gd's frame, by step:")
	for k in sk:
		if steps[k] / 1000.0 / frames >= 0.01:
			print("           %-40s %6.3f ms" % [k, steps[k] / 1000.0 / frames])


## (ATRAPOS_DRAW_LOG=1) What's drawn: the visible meshes' triangles summed by owner - the nearest scripted
## ancestor's script (else the node's parent's name) - the top 14, and how far the farthest of each is.
func _draw_log() -> void:
	var cam := root.get_viewport().get_camera_3d()
	var by := {}
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var tris := 0
		var count := 1
		var mesh: Mesh = null
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			count = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if mesh == null:
			continue
		if mesh is ArrayMesh:
			for s in mesh.get_surface_count():
				var ix: int = (mesh as ArrayMesh).surface_get_array_index_len(s)
				tris += (ix if ix > 0 else (mesh as ArrayMesh).surface_get_array_len(s)) / 3
		else:
			tris = mesh.get_faces().size() / 3   # (a primitive)
		var o: Node = g
		while o != null and o.get_script() == null:
			o = o.get_parent()
		var key := (o.get_script() as Script).resource_path.get_file() if o != null else str(g.get_parent().name)
		if o != null and o != g and key == "cosmos_planet.gd":   # (a planet's: by what of it - its child holding it, digits dropped)
			var c: Node = g
			while c.get_parent() != o:
				c = c.get_parent()
			var cn := str(c.name)
			var gs: String = c.get_script().resource_path.get_file() if c.get_script() else c.get_class()
			key = "planet/" + gs + ":" + cn.rstrip("0123456789_@").left(24)
		var far: float = cam.global_position.distance_to(g.global_position) if cam else 0.0
		var e: Array = by.get(key, [0, 0, 0.0])
		by[key] = [e[0] + tris * count, e[1] + 1, maxf(e[2], far)]
	var rows := by.keys()
	rows.sort_custom(func(a, b): return by[a][0] > by[b][0])
	print("       drawn (visible triangles by owner):")
	for k in rows.slice(0, 14):
		print("         %-32s %7.2fM tris  %4d nodes  farthest %6.0f m" % [k, by[k][0] / 1e6, by[k][1], by[k][2]])


## The average frame (ms) over `n` frames.
## Shader pipelines made so far: [for meshes, surfaces, draws, specialised].
## Every kind of material drawn now ({what tells its shader apart: a node wearing it}).
func _looks() -> Dictionary:
	var out := {}
	for n: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var ms: Array = [n.material_override, n.material_overlay]
		var mesh: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh != null else null)
		if mesh != null:
			for i in mesh.get_surface_count():
				ms.append(mesh.surface_get_material(i))
				if n is MeshInstance3D:
					ms.append(n.get_surface_override_material(i))
		if n is GPUParticles3D:
			ms.append(n.process_material)
		for m in ms:
			if m == null:
				continue
			var k := ""
			if m is ShaderMaterial:
				k = str(m.shader.resource_path if m.shader != null and m.shader.resource_path != "" else m.shader)
			else:
				k = m.get_class()
				for p: Dictionary in m.get_property_list():
					if p["type"] in [TYPE_BOOL, TYPE_INT] and int(p["usage"]) & PROPERTY_USAGE_STORAGE and not str(p["name"]).begins_with("resource"):
						var v: Variant = m.get(p["name"])
						if int(v) != 0:
							k += " %s=%d" % [p["name"], int(v)]
					elif str(p["name"]).ends_with("_texture") and m.get(p["name"]) != null:
						k += " " + str(p["name"])
			if not out.has(k):
				out[k] = str(root.get_path_to(n)).right(110)
	return out


func _pipes() -> Array:
	return [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW,
		Performance.PIPELINE_COMPILATIONS_SPECIALIZATION].map(func(m): return int(Performance.get_monitor(m)))


func _avg_frame(n := 40) -> float:
	for i in 5:
		await process_frame
		if _drive.is_valid():
			_drive.call()
	var t0 := Time.get_ticks_usec()
	for i in n:
		await process_frame
		if _drive.is_valid():
			_drive.call()
	return (Time.get_ticks_usec() - t0) / 1000.0 / n


## What each script costs: its nodes' own processing switched off for a
## moment (not their children's) - the frame time saved, against the frames
## just before and after (a battle changes as it goes).
## (--ablate) Where a frame goes beyond the scripts: with everything standing still (no script processing), each part of the
## engine's work left out in turn - the frame's ms without it, beside the ones just before and after.
func _ablate() -> void:
	var full := await _avg_frame(90)
	var off: Array = []
	for n in root.find_children("*", "", true, false):
		if n.get_script() != null and n.is_processing():
			off.append(n)
	for n: Node in off:
		n.set_process(false)
	var still := await _avg_frame(60)
	print("       ablate: whole %.2f ms; no scripts %.2f ms (%d nodes)" % [full, still, off.size()])
	var mixers: Array = root.find_children("*", "AnimationMixer", true, false).filter(func(m): return m.active and m.is_inside_tree())
	await _without("animations x%d" % mixers.size(), func(on: bool) -> void:
		for m in mixers:
			if is_instance_valid(m):
				m.active = on)
	var layers: Array = root.find_children("*", "CanvasLayer", true, false).filter(func(l): return l.visible)
	for l: CanvasLayer in layers:
		await _without("canvas layer %s" % l.name, func(on: bool) -> void: if is_instance_valid(l): l.visible = on)
	var suns: Array = root.find_children("*", "Light3D", true, false).filter(func(l): return l.shadow_enabled and l.is_visible_in_tree())
	await _without("shadows x%d" % suns.size(), func(on: bool) -> void:
		for l in suns:
			if is_instance_valid(l):
				l.shadow_enabled = on)
	var parts: Array = root.find_children("*", "GPUParticles3D", true, false).filter(func(l): return l.emitting)
	await _without("particles x%d" % parts.size(), func(on: bool) -> void:
		for l in parts:
			if is_instance_valid(l):
				l.visible = on)
	var views: Array = root.find_children("*", "SubViewport", true, false).filter(func(v): return v.render_target_update_mode != SubViewport.UPDATE_DISABLED)
	var modes: Array = views.map(func(v): return v.render_target_update_mode)
	await _without("sub-viewports x%d" % views.size(), func(on: bool) -> void:
		for i in views.size():
			if is_instance_valid(views[i]):
				views[i].render_target_update_mode = modes[i] if on else SubViewport.UPDATE_DISABLED)
	var groups := {}   # (each kind of thing drawn, by whose it is)
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if g.is_visible_in_tree() and g.layers != 0:
			var gp: Node = g.get_parent()
			var gs: Script = gp.get_script()
			groups.get_or_add(g.get_class() + " < " + (gs.resource_path.get_file() if gs else String(gp.name).rstrip("0123456789_@")), []).append([g, g.layers])
	for k: String in groups:
		if groups[k].size() >= 60:
			await _without("%s x%d" % [k, groups[k].size()], func(on: bool) -> void:
				for e: Array in groups[k]:
					if is_instance_valid(e[0]):
						e[0].layers = e[1] if on else 0)
	await _without("physics", func(on: bool) -> void: PhysicsServer3D.set_active(on))
	await _without("drawing at all", func(on: bool) -> void: RenderingServer.render_loop_enabled = on)
	var own: Array = root.find_children("*", "", true, false).filter(func(n): return n.is_processing_internal() and not n is AnimationMixer)
	var kinds := {}
	for n in own:
		kinds[n.get_class()] = int(kinds.get(n.get_class(), 0)) + 1
	await _without("other nodes' own processing %s" % [kinds], func(on: bool) -> void:
		for n in own:
			if is_instance_valid(n):
				n.set_process_internal(on))
	for n: Node in off:
		if is_instance_valid(n):
			n.set_process(true)
	for i in 20:
		await process_frame


func _without(what: String, set_on: Callable) -> void:
	var a := await _avg_both(40)
	set_on.call(false)
	var b := await _avg_both(40)
	set_on.call(true)
	var c := await _avg_both(40)
	print("         without %-60s %6.2f ms  (saves %5.2f; of the GPU's %.2f ms %5.2f)" % [what, b.x, (a.x + c.x) * 0.5 - b.x, (a.y + c.y) * 0.5, (a.y + c.y) * 0.5 - b.y])


## The frame's and the GPU's average ms over `n` frames (a few let go first: the GPU's are read some frames late).
func _avg_both(n: int) -> Vector2:
	for i in 6:
		await process_frame
	var vp := root.get_viewport_rid()
	var g := 0.0
	var t := Time.get_ticks_usec()
	for i in n:
		await process_frame
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	return Vector2((Time.get_ticks_usec() - t) / 1000.0 / n, g / n)


## (--gpu) Each kind of drawing's share of the frame, everything standing still.
func _gpu_parts() -> void:
	var off: Array = root.find_children("*", "", true, false).filter(func(n): return n.get_script() != null and n.is_processing())
	for n: Node in off:
		n.set_process(false)
	var all: Array = root.find_children("*", "GeometryInstance3D", true, false).filter(func(g): return g.is_visible_in_tree())
	var shade := {}
	var seen := {}
	for g: GeometryInstance3D in all:
		var k := g.get_class()
		var pa: Node = g.get_parent()
		if pa != null:
			k += " < " + String(pa.name).rstrip("0123456789_@") + (" < " + String(pa.get_parent().name).rstrip("0123456789_@") if pa.get_parent() else "")
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shade.get_or_add(k, []).append([g, g.cast_shadow])
		seen.get_or_add(k, []).append(g)
	for k: float in [0.9, 0.8, 0.5]:
		await _without("the picture whole (%.1f of it each way)" % k, func(on: bool) -> void: root.scaling_3d_scale = 1.0 if on else k)
	await _without("the picture whole (0.8, FSR)", func(on: bool) -> void:
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if on else Viewport.SCALING_3D_MODE_FSR
		root.scaling_3d_scale = 1.0 if on else 0.8)
	for pt: Array in [["clouds", "clouds_volume"], ["the air", "atmosphere"]]:
		var gs: Array = all.filter(func(g):
			var m: Material = g.material_override if g.material_override else (g.mesh.surface_get_material(0) if g is MeshInstance3D and g.mesh and g.mesh.get_surface_count() > 0 else null)
			return m is ShaderMaterial and m.shader != null and pt[1] in m.shader.resource_path)
		await _without("%s x%d" % [pt[0], gs.size()], func(on: bool) -> void:
			for g in gs:
				if is_instance_valid(g):
					g.layers = 1 if on else 0)
	var env: Environment = root.get_camera_3d().get_world_3d().environment if root.get_camera_3d() else null
	if env and env.glow_enabled:
		await _without("glow", func(on: bool) -> void: env.glow_enabled = on)
	if "--gpu-short" in OS.get_cmdline_user_args():
		for n in off:
			if is_instance_valid(n):
				n.set_process(true)
		for i in 20:
			await process_frame
		return
	var suns: Array = root.find_children("*", "Light3D", true, false).filter(func(l): return l.shadow_enabled and l.is_visible_in_tree())
	for l: Light3D in suns:
		await _without("shadow of %s %s" % [l.name, l.get_class()], func(on: bool) -> void: l.shadow_enabled = on)
		if l is DirectionalLight3D:
			var mode: int = l.directional_shadow_mode
			await _without("shadows of 4 splits (2)", func(on: bool) -> void: l.directional_shadow_mode = mode if on else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
			var far: float = l.directional_shadow_max_distance
			await _without("shadows to %d m (100)" % far, func(on: bool) -> void: l.directional_shadow_max_distance = far if on else 100.0)
	await _without("the soft filter medium (low)", func(on: bool) -> void:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW))
	await _without("the shadow map 4096 (3072)", func(on: bool) -> void: RenderingServer.directional_shadow_atlas_set_size(4096 if on else 3072, true))
	for w: Array in [["shadows", shade], ["drawing", seen]]:
		var ks: Array = w[1].keys()
		ks.sort_custom(func(a, b): return w[1][a].size() > w[1][b].size())
		for k in ks.filter(func(x): return not "Pad <" in x and not "_Station" in x and not "_Dock" in x and not "Relay" in x and not "Outpost" in x).slice(0, 9):
			var l: Array = w[1][k]
			if w[0] == "shadows":
				await _without("shadows: %s x%d" % [k, l.size()], func(on: bool) -> void:
					for e in l:
						if is_instance_valid(e[0]):
							e[0].cast_shadow = e[1] if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			else:
				await _without("drawing: %s x%d" % [k, l.size()], func(on: bool) -> void:
					for e in l:
						if is_instance_valid(e):
							e.layers = 1 if on else 0)
	for n in off:
		if is_instance_valid(n):
			n.set_process(true)
	for i in 20:
		await process_frame


## (--draws) Which groups of things the frame's draw calls go to (each hidden in turn, everything standing still), and
## what they cost the main thread's submitting.
func _draw_calls_by_group() -> void:
	var off: Array = root.find_children("*", "", true, false).filter(func(n): return n.get_script() != null and n.is_processing())
	for n: Node in off:
		n.set_process(false)
	var groups := {}
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or g.layers == 0:
			continue
		var k := g.get_class()
		var pa: Node = g.get_parent()
		for i in 2:
			if pa == null:
				break
			var sc: Script = pa.get_script()
			k += " < " + (sc.resource_path.get_file() if sc else String(pa.name).rstrip("0123456789_@"))
			pa = pa.get_parent()
		groups.get_or_add(k, []).append([g, g.layers])
	var rows: Array = []
	var vp := root.get_viewport_rid()
	var count := func() -> Array:
		for i in 4:
			await process_frame
		var cpu := 0.0
		for i in 12:
			await process_frame
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		return [int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), cpu / 12.0, float(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1e6]
	var all: Array = await count.call()
	for k: String in groups:
		for e in groups[k]:
			e[0].layers = 0
		var c: Array = await count.call()
		for e in groups[k]:
			if is_instance_valid(e[0]):
				e[0].layers = e[1]
		rows.append([all[0] - c[0], k, groups[k].size(), all[1] - c[1], all[2] - c[2]])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("       draws: %d calls, %.2f ms to submit, %.2fM triangles; by group (calls, things, ms, M triangles):" % all)
	for r: Array in rows.slice(0, 22):
		print("         %5d %5d %6.2f %6.2f  %s" % [r[0], r[2], r[3], r[4], r[1]])
	for n in off:
		if is_instance_valid(n):
			n.set_process(true)
	for i in 20:
		await process_frame


func _attribute() -> void:
	# First: everything's processing off (what's left: drawing and the engine).
	var procs := []
	for n in root.find_children("*", "", true, false):
		if n.is_processing() and n.get_script() != null:
			procs.append(n)
	var on_ms := await _avg_frame(60)
	procs = procs.filter(func(n): return is_instance_valid(n))
	for n in procs:
		n.set_process(false)
	var off_ms := await _avg_frame(60)
	for n in procs:
		if is_instance_valid(n):
			n.set_process(true)
	print("       frame %.2f ms; with no script processing %.2f ms (%d nodes)" % [on_ms, off_ms, procs.size()])
	var by_script := {}
	for n in root.find_children("*", "", true, false):
		var sc: Script = n.get_script()
		if sc == null or not (n.is_processing() or n.is_physics_processing()):
			continue
		var key: String = sc.resource_path.get_file()
		if key == "" or key.begins_with("fps_tour"):
			continue
		if not by_script.has(key):
			by_script[key] = []
		by_script[key].append(n)
	var rows := []
	for key in by_script:
		var before := await _avg_frame(30)
		var nodes: Array = by_script[key].filter(func(n): return is_instance_valid(n))
		var was := []
		for n in nodes:
			was.append([n.is_processing(), n.is_physics_processing()])
			n.set_process(false)
			n.set_physics_process(false)
		var off := await _avg_frame(30)
		for i in nodes.size():
			if is_instance_valid(nodes[i]):
				nodes[i].set_process(was[i][0])
				nodes[i].set_physics_process(was[i][1])
		var after := await _avg_frame(30)
		rows.append([(before + after) * 0.5 - off, key, nodes.size(), (before + after) * 0.5])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("       what its scripts' processing costs (per frame):")
	for r in rows.slice(0, 12):
		if r[0] > 0.3:
			print("         %-32s x%-4d %5.1f ms  (of %.1f)" % [r[1], r[2], r[0], r[3]])


func _record(name: String, frames: Array, cost := {}) -> void:
	var sorted := frames.duplicate()
	sorted.sort()
	var total := 0.0
	for f in frames:
		total += f
	var avg := frames.size() / (total / 1000.0)
	var p95: float = sorted[int(sorted.size() * 0.95)]
	var p99: float = sorted[int(sorted.size() * 0.99)]
	var worst: float = sorted[-1]
	var hitches := frames.filter(func(f): return f > HITCH_MS).size()
	var ok := avg >= TARGET and p95 <= 1000.0 / SMOOTH and worst <= FREEZE_MS
	var r := {"name": name, "fps": avg, "p95_ms": p95, "low1_fps": 1000.0 / p99, "worst_ms": worst, "hitches": hitches,
		"frames": frames.size(), "ok": ok,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"objects": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "cost_ms": cost}
	results.append(r)
	print("  %-4s %-46s %6.0f fps  p95 %5.1f ms  1%%low %5.0f fps  worst %6.1f ms  hitches %d  (%d draw calls, %.2fM triangles, %d nodes)" % [
		"ok" if ok else "SLOW", name, avg, p95, r["low1_fps"], worst, hitches, r["draw_calls"], r["primitives"] / 1e6, r["objects"]])
	if not cost.is_empty():
		print("       (per frame: scripts %.1f ms, physics %.1f ms, render CPU %.1f ms, GPU %.1f ms)" % [cost["script"], cost["physics"], cost["render_cpu"], cost["gpu"]])


func _set_scene(n: Node) -> void:
	_drive = Callable()
	if paused:
		paused = false
	if is_instance_valid(_scene):
		_scene.queue_free()
		await process_frame
		await process_frame
	_scene = n
	if n:
		root.add_child(n)
		current_scene = n


# --- 3D space (Cosmos: the game turning 3D) ----------------------------------

## The home system in 3D: the view from out among the planets, low over an
## ocean world's sea and coast, over a volcanic world, and cruising between
## planets (the ground refining itself as it comes).
func _space3d() -> void:
	if not _wanted("3d"):
		return
	await _title_warmed()
	galaxy.current_system = galaxy.HOME
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	await _set_scene(load("res://scenes/world/cosmos.tscn").instantiate())
	while not _scene.build_settled():
		await process_frame
	var c: Node = _scene
	c.ship.control = false
	await _measure("3d space: by the station")
	# The Automaton open on its 3D maps (the game going on behind).
	for tab in [[1, "3d space: the solar map open"], [2, "3d space: the galaxy map open"]]:
		c.open_computer(tab[0])
		for i in 90:
			await process_frame
		await _measure(tab[1])
	c._computer.close()
	for i in 60:
		await process_frame
	var ocean := -1
	var lava := -1
	for i in c.planets.size():
		match str(c.planets[i].rec.get("type", "")):
			"ocean":
				ocean = i if ocean < 0 else ocean
			"volcanic":
				lava = i if lava < 0 else lava
	c.warp_to(ocean, 800.0, 0.6)
	await _measure("3d space: over an ocean world")
	c.warp_to(ocean, 30.0, 0.7)
	c.ship.drive = {"throttle": 0.6}
	await _measure("3d space: low over the sea")
	c.warp_to(lava, 120.0, 0.9)
	c.ship.drive = {"throttle": 0.6}
	await _measure("3d space: over a volcanic world")
	# On foot: landed in the woods, walking among the plants and animals.
	c.warp_to(ocean, 40.0, 0.0, 0.0, c.land_up(ocean))
	c.land()
	for i in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	c.walker.drive = {"move": Vector2(0.3, 1.0)}
	for i in 120:
		await process_frame
	await _measure("3d space: on foot among plants and animals")
	await _under_the_sea(c, ocean)
	# A pirate camp's guards shooting it out with you.
	var camp: Vector3 = c.camps_of(c.planets[ocean])[0][0]
	var d := camp.normalized()
	var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var at := (camp + t * 30.0).normalized()
	var pl: Node3D = c.planets[ocean]
	c.walker.global_position = pl.to_global(at * (pl.radius + c.walker.floor_at(at * pl.radius) + 0.05))
	c.walker.hp = 100000.0
	c.walker.drive = {"fire": true}
	for i in 4:
		c._life()
	var t0 := Time.get_ticks_msec()   # (the camp as you'd find it walking up: its props set out and its ships down - built on the approach, not timed here)
	while Time.get_ticks_msec() - t0 < 20000:
		var busy := false
		for n in root.get_tree().get_nodes_in_group("pirate_camp"):
			if int(n.get_meta("props_busy", 0)) != 0 or int(n.get_meta("ships_pending", 0)) > 0:
				busy = true
		if not busy:
			break
		await process_frame
	for i in 60:
		await process_frame
	await _measure("3d space: a fight at a pirate camp")
	# Walking through a town: the palace, the houses, the people.
	var ti := -1
	for k in c.planets.size():
		if not c.planets[k].towns.is_empty():
			ti = k
			break
	if ti >= 0:
		var tpl: Node3D = c.planets[ti]
		var txf: Transform3D = load("res://scripts/world/life/cosmos_town.gd").frame(tpl.towns[0], tpl.radius)
		c.walker.drive = {}
		c.walker.set_deck(null)
		c.walker.planet = tpl
		c.walker.global_position = tpl.to_global(txf * Vector3(0, 0.3, 40))
		c.walker.heading = (tpl.global_basis * txf.basis) * Vector3(0, 0, -1)
		c.walker.velocity = Vector3.ZERO
		# Running in from outside it (as you arrive: the town built round you as you come) - its loading.
		var out_at: Vector3 = txf * Vector3(0, 0.3, 520)
		var od: Vector3 = out_at.normalized()
		c.walker.global_position = tpl.to_global(od * (tpl.radius + tpl.ground_at(od) + 0.5))
		c.walker.heading = (tpl.global_basis * txf.basis) * Vector3(0, 0, -1)
		c.walker.drive = {"move": Vector2(0.0, 1.0), "run": true}
		await _measure("3d space: running into a town", 16.0)
		c.walker.drive = {}
		c.walker.global_position = tpl.to_global(txf * Vector3(0, 0.3, 40))
		c.walker.heading = (tpl.global_basis * txf.basis) * Vector3(0, 0, -1)
		c.walker.velocity = Vector3.ZERO
		for i in 300:
			c._towns_tick()
			await process_frame
			var tw = c._towns.get(tpl, [null])[0]
			if tw and tw.built and c.citizens.size() >= 5:
				break
		c.walker.drive = {"move": Vector2(0.0, 0.6)}
		for i in 60:
			await process_frame
		await _measure("3d space: walking through a town")
		# Out of the town into the thickest woods near it: the trees and the undergrowth all round.
		var fl := load("res://scripts/world/life/cosmos_flora.gd")
		for i in 300:
			if tpl.flora_ready:
				break
			await process_frame
		var tdir: Vector3 = (tpl.towns[0]["dir"] as Vector3).normalized()
		var side := tdir.cross(Vector3.UP if absf(tdir.y) < 0.9 else Vector3.RIGHT).normalized()
		var best := tdir
		var best_s := -1.0
		for ring in [300.0, 500.0, 800.0, 1200.0]:
			for a in 24:
				var wd: Vector3 = (tdir + (side.rotated(tdir, TAU * a / 24.0)) * (ring / tpl.radius)).normalized()
				if tpl.shape.height(wd) < 3.0:
					continue   # (the sea, a lake)
				var sc: float = 0.0
				for sp: Dictionary in tpl.flora:
					if str(sp.get("kind", "")) == "tree":
						sc += float(fl.cluster(sp, wd, tpl.radius)) * float(sp.get("density", 1.0))
				if sc > best_s:
					best_s = sc
					best = wd
		var wood_at: Vector3 = best * (tpl.radius + tpl.ground_at(best * tpl.radius) + 1.0)
		var back: Vector3 = (tdir * (tpl.radius + tpl.ground_at(tdir * tpl.radius))) - wood_at
		var up := best
		var ahead := (back - up * back.dot(up)).normalized() * -1.0   # (facing away from the town: deeper in)
		c.walker.global_position = tpl.to_global(wood_at - ahead * 30.0)
		c.walker.heading = tpl.global_basis * ahead
		c.walker.velocity = Vector3.ZERO
		c.walker.drive = {}
		for i in 240:
			await process_frame
		c.walker.drive = {"move": Vector2(0.0, 1.0), "run": true}
		for i in 30:
			await process_frame
		print("forest: tree cover %.2f, %d species" % [best_s, tpl.flora.size()])
		if "--gpu-start" in OS.get_cmdline_user_args():
			for i in 500:   # (its plants and patches in first)
				await process_frame
			_casters()
			_plant_levels()
			await _gpu_parts()
		await _measure("3d space: running into a forest", 12.0)
		# The Automaton's planet map (the globe, the town walked into marked), then its plan.
		c.walker.drive = {}
		c.open_computer(1)
		var pm: Node = c._computer.maps().sub(0)
		for i in 240:
			await process_frame
			if pm._view._globe.mesh is ArrayMesh:
				break
		for i in 30:
			await process_frame
		await _measure("3d space: the planet map open")
		pm.open_plan("town:0", true)
		for i in 90:
			await process_frame
		await _measure("3d space: a town's plan open")
		c._computer.close()
		for i in 30:
			await process_frame
		c.walker.planet = c.planets[ocean]
		c.walker.global_position = pl.to_global(at * (pl.radius + c.walker.floor_at(at * pl.radius) + 0.05))
	# Down a dungeon: its torchlit rooms, its dead coming for you.
	for k in c.planets.size():
		var dpl: Node3D = c.planets[k]
		var ds: Array = c.dungeons_of(dpl)
		if ds.is_empty():
			continue
		c.walker.drive = {}
		c.walker.set_deck(null)
		c.walker.planet = dpl
		var site: Dictionary = {}
		for e in ds:
			if e[0]["kind"] == "dungeon":
				site = e[0]
		if site.is_empty():
			continue
		var key: String = c._chest_key(dpl, site)
		for i in 300:   # (in its world's ground: built as you come near)
			c._dungeon_life(dpl, site["dungeon"]["mouth"])
			if c._dungeon_live.has(key) and c._dungeon_live[key]["woke"]:
				break
			await process_frame
		var dg = c._dungeon_live[key]["node"]
		var room: Rect2 = dg.rooms[0][0]
		c.walker.global_position = dg.to_global(Vector3(room.get_center().x, 0.05, room.get_center().y))
		c.walker.heading = dg.global_basis.x
		c.walker.hp = 100000.0
		c.walker.drive = {"move": Vector2(0.0, 0.7), "fire": true}
		for i in 60:
			await process_frame
		await _measure("3d space: in a dungeon")
		c.walker.drive = {}
		break
	c.walker.set_deck(null)
	c.walker.planet = c.planets[ocean]
	c.walker.global_position = pl.to_global(at * (pl.radius + c.walker.floor_at(at * pl.radius) + 0.05))
	c.walker.hp = 100.0
	c.board() if c.walker.global_position.distance_to(c.ship.global_position) < 11.0 else null
	if c.walker:
		c.walker.queue_free()
		c.walker = null
		c.cam.to_ship()
	c.warp_to(ocean, 45000.0, 0.6)
	c.ship.look_at(c.planets[ocean].global_position, Vector3.UP)
	c.cam._q = c.ship.global_basis.get_rotation_quaternion()
	c.ship.drive = {"throttle": 1.0}
	c.target = c.planets[ocean]
	c.ship.toggle_cruise()
	await _measure("3d space: the Hyperion drive down to a planet")
	# A dogfight: three raiders round you, everyone firing.
	c.ship.drive = {}
	c.ship.cruise = 0
	c.warp_to(ocean, 12000.0, 0.6)
	c._life_rng.seed = 5
	c._pirate_cd = 0.0
	c._traffic()
	c.ship.hull = 1e9
	c.ship.shield = 1e9
	for x in c.npc_ships:
		if is_instance_valid(x) and x.kind == "pirate":
			c.target = x
			x.global_position = c.ship.global_position - c.ship.global_basis.z * 500.0 + Vector3(randf_range(-100, 100), randf_range(-100, 100), 0)
	c.ship.drive = {"fire": true, "throttle": 0.4}
	for i in 60:
		await process_frame
	await _measure("3d space: a dogfight with raiders")
	c.ship.drive = {}
	# A space monster at its lair, attacking.
	if not c.lairs.is_empty():
		for x in c.npc_ships:
			if is_instance_valid(x):
				x.queue_free()
		c.npc_ships.clear()
		var lr: Node3D = c.lairs[0]
		c.ship.global_position = lr.global_position + Vector3(1600, 200, 0)
		c.ship.look_at(lr.global_position, Vector3.UP)
		c.cam._q = c.ship.global_basis.get_rotation_quaternion()
		c._lairs_tick()
		var mon = lr.monster
		for i in 120:
			await process_frame
			if mon and mon.built:
				break
		c.target = mon
		c.ship.drive = {"fire": true}
		for i in 90:
			await process_frame
		await _measure("3d space: a space monster's attack")
		c.ship.drive = {}
	# Docked: walking the hangar.
	for x in c.npc_ships:
		if is_instance_valid(x):
			x.queue_free()
	c.npc_ships.clear()
	c._pirate_cd = 9999.0
	c._place_ship()
	c.dry_run = true
	c.ship.hull = 200.0
	c.ship.shield = 120.0
	c.request_dock(true)
	while not (c.docked and c._dock.is_empty()):
		await process_frame
	c.disembark()
	c.walker.drive = {"move": Vector2(0.2, 1.0)}
	for i in 60:
		await process_frame
	await _measure("3d space: in a station's hangar")
	await _set_scene(null)


## Back aboard (the walker gone, the camera on the ship) - for a warp.
func _to_ship(c: Node) -> void:
	if c.walker:
		c.walker.queue_free()
		c.walker = null
		c.cam.to_ship()
	await process_frame


## On foot on planet `i`, landed at `dir` (planet-local, unit).
func _on_foot(c: Node, i: int, dir: Vector3) -> void:
	await _to_ship(c)
	c.warp_to(i, 40.0, 0.0, 0.0, dir)
	c.land()
	for k in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	for k in 30:
		await process_frame
	c.walker.drive = {}
	c.walker.set_deck(null)
	c.walker.hp = 100000.0


## The great storms (a twister near you, a cyclone's rain, a solar storm on an airless world), the caves' great
## caverns and passages, and a gas giant's inside (its depths, a floating base, a pod of sky whales).
func _storms_caves_gas() -> void:
	if not _wanted("3d") or not _any_named(["twister", "cyclone", "solar storm", "cavern", "cave system", "gas giant", "floating base", "sky whales", "ring ice"]):
		return
	await _title_warmed()
	galaxy.current_system = galaxy.HOME
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	await _set_scene(load("res://scenes/world/cosmos.tscn").instantiate())
	while not _scene.build_settled():
		await process_frame
	var c: Node = _scene
	c.ship.control = false
	c.ship.hull = 1e9
	c.ship.shield = 1e9
	c._pirate_cd = 9999.0
	var WS: GDScript = load("res://scripts/world/space/weather_storms.gd")
	var SS: GDScript = load("res://scripts/world/space/solar_storm.gd")
	# A twister 120 m off, on a world with air.
	var airy := -1
	var airless := -1
	for k in c.planets.size():
		var p: Node3D = c.planets[k]
		if p.weather != null and p.weather.air and p.shape.sea == 1 and airy < 0:
			airy = k
		if p.weather != null and not p.weather.air and p.shape.kind == "rocky" and airless < 0:
			airless = k
	if airy >= 0:
		await _on_foot(c, airy, c.land_up(airy))
		var pl: Node3D = c.planets[airy]
		var d: Vector3 = pl.to_local(c.walker.global_position).normalized()
		var side := (Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).cross(d).normalized()
		var at := d.rotated(side, 120.0 / pl.radius)
		pl.weather.forced = {"twisters": [{"id": 1, "dir": at, "k": 1.0, "r0": 15.0, "kind": "twister", "cell": 0, "spin": 1.0,
			"age": 60.0, "life": 200.0, "move": Vector3.ZERO}]}
		c.walker.heading = (pl.to_global(at * pl.radius) - c.walker.global_position).normalized()
		for k in 90:
			await process_frame
		await _measure("3d space: on foot by a twister")
		# Under a cyclone's eyewall: its wind and rain.
		var mid := d.rotated(side, -0.6 * float(WS.CYCLONE_REACH[1]))
		pl.weather.forced = {"cyclone": {"mid": mid, "r": float(WS.CYCLONE_REACH[1]), "strong": 1.0, "eye": float(WS.CYCLONE_REACH[1]) * float(WS.CYCLONE_EYE),
			"spin": 1.0, "angle": 0.0, "p": 0.5}}
		for k in 90:
			await process_frame
		await _measure("3d space: in a cyclone's rain")
		pl.weather.forced = {}
	# A solar storm on an airless world's day side.
	if airless >= 0:
		var al: Node3D = c.planets[airless]
		await _on_foot(c, airless, al.sun_local.normalized())
		SS.forced = {"phase": "storm", "k": 1.0, "eta": -1.0, "left": 100.0}
		c.walker.drive = {"move": Vector2(0.0, 0.5)}
		for k in 90:
			await process_frame
		await _measure("3d space: a solar storm on an airless world")
		SS.forced = {}
		c.walker.drive = {}
	# The caves: a great cavern, then walking a passage.
	for k in c.planets.size():
		var pl: Node3D = c.planets[k]
		var caves: Array = pl.shape.caves.filter(func(cv): return not cv["under"] and not (cv.get("great", []) as Array).is_empty())
		if caves.is_empty():
			continue
		var cave: Dictionary = caves[0]
		await _on_foot(c, k, ((cave["mouth"] as Vector3) - (cave["way"] as Vector3) * 30.0).normalized())
		c.walker.planet = pl
		var cv = pl.shape.cav
		var rm: Dictionary = cave["rooms"][cave["great"][0]]
		var c0: Vector3 = cv.unwarped(rm["c"])
		var up := c0.normalized()
		var t1 := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
		var spot: Vector3 = c0 + t1 * float(rm["rh"]) * 0.55 + up * 2.0
		var fl: Vector3 = spot.normalized() * (pl.radius + pl.shape.floor_below(spot))
		c.walker.global_position = pl.to_global(fl + fl.normalized() * 0.05)
		c.walker.velocity = Vector3.ZERO
		var f: Vector3 = pl.to_global(c0) - c.walker.global_position
		var wu: Vector3 = c.walker.up()
		c.walker.heading = (f - wu * f.dot(wu)).normalized()
		var t0 := Time.get_ticks_msec()
		for i in 8:
			await process_frame
		while Time.get_ticks_msec() - t0 < 60000 and (pl.voxels == null or pl.voxels.building()):
			await process_frame
		print("cavern: its rock in %d ms" % (Time.get_ticks_msec() - t0))
		await _measure("3d space: in a great cavern")
		c.walker.drive = {"move": Vector2(0.0, 0.6)}
		await _measure("3d space: walking through a cave system")
		c.walker.drive = {}
		break
	# A gas giant: into its clouds, by a floating base, among its sky whales.
	var gas: Node3D = null
	for p in c.planets:
		if p.shape.kind == "gas":
			gas = p
	if gas:
		await _to_ship(c)
		var R: float = gas.radius
		var sun_l: Vector3 = gas.sun_local.normalized()
		var day_up: Vector3 = sun_l.rotated(sun_l.cross(Vector3.UP).normalized(), 0.5).normalized()
		var side: Vector3 = day_up.cross(Vector3.UP).normalized()
		var put := func(p_local: Vector3, look_local: Vector3) -> void:
			c.ship.global_position = gas.to_global(p_local)
			c.ship.look_at(gas.to_global(look_local), gas.global_basis * p_local.normalized())
			c.ship.velocity = Vector3.ZERO
			c._shift_origin(true)
			c.cam._q = c.ship.global_basis.get_rotation_quaternion()
		var u: Vector3 = day_up * R * 0.95
		put.call(u, u + side * R * 0.3)
		c.ship.drive = {"throttle": 0.3}
		for k in 120:
			await process_frame
		await _measure("3d space: inside a gas giant")
		c.ship.drive = {}
		for s in c.stations:
			if str(s.get_script().resource_path).ends_with("cosmos_gas_base.gd"):
				var bl: Vector3 = gas.to_local(s.global_position)
				var bu: Vector3 = bl.normalized()
				put.call(bl + bu.cross(Vector3.UP).normalized() * 700.0 + bu * 120.0, bl)
				for k in 180:
					await process_frame
				await _measure("3d space: by a floating base")
				break
		var GG: GDScript = load("res://scripts/sim/gas_giants.gd")
		var pods: Array = c.gas.pods if not c.gas.pods.is_empty() else GG.pods_of(gas.rec)
		if not pods.is_empty():
			var w0: Vector3 = GG.whale_at(R, pods[0], 0, galaxy.time)
			var ws: Vector3 = w0.normalized().cross(Vector3.UP).normalized()
			put.call(w0 + ws * 500.0 + w0.normalized() * 40.0, w0)
			for k in 30:
				await process_frame
			c.gas.settle_whales()
			for k in 120:
				await process_frame
			await _measure("3d space: among sky whales")
		# Its rings: flying through their ice (CosmosRingFields streaming the sectors round you).
		var RF: GDScript = load("res://scripts/world/space/cosmos_ring_fields.gd")
		var L: Dictionary = gas.shape.look
		var had := float(L.get("rings", 0.0))
		L["rings"] = maxf(had, 1.0)
		var ring: Array = RF.ring_of(gas)
		var fr: Basis = RF.ring_frame(gas)
		var mid := (float(ring[0]) + float(ring[1])) * 0.5
		c.ship.global_position = gas.global_position + fr * Vector3(mid, 60.0, 0.0)
		c.ship.look_at(c.ship.global_position + fr * Vector3(0.0, 0.0, 1.0), fr * Vector3.UP)
		c.ship.velocity = Vector3.ZERO
		c._shift_origin(true)
		c.cam._q = c.ship.global_basis.get_rotation_quaternion()
		c.ship.drive = {"throttle": 0.25}
		for k in 240:
			await process_frame
		print("ring ice: %d sectors, %d rocks" % [c.world.get_node("RingFields").sectors.size(), c.fields.filter(func(f): return f.has_meta("ring")).reduce(func(a, f): return a + f.rocks.size(), 0)])
		await _measure("3d space: in a gas giant's ring ice")
		c.ship.drive = {}
		L["rings"] = had
	await _set_scene(null)


## A sea world's harbour with its ships (the game's own harbours: worked out as you come near), then aboard one.
func _sea() -> void:
	if not _wanted("3d") or not _any_named(["harbour", "aboard", "under the sea"]):
		return
	await _title_warmed()
	galaxy.current_system = galaxy.HOME
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	await _set_scene(load("res://scenes/world/cosmos.tscn").instantiate())
	while not _scene.build_settled():
		await process_frame
	var c: Node = _scene
	c.ship.control = false
	c._pirate_cd = 9999.0
	var SP: GDScript = load("res://scripts/world/sea/sea_ports.gd")
	var sea: Node = c.get_node("Sea")
	for i in c.planets.size():
		var pl: Node3D = c.planets[i]
		if pl.shape.sea != 1:
			continue
		await _on_foot(c, i, c.land_up(i))
		var W: Dictionary = {}
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 60000:
			await process_frame
			W = sea.world(pl)
			if not W.is_empty() and W["ready"]:
				break
		if W.is_empty() or not W["ready"] or (W["ports"] as Array).is_empty():
			continue
		var p0: Dictionary = W["ports"][0]
		var quay: Vector3 = SP.to_world(p0, pl.radius, Vector3(0, 0.2, SP.FRONT_Z - 6.0))
		c.call("_set_down_on_world", str(pl.rec["name"]), [quay.x, quay.y, quay.z])
		var ship: Node3D = null
		t0 = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 60000:
			await process_frame
			var h = (W["harbours"] as Array)[0]
			if h == null or not h.built:
				continue
			var best := INF
			for id in W["ships"]:
				var sh: Node3D = W["ships"][id]
				if is_instance_valid(sh) and sh.global_position.distance_to(c.walker.global_position) < best:
					best = sh.global_position.distance_to(c.walker.global_position)
					ship = sh
			if ship:
				break
		print("sea: harbour of %s, ship %s, in %d ms" % [pl.rec["name"], ship, Time.get_ticks_msec() - t0])
		c.walker.hp = 100000.0
		c.walker.drive = {"move": Vector2(0.0, 0.4)}
		for k in 60:
			await process_frame
		await _measure("3d space: a harbour, its ships loading")
		if ship:
			c.walker.drive = {}
			c.walker.set_deck(ship)
			c.walker.global_position = ship.to_global(ship.on_deck(Vector3(0.8, 0, 1.0)))
			c.walker.set_deck(ship)
			for k in 120:
				await process_frame
			await _measure("3d space: aboard a ship")
		break
	await _set_scene(null)


# --- Title -----------------------------------------------------------------

## Under the sea (CosmosUnderwater): the camera dived 5 m under the surface
## of a 10-15 m deep stretch of the ocean world, by day - the underwater
## passes, the floor's life, the fish. (The camera's put there by hand: its
## own keeps it over the water.)
func _under_the_sea(c: Node, ocean: int) -> void:
	var uw: Node = c.get("underwater")
	if uw == null:
		uw = load("res://scripts/world/life/cosmos_underwater.gd").new()
		uw.cosmos = c
		c.add_child(uw)
	var pl: Node3D = c.planets[ocean]
	var d := Vector3.ZERO
	for i in 20000:
		var v := Vector3(sin(i * 1.7 + 0.3), cos(i * 2.3), sin(i * 0.9 + 1.0)).normalized()
		var h: float = pl.shape.height(v)
		if h < -10.0 and h > -15.0 and v.dot(pl.sun_local) > 0.55:
			d = v
			break
	if d == Vector3.ZERO:
		return
	var depth: float = -pl.shape.height(d)
	c.walker.global_position = pl.to_global(d * pl.radius)   # (swimming at the surface above; `d` its own frame)
	c.walker.drive = {}
	c.cam.set_process(false)
	c.cam.set_physics_process(false)
	var eye: Vector3 = pl.to_global(d * (pl.radius - 5.0))
	var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	c.cam.global_position = eye
	c.cam.look_at(eye + pl.dir_world(t * 10.0 - d * (depth - 5.0) * 0.25), pl.dir_world(d))
	for i in 600:   # (the floor's cells built, their buffers in)
		await process_frame
		if i > 90 and not uw.shown_cells.is_empty() and uw._apply.is_empty() and uw._area_task == -1:
			break
	await _measure("3d space: under the sea")
	c.cam.set_process(true)
	c.cam.set_physics_process(true)


func _title() -> void:
	if not _wanted("title"):
		return
	await _set_scene(load("res://scenes/ui/main_menu.tscn").instantiate())
	await _measure("title screen")
	await _title_warmed()


## The title's warm-up (CosmosWarm: every 3D shader compiled, its pipelines made) done -
## as in a game, which always passes the title: a run filtered to the 3D scenarios
## measured them cold (each first-drawn material a 40-140 ms frame, never seen in play).
func _title_warmed() -> void:
	var CW: GDScript = load("res://scripts/world/models/cosmos_warm.gd")
	var title: Node = _scene
	if not CW.done:
		title = load("res://scenes/ui/main_menu.tscn").instantiate()
		await _set_scene(title)
		for i in 30:
			await process_frame
	if title == null or not is_instance_valid(title):
		return
	var w0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - w0 < 60000 and not load("res://scripts/world/models/cosmos_warm.gd").done:   # (begun only once the world's code is in, since 0131: not there yet, it was taken for done - a game never warmed up was measured)
		await process_frame
	while Time.get_ticks_msec() - w0 < 60000 and root.get_children().any(func(n): return n.get_script() != null and str(n.get_script().resource_path).ends_with("cosmos_warm.gd")):   # (on the root: MainMenu._start_warmup)
		await process_frame


# --- Talos -----------------------------------------------------------------

## Talos, the editor: each tool, Patch Notes with its infographic
## animating, and going from tool to tool on the rail.
func _talos() -> void:
	if not _wanted("talos"):
		return
	var host: Node = load("res://scenes/editor/editor.tscn").instantiate()
	await _set_scene(host)
	for i in 10:
		await process_frame
	host.show_tool("morpheas")
	for i in 120:   # (its first build in)
		await process_frame
	await _measure("talos: morpheas")
	var mo: Node = host.tools.get("morpheas")
	if mo:   # (an animal in motion: its Rig stepped each frame, its bones drawn over it)
		mo.select("mammoth")
		for i in 600:
			await process_frame
			if mo._task < 0 and not mo._want and not mo.view.busy() and mo.view.anim._live and mo.view.anim.owner_id == "mammoth":
				break
		mo.view.anim.put("speed", 1.6)
		mo.view.anim.put("idle", false)
		await _measure("talos: morpheas, the mammoth walking, its bones drawn")
	host.show_tool("mesh")   # (F6: Morpheas's modelling - ECurves in its viewport)
	if mo:
		mo.model.ed.add_primitive("box")
		mo.model.ed.frame_all()
	await _measure("talos: morpheas modelling (ECurves)")
	host.show_tool("anim")
	await _measure("talos: animation editor")
	host.show_tool("fx")
	await _measure("talos: effects editor")
	# Patch Notes (the title screen's now), its infographic animating.
	var versions: Control = load("res://scripts/editor/patcher.gd").open_over(host)
	for i in 5:
		await process_frame
	_drive = func():   # (the infographic's step animation, again and again)
		if Engine.get_process_frames() % 120 == 0:
			versions._view.restart()
	await _measure("talos: patch notes, infographic animating")
	_drive = Callable()
	versions._back()
	for i in 3:
		await process_frame
	# Every tool built by now: going round the rail, a tool every 10 frames.
	var order := ["mesh", "anim", "fx", "morpheas"]
	var k := [0]
	_drive = func():
		if Engine.get_process_frames() % 10 == 0:
			host.show_tool(order[k[0] % order.size()])
			k[0] += 1
	await _measure("talos: switching tools on the rail")
	_drive = Callable()


# --- Space -----------------------------------------------------------------





# --- Landing ---------------------------------------------------------------



# --- Planet surfaces -------------------------------------------------------

const FIGHTERS := {"fo": "wolf", "ic": "frostwolf", "vo": "pyrohound"}



# --- Loading: every change of scene and every first opening -----------------

## A transition (`action`, then frames until `done` is true, and 20 more). Under a loading screen the frame rate
## is NOT judged (2026-12-17, the user: "when there's a loading screen, I don't really care so much about how many
## frames per second I'm getting"): only a freeze fails it - a frame over LOAD_MS (the veil's animation visibly
## stopping); its time is the loading time (judged by tools/load_test.py's bars). Frames over 33 ms are still listed,
## for reference.
const LOAD_MS := 250.0
func _watch(name: String, action: Callable, done: Callable, timeout := 30.0) -> void:
	if _filter != "" and not name.contains(_filter) and not _filter.contains("loading"):
		return
	for i in 5:
		await process_frame
	print("@@profile " + name)   # (for tools/fps_test.py --profile)
	var frames := []
	var last := Time.get_ticks_usec()
	var t0 := Time.get_ticks_msec()
	action.call()
	var after := -1
	var split := []   # per frame: [ms of scripts and processing (up to the drawing), ms of drawing (the renderer: first-time shaders, pictures)]
	var marks := [last, last]   # when the frame's drawing began and ended
	var pre := func(): marks[0] = Time.get_ticks_usec()
	var post := func(): marks[1] = Time.get_ticks_usec()
	RenderingServer.frame_pre_draw.connect(pre)
	RenderingServer.frame_post_draw.connect(post)
	var was := _pipes()   # (a long frame's reasons: shaders compiled, video memory taken, the jobs at work)
	var vm := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	while Time.get_ticks_msec() - t0 < timeout * 1000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		split.append([(marks[0] - last) / 1000.0, (marks[1] - marks[0]) / 1000.0])
		var nn := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		var nr := int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
		if frames[-1] > LOAD_MS:
			print("       (frame %d: %.0f ms - nodes %+d, resources %+d, %s)" % [frames.size() - 1, frames[-1], nn - _sn, nr - _sr, current_scene.name if current_scene else "-"])
		var ps := _pipes()
		var v2 := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
		if frames[-1] > LOAD_MS:
			print("       (  shaders %s, video memory %+.1f MB, draw calls %d, objects %d, setup %.1f ms, veil %s, at work: %s)" % [range(4).map(func(i): return ps[i] - was[i]), (v2 - vm) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_frame_setup_time_cpu(),
				root.get_children().any(func(c): return str(c.name).contains("Veil")), str(load("res://scripts/core/jobs.gd").busy_names()).left(200)])
		was = ps
		vm = v2
		_sn = nn
		_sr = nr
		last = now
		if after < 0 and done.call():
			after = 0
		if after >= 0:
			after += 1
			if after > 20:
				break
	RenderingServer.frame_pre_draw.disconnect(pre)
	RenderingServer.frame_post_draw.disconnect(post)
	print("@@profile -")
	var sorted := frames.duplicate()
	sorted.sort()
	var worst: float = sorted[-1] if not sorted.is_empty() else 0.0
	var long := []
	for i in frames.size():
		if frames[i] > 8.4:
			long.append("%d: %.0f (scripts %.0f, drawing %.0f)" % [i, frames[i], split[i][0], split[i][1]] if frames[i] > LOAD_MS else "%d: %.0f" % [i, frames[i]])
	var ok := worst <= LOAD_MS and after >= 0
	results.append({"name": name, "fps": frames.size() / maxf(0.001, (Time.get_ticks_msec() - t0) / 1000.0), "p95_ms": 0.0, "low1_fps": 0.0,
		"worst_ms": worst, "hitches": long.size(), "frames": frames.size(), "ok": ok, "load": true, "seconds": (Time.get_ticks_msec() - t0) / 1000.0})
	print("  %-4s %-46s %5.2f s   worst frame %6.1f ms   frames over 8 ms: %d%s" % ["ok" if ok else "SLOW", name, (Time.get_ticks_msec() - t0) / 1000.0, worst, long.size(),
		"" if after >= 0 else "  (never finished)"])
	if not long.is_empty():
		print("       long frames (ms): %s" % ", ".join(long.slice(0, 24)))
		var over := long.filter(func(x): return str(x).contains("scripts"))
		if not over.is_empty():
			print("       over %d ms: %s" % [LOAD_MS, ", ".join(over.slice(0, 8))])


func _loading() -> void:
	if not _wanted("loading"):
		return
	var old_id := 0
	# The 3D preview from the title screen (Cosmos: a system in 3D built under the veil).
	var title: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	await _set_scene(title)
	for i in 30:
		await process_frame
	# (the title's warm-up done first - CosmosWarm, a second or so: New game is never pressed sooner)
	var w0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - w0 < 60000 and not load("res://scripts/world/models/cosmos_warm.gd").done:   # (begun only once the world's code is in, since 0131: not there yet, it was taken for done - a game never warmed up was measured)
		await process_frame
	while Time.get_ticks_msec() - w0 < 60000 and root.get_children().any(func(n): return n.get_script() != null and str(n.get_script().resource_path).ends_with("cosmos_warm.gd")):   # (on the root: MainMenu._start_warmup)
		await process_frame
	print("  (the title's warm-up: %.1f s)" % ((Time.get_ticks_msec() - w0) / 1000.0))
	old_id = title.get_instance_id()
	await _watch("loading: 3D space from the title", func(): title._on_space3d(false),
		func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.name == "Cosmos" and current_scene.build_settled(), 30.0)
	_scene = current_scene
	for i in 30:
		await process_frame
	old_id = _scene.get_instance_id()
	var dest3: String = str(load("res://scripts/sim/galaxy.gd").stars_within(_scene.system_id, 30.0)[0][0])
	await _watch("loading: a hyperdrive jump", func(): _scene.jump(dest3),
		func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.name == "Cosmos" and current_scene.build_settled(), 30.0)
	_scene = current_scene


# --- Report ----------------------------------------------------------------

func _report() -> void:
	var slow := results.filter(func(r): return not r["ok"])
	for t in [240.0, 600.0]:   # (for reference: how far over the bar)
		var under := results.filter(func(r): return not r.get("load", false) and (r["fps"] < t or r["p95_ms"] > 1000.0 / t))
		print("At %d FPS (average, and 95%% of frames): %d of %d scenarios fall short%s" % [t, under.size(), results.size(),
			"" if under.is_empty() else " - " + ", ".join(under.map(func(r): return "%s %.0f" % [r["name"], r["fps"]]))])
	print("\n%d scenarios, %d under %d FPS%s" % [results.size(), slow.size(), TARGET, ":" if not slow.is_empty() else "."])
	for r in slow:
		if r.get("load", false):
			print("  - %s: a frame of %.0f ms (loading must stay under %.0f ms)" % [r["name"], r["worst_ms"], LOAD_MS])
		else:
			print("  - %s: %.0f fps (p95 %.1f ms, worst %.1f ms)" % [r["name"], r["fps"], r["p95_ms"], r["worst_ms"]])
	var f := FileAccess.open("user://fps_tour.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(results, "\t"))
		f.close()
	load("res://scripts/core/jobs.gd").quit_when_quiet(self, 0 if slow.is_empty() else 1)   # (as the game: its workers done first - quitting at once hung now and then)
