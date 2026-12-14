extends "res://scripts/editor/proteas/pe_ide.gd"
## Talos > Proteas: an IDE for Proteas, the game's own GDScript (scripts/proteas/ - the Archive's Proteas book teaches it),
## laid out like Delphi's and Lazarus's. Along the top a menu bar (File, Edit, Search, View, Project, Run) and the speed
## buttons; on the left the Project Manager (every folder and script under res://scripts - .cpc units, Proteas's own, in
## colour; double-click opens) over the Structure view (the open unit's classes, signals, constants, variables and
## functions - click jumps); in the middle the source editor (pe_code.gd: tabs, colours, folding, Code Insight,
## breakpoints, find / replace, go to definition); on the right the Object Inspector over the running game
## (pe_inspector.gd: properties edited live; an event double-clicked writes and connects a handler); below, the Messages
## (compile errors, search hits, what runs return - click one for its line) and the debugger's panes (MorpheasDebug's:
## the stack, variables, watches, a console at the paused frame, the breakpoints, the run's output).
## Saving a unit compiles a .cpc to its .gd and hot-reloads it into the running game. Run (F9) runs the unit's run / main
## - under the debugger on a worker when it has breakpoints (steps, run to the cursor), else on the main thread.
## Two files: proteas/pe_ide.gd (the screen, files, the panes) < this one (running, debugging, polling, keys).
## No class_name (load by path: scenes/editor/proteas_editor.tscn).

# --- Running and debugging -------------------------------------------------------------------------------------------

## The open unit's text as GDScript in a scratch file (runs never touch the real one): [path, error].
func _scratch() -> Array:
	var p := current()
	if p == "":
		return ["", "no unit open"]
	var r: Dictionary = P.translate(code.text_of(p))
	if str(r["error"]) != "":
		return ["", "line %d: %s" % [int(r["line"]) + 1, r["error"]]]
	var dir := "user://proteas_runs"
	DirAccess.make_dir_recursive_absolute(dir)
	var sp := dir.path_join(p.get_file().get_basename() + ".gd")
	var f := FileAccess.open(sp, FileAccess.WRITE)
	f.store_string(str(r["text"]))
	f.close()
	return [sp, ""]


## Run (F9): a paused run goes on; a unit with breakpoints runs under the debugger; else plainly.
func run() -> void:
	if _task >= 0:
		if MorpheasDebug.is_stopped():
			step(MorpheasDebug.RUN)
		return
	if not code.breakpoints_of(current()).is_empty():
		debug()
	else:
		run_plain()


## The unit's run (or main) on the main thread; what it returns in the Messages. -> that value.
func run_plain() -> Variant:
	var s := _scratch()
	if str(s[1]) != "":
		say("doesn't compile: " + str(s[1]), RED)
		return null
	var R: GDScript = load(RUN)
	say("run " + current().get_file(), NeonTheme.TEXT_DIM)
	var v: Variant = R.run_file(str(s[0]))
	if v is String and str(v).begins_with("error: "):
		say(str(v), RED, [current(), _line_in(str(v))])
	else:
		say("=> " + MorpheasDebugPanel.brief(v), NeonTheme.CYAN)
	return v


static func _line_in(t: String) -> int:
	var m := RegEx.create_from_string("line (\\d+)").search(t)
	return int(m.get_string(1)) if m else 1


## The unit run on a worker under the debugger (its breakpoints, steps; the panes below).
func debug() -> void:
	if _task >= 0:
		return
	var s := _scratch()
	if str(s[1]) != "":
		say("doesn't compile: " + str(s[1]), RED)
		return
	MorpheasDebug.clear_breakpoints()
	for l in code.breakpoints_of(current()):
		MorpheasDebug.set_breakpoint(int(l), true)
	if _temp_bp > 0:
		MorpheasDebug.set_breakpoint(_temp_bp, true)
	var R: GDScript = load(RUN)
	var r: Dictionary = R.debug_file(str(s[0]))
	if str(r["error"]) != "":
		say(str(r["error"]), RED, [current(), _line_in(str(r["error"]))])
		return
	_task = int(r["task"])
	_box = r["box"]
	set_meta("debugging", current())
	say("debug " + current().get_file(), NeonTheme.TEXT_DIM)
	_buttons()


func step(how: int) -> void:
	if _task < 0 or not MorpheasDebug.is_stopped():
		return
	code.set_executing("", 0)
	MorpheasDebug.resume(how)


func pause() -> void:
	if _task >= 0:
		MorpheasDebug.pause()


func run_to_cursor() -> void:
	var c := code.edit()
	if c == null:
		return
	var line := c.get_caret_line() + 1
	if _task >= 0:
		if MorpheasDebug.is_stopped():
			code.set_executing("", 0)
			MorpheasDebug.resume(MorpheasDebug.RUN, line)
		return
	_temp_bp = line
	debug()


func stop_debug() -> void:
	if _task < 0:
		return
	var R: GDScript = load(RUN)
	R.debug_cancel(_task)
	_finish("stopped")


func _finish(why: String) -> void:
	code.set_executing("", 0)
	dbg.clear_stop()
	_task = -1
	_temp_bp = -1
	_shown_stop = false
	remove_meta("debugging")
	say(why, NeonTheme.CYAN)
	_buttons()


func _buttons() -> void:
	var on := _task >= 0
	var stopped := on and MorpheasDebug.is_stopped()
	for id in ["Pause", "Stop"]:
		(_run_btns[id] as Button).disabled = not on
	for id in ["Step over", "Step into", "Step out"]:
		(_run_btns[id] as Button).disabled = not stopped


func toggle_breakpoint() -> void:
	var c := code.edit()
	if c == null:
		return
	var l := c.get_caret_line()
	c.set_line_as_breakpoint(l, not c.is_line_breakpointed(l))


func clear_breakpoints() -> void:
	var c := code.edit()
	if c:
		c.clear_breakpointed_lines()
	dbg.show_breakpoints({})


func _bp_dict() -> Dictionary:
	var out := {}
	for l in code.breakpoints_of(current()):
		out[int(l)] = MorpheasDebug.breakpoints.get(int(l), {"cond": "", "hit_at": 0, "hits": 0, "on": true})
	return out


func _process(_delta: float) -> void:
	if structure and not has_meta("structure_toggle"):
		set_meta("structure_toggle", true)   # (the Structure toggle: made if missing - an IDE made before it)
		var sb := find_child("SpeedBar", true, false)
		if sb:
			_structure_toggle(sb)
	if _index_task >= 0 and WorkerThreadPool.is_task_completed(_index_task):
		WorkerThreadPool.wait_for_task_completion(_index_task)
		_index_task = -1
		code.index_ready()
	if _find_task >= 0 and WorkerThreadPool.is_task_completed(_find_task):
		_find_done()
	if _struct_due >= 0.0 and Time.get_ticks_msec() / 1000.0 >= _struct_due:
		_struct_due = -1.0
		refresh_structure()
	if _task < 0 or has_meta("talos_off"):
		return
	var out := MorpheasDebug.drain()
	if not out.is_empty():
		dbg.add_output(out)
	if WorkerThreadPool.is_task_completed(_task):
		var R: GDScript = load(RUN)
		R.debug_done(_task)
		_finish("=> " + MorpheasDebugPanel.brief(_box.get("value")))
		return
	var stopped := MorpheasDebug.is_stopped()
	if stopped and not _shown_stop:
		_shown_stop = true
		var at: Dictionary = MorpheasDebug.at
		if _temp_bp > 0:
			MorpheasDebug.set_breakpoint(_temp_bp, false)
			_temp_bp = -1
		dbg.show_stop(at)
		dbg.show_breakpoints(_bp_dict())
		var p := str(get_meta("debugging", current()))
		code.set_executing(p, int(at.get("line", 0)))
		bottom.current_tab = bottom.get_tab_idx_from_control(dbg.vars)
		_say("stopped at line %d (%s)" % [int(at.get("line", 0)), at.get("reason", "")])
		_buttons()
	elif not stopped and _shown_stop:
		_shown_stop = false
		code.set_executing("", 0)
		dbg.clear_stop()
		_buttons()


func _exit_tree() -> void:
	for t in [_index_task, _find_task]:
		if t >= 0:
			WorkerThreadPool.wait_for_task_completion(t)
	_index_task = -1
	_find_task = -1
	if _task >= 0:
		var R: GDScript = load(RUN)
		R.debug_cancel(_task)
		_task = -1


# --- Keys ------------------------------------------------------------------------------------------------------------

## The IDE's keys (Settings > Controls, "Talos - Proteas"), then the source editor's ("Talos - Code") while it has the
## keys.
const KEYS := ["talos_save", "talos_new", "proteas_open", "proteas_save_all", "proteas_close", "proteas_find_files",
	"proteas_goto_line", "proteas_check", "proteas_run", "proteas_run_plain", "proteas_pause", "proteas_stop",
	"proteas_step_over", "proteas_step_into", "proteas_step_out", "proteas_to_cursor", "proteas_breakpoint"]


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or has_meta("talos_off"):
		return
	if has_meta("embedded"):   # (Morpheas's pane: its keys only while the focus is inside it)
		var fo := get_viewport().gui_get_focus_owner()
		if fo == null or not is_ancestor_of(fo):
			return
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	var id := ""
	for a: String in KEYS:
		if Keybinds.pressed(k, a):
			id = a
			break
	if id != "":
		_key(id)
		get_viewport().set_input_as_handled()
		return
	var f := get_viewport().gui_get_focus_owner()
	if f != null and code.is_ancestor_of(f) and code.key(k):
		get_viewport().set_input_as_handled()


func _key(id: String) -> void:
	if has_meta("embedded") and (id == "talos_new" or id.begins_with("proteas_run") or id in ["proteas_pause", "proteas_stop", "proteas_step_over", "proteas_step_into", "proteas_step_out", "proteas_to_cursor", "proteas_breakpoint"]):
		return   # (Morpheas's Code pane: no runs here - Morpheas's builds are the debugger's)
	match id:
		"talos_save": save()
		"talos_new": _new_unit_ask()
		"proteas_open": open_ask()
		"proteas_save_all": save_all()
		"proteas_close": close_current()
		"proteas_find_files": _find_files_ask()
		"proteas_goto_line": _goto_line_ask()
		"proteas_check": check_syntax()
		"proteas_run": run()
		"proteas_run_plain": run_plain()
		"proteas_pause": pause()
		"proteas_stop": stop_debug()
		"proteas_step_over": step(MorpheasDebug.STEP_OVER)
		"proteas_step_into": step(MorpheasDebug.STEP_INTO)
		"proteas_step_out": step(MorpheasDebug.STEP_OUT)
		"proteas_to_cursor": run_to_cursor()
		"proteas_breakpoint": toggle_breakpoint()
