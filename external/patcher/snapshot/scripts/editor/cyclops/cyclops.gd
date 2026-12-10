class_name Cyclops
extends VBoxContainer
## Cyclops: an interactive tutorial of the GDScript file open in Morpheas or Proteas (their eye button). The file read
## into a lesson (CyLesson, on a worker): its first step the file at a glance, then a step a statement -
## the code spotlit and its parts labelled over it (CyOverlay), what it does in plain words, a picture of it
## (CyGraphic), and - when the file is the generator the viewport shows - the triangles that line made, lit
## in the viewport (from a trace build). Back, Play / Pause (it goes on by itself, each step as long as it
## takes to read), Next, Skip (past a block: a function, a loop, an if), the chapters, the progress bar;
## where you were is kept a file (user://cyclops.json) - opened again, it resumes there.
## Your code: the step's line, yours to change - or to add lines to - and the viewport builds it live; the
## file itself stays untouched (every open file read-only while Cyclops is on): your changes are a copy's
## (Morpheas builds the copy - its meta "cy_src"), each kept as you go on, Reset / Reset all to drop them.
## Its prints show under it. Cyclops closed: the copy's gone, the viewport the file's again.
## In Proteas (no viewport) your code is checked as you type instead. A panel over the host's code editor:
## Cyclops.of / Cyclops.switch make and turn it on (the host's toggle_cyclops calls them).

const SAVE := "user://cyclops.json"
const SNIP_AFTER := 0.45     # s after the last key: your code built
const READ_WPS := 3.2        # words a second: how long Play stays on a step
const FS := 15

var m: Control                # Morpheas
var code: MorpheasCode
var lesson: CyLesson
var path := ""
var i := 0
var active := false
var playing := false
## Your changes: the step's first line -> {end, lead, text} (lines of the file, as it is).
var edits := {}

var _task := -1
var _made: Array = []          # (the worker's lesson)
var _task_path := ""
var _task_hash := 0             # (its source's hash)
## Lessons still being read that nobody waits for (Cyclops closed, another file opened): [task, path, out, source hash] -
## waited for once done (never blocking: a big file's takes seconds), taken back if their file's opened again.
var _orphans: Array = []
var _play_t := 0.0
var _snip_due := -1.0
var _setting := false          # (the snippet's text set by Cyclops, not typed)
var _await_build := false
var _check: MorpheasCompile.Task
var _trace_asked := ""
var _trace_src := ""
var _line_tris := {}           # line -> triangles it made (the trace)
var _hl: MeshInstance3D
var _saved := {}
var _save_due := -1.0
var _locked: Array = []        # CodeEdits made read-only
var _base_tris := -1

var _overlay: CyOverlay
var _graphic: CyMap
var _title: Label
var _body: RichTextLabel
var _snippet: CodeEdit
var _status: RichTextLabel
var _output: Label
var _step_lbl: Label
var _bar: HSlider
var _time: ProgressBar
var _play_btn: Button
var _chapters: OptionButton
var _reset_btn: Button
var _reset_all_btn: Button
var _tip: Panel                 # Cyclops's own tooltip (placed in empty space)
var _tip_lbl: Label
var _tip_on: Control            # the control hovered
var _tip_t := -1.0              # how long it's been hovered (-1: not)


static func make(morpheas: Control) -> Cyclops:
	var c := Cyclops.new()
	c.m = morpheas
	c.code = morpheas.get("code")
	c.name = "Cyclops"
	c._build()
	return c


## Cyclops of `host` (an editor with a MorpheasCode as `code`: Morpheas, Proteas), made the first time -
## a panel over the lower part of the code editor (the code's lines above it; its grip drags the line between).
static func of(host: Control) -> Cyclops:
	if host.has_meta("cyclops") and is_instance_valid(host.get_meta("cyclops")):
		return host.get_meta("cyclops")
	var cy := Cyclops.make(host)
	host.set_meta("cyclops", cy)
	var panel := PanelContainer.new()
	panel.name = "CyclopsPanel"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.03, 0.025, 0.97)
	sb.border_color = Color(NeonTheme.CYAN, 0.55)
	sb.border_width_top = 2
	sb.set_content_margin_all(6)
	sb.content_margin_top = 0
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 10
	panel.add_theme_stylebox_override("panel", sb)
	panel.visible = false
	panel.add_child(cy)
	var code: MorpheasCode = host.get("code")
	var stack := code.get("_stack") as Control
	stack.add_child(panel)
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.anchor_top = float(host.get_meta("cy_top", 0.3))
	panel.offset_left = 0
	panel.offset_right = 0
	panel.offset_top = 0
	panel.offset_bottom = 0
	code.shown.connect(func(p):
		if cy.active:
			panel.move_to_front()   # (over a file's editor made after it)
			cy.open_file(p))
	return cy


## Cyclops on over `host`'s code (the panel shown, the outline folded away - its chapters do that -, the
## eye lit, the file shown read-only and its lesson read) or off (all as it was).
static func switch(host: Control, on: bool) -> Cyclops:
	var cy := of(host)
	var panel := cy.get_parent() as Control
	var code: MorpheasCode = host.get("code")
	var b := host.find_child("CyclopsButton", true, false) as Button
	if b:
		b.set_pressed_no_signal(on)
	var ob := code.get("_outline_box") as Control
	if on:
		panel.visible = true
		panel.move_to_front()
		if ob and not host.has_meta("cy_outline"):   # (folded now, in the frame the panel widens: one re-wrap of the code)
			host.set_meta("cy_outline", [ob.visible, code.get("_outline_auto")])
			if ob.visible:
				code.toggle_outline()
		cy.start(code.current)
	else:
		cy.stop()
		panel.visible = false
		if host.has_meta("cy_outline"):   # (the outline as it was - with the width as it was, nothing for the code to re-fit)
			var was: Variant = host.get_meta("cy_outline")
			host.remove_meta("cy_outline")
			if ob and was is Array and bool(was[0]) != ob.visible:
				code.toggle_outline()
			if was is Array:
				code.set("_outline_auto", bool(was[1]))
	return cy


## The file the host's viewport builds ("" - none, or a host without one).
func _gen_path() -> String:
	var a = m.get("adapter")
	return str((a as Dictionary).get("source", "")) if a is Dictionary else ""


func _btn(title: String, icon: String, keys: String, help: String, cb: Callable) -> Button:
	var b := UI.button("", cb, 14)
	b.focus_mode = FOCUS_NONE
	return EditorIcons.small(b, icon, EditorIcons.tip(title, keys, help))


func _build() -> void:
	add_theme_constant_override("separation", 4)
	size_flags_vertical = SIZE_EXPAND_FILL
	# The grip: its top edge, dragged - the panel taller or shorter over the code.
	var grip := Control.new()
	grip.name = "CyclopsGrip"
	grip.custom_minimum_size.y = 8
	grip.mouse_default_cursor_shape = CURSOR_VSIZE
	grip.tooltip_text = EditorIcons.tip("Cyclops's height", "", "Drag: more of the panel, or more of the code over it.")
	grip.draw.connect(func(): grip.draw_line(Vector2(grip.size.x / 2.0 - 30, 4), Vector2(grip.size.x / 2.0 + 30, 4), Color(NeonTheme.CYAN, 0.7), 3.0))
	grip.gui_input.connect(_grip_input)
	add_child(grip)
	var nav := HBoxContainer.new()
	nav.name = "CyclopsNav"
	nav.add_theme_constant_override("separation", 4)
	add_child(nav)
	var eye := TextureRect.new()
	eye.texture = EditorIcons.get_icon("eye")
	eye.custom_minimum_size = Vector2(24, 24)
	eye.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	eye.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	nav.add_child(eye)
	nav.add_child(_btn("From the start", "restart", "", "Back to the first step: the file at a glance.", func(): go(0)))
	nav.add_child(_btn("Back", "back", Keybinds.ref("cy_back"), "The step before.", back))
	_play_btn = _btn("Play", "play", Keybinds.ref("cy_play"), "Goes on by itself, step after step (each as long as it takes to read) - or pauses.", toggle_play)
	_play_btn.name = "CyclopsPlay"
	nav.add_child(_play_btn)
	nav.add_child(_btn("Next", "forward", Keybinds.ref("cy_next"), "The next step.", next))
	nav.add_child(_btn("Skip", "skip", Keybinds.ref("cy_skip"), "Past this block: a function, a loop, an if - the step after it.", skip))
	_chapters = EditorIcons.cat_drop("CyclopsChapters", EditorIcons.tip("Chapters", "", "The file's parts - its constants, its variables, each function and class: jump to one."), func(c): go(int(c)))
	_chapters.custom_minimum_size.x = 120
	_chapters.size_flags_horizontal = SIZE_EXPAND_FILL
	_chapters.size_flags_stretch_ratio = 0.8
	nav.add_child(_chapters)
	_step_lbl = UI.label("", 14, NeonTheme.TEXT_DIM)
	_step_lbl.name = "CyclopsStep"
	_step_lbl.custom_minimum_size.x = 90
	_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(_step_lbl)
	_bar = HSlider.new()
	_bar.name = "CyclopsProgress"
	_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_bar.size_flags_vertical = SIZE_SHRINK_CENTER
	_bar.min_value = 0
	_bar.step = 1
	_bar.focus_mode = FOCUS_NONE
	_bar.tooltip_text = EditorIcons.tip("Where you are", "", "The lesson's steps: drag to go anywhere in it.")
	_bar.value_changed.connect(func(v): if lesson != null and int(v) != i: go(int(v)))
	nav.add_child(_bar)
	var lock := TextureRect.new()
	lock.texture = EditorIcons.get_icon("lock")
	lock.custom_minimum_size = Vector2(22, 22)
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.mouse_filter = MOUSE_FILTER_STOP
	lock.tooltip_text = EditorIcons.tip("Read-only", "", "While Cyclops is on, the file can't be changed - try your changes in Your code.")
	nav.add_child(lock)
	var vp := m.get("view") != null   # (a host with a viewport: Morpheas)
	nav.add_child(_btn("Close Cyclops", "close", "", "Cyclops off: your changes dropped, the file editable again%s." % (", the viewport the file's" if vp else ""), func(): m.call("toggle_cyclops", false)))
	_time = ProgressBar.new()
	_time.name = "CyclopsTime"
	_time.show_percentage = false
	_time.custom_minimum_size.y = 4
	_time.max_value = 1.0
	_time.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_time)
	# The words and the picture over Your code.
	var vs := VSplitContainer.new()
	vs.name = "CyclopsSplit"
	vs.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(vs)
	var top := HSplitContainer.new()
	top.size_flags_vertical = SIZE_EXPAND_FILL
	top.size_flags_stretch_ratio = 4.0   # (the words and the picture: most of it; Your code under them)
	vs.add_child(top)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.custom_minimum_size.x = 200
	left.add_theme_constant_override("separation", 4)
	top.add_child(left)
	_title = UI.label("", 17, NeonTheme.HEAD)
	_title.name = "CyclopsTitle"
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	left.add_child(_title)
	_body = RichTextLabel.new()
	_body.name = "CyclopsWords"
	_body.bbcode_enabled = true
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	_body.selection_enabled = true
	_body.focus_mode = FOCUS_NONE
	_body.add_theme_font_override("normal_font", NeonTheme.body_font())
	_body.add_theme_font_override("mono_font", NeonTheme.code_font())
	_body.add_theme_font_override("bold_font", load(NeonTheme.BOLD_FONT))
	_body.add_theme_font_override("italics_font", NeonTheme.body_font())
	for k in ["normal_font_size", "mono_font_size", "bold_font_size", "italics_font_size"]:
		_body.add_theme_font_size_override(k, FS)
	_body.add_theme_color_override("default_color", NeonTheme.TEXT)
	left.add_child(_body)
	_graphic = CyMap.new()
	_graphic.name = "CyclopsPicture"
	_graphic.size_flags_horizontal = SIZE_EXPAND_FILL
	_graphic.size_flags_stretch_ratio = 1.9   # (the picture leads; the words are short)
	_graphic.go.connect(_on_go)
	_graphic.card_text = _card_words
	_graphic.custom_minimum_size = Vector2(240, 170)
	top.add_child(_graphic)
	var mine := VBoxContainer.new()
	mine.size_flags_vertical = SIZE_EXPAND_FILL
	mine.custom_minimum_size.y = 96
	mine.add_theme_constant_override("separation", 4)
	vs.add_child(mine)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	mine.add_child(head)
	var lbl := UI.label("Your code", 16, NeonTheme.HEAD)
	lbl.tooltip_text = EditorIcons.tip("Your code", "", "The step's line, yours to change (or add lines to): %s as you type.\nThe file itself stays as it is - this is a copy's." % ("the viewport builds it" if vp else "it's checked"))
	lbl.mouse_filter = MOUSE_FILTER_STOP
	head.add_child(lbl)
	_status = RichTextLabel.new()
	_status.name = "CyclopsResult"
	_status.bbcode_enabled = true
	_status.fit_content = true
	_status.scroll_active = false
	_status.focus_mode = FOCUS_NONE
	_status.size_flags_horizontal = SIZE_EXPAND_FILL
	_status.add_theme_font_override("normal_font", NeonTheme.body_font())
	_status.add_theme_font_override("mono_font", NeonTheme.code_font())
	_status.add_theme_font_size_override("normal_font_size", 14)
	_status.add_theme_font_size_override("mono_font_size", 14)
	_status.add_theme_color_override("default_color", NeonTheme.TEXT_DIM)
	head.add_child(_status)
	_reset_btn = _btn("Reset this line", "undo", "", "Your change to this line dropped: the file's own again.", reset_line)
	head.add_child(_reset_btn)
	_reset_all_btn = _btn("Reset all", "reload", "", "Every change of yours dropped%s." % (": the viewport builds the file as it is" if vp else ""), reset_all)
	head.add_child(_reset_all_btn)
	_snippet = CodeEdit.new()
	_snippet.name = "CyclopsYourCode"
	_snippet.size_flags_vertical = SIZE_EXPAND_FILL
	_snippet.add_theme_font_override("font", NeonTheme.code_font())
	_snippet.add_theme_font_size_override("font_size", FS)
	_snippet.syntax_highlighter = code.highlighter() if code else null
	_snippet.gutters_draw_line_numbers = true
	_snippet.indent_use_spaces = false
	_snippet.indent_automatic = true
	_snippet.auto_brace_completion_enabled = true
	_snippet.placeholder_text = "Next: a line to try"
	_snippet.add_theme_color_override("background_color", Color(0.04, 0.03, 0.02, 0.96))
	_snippet.add_theme_color_override("font_color", NeonTheme.TEXT)
	_snippet.add_theme_color_override("caret_color", NeonTheme.CYAN)
	_snippet.text_changed.connect(_on_snippet)
	mine.add_child(_snippet)
	_output = UI.label("", 14, NeonTheme.TEXT)
	_output.name = "CyclopsOutput"
	_output.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_output.visible = false
	mine.add_child(_output)
	_overlay = CyOverlay.new()
	_load_saved()


## The panel over the code (Cyclops's parent: a panel anchored in the code's area) - its top dragged.
func _grip_input(e: InputEvent) -> void:
	var panel := get_parent() as Control
	if panel == null or panel.get_parent() == null:
		return
	if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var h := (panel.get_parent() as Control).size.y
		if h > 100:
			panel.anchor_top = clampf(panel.anchor_top + e.relative.y / h, 0.12, 0.85)
			m.set_meta("cy_top", panel.anchor_top)
			if _overlay:
				_overlay.queue_redraw()


## How many of the code's lines show above the panel.
func _lines_above(c: CodeEdit) -> int:
	var panel := get_parent() as Control
	var frac := panel.anchor_top if panel else 1.0
	return maxi(int(c.size.y * frac / maxf(c.get_line_height(), 1.0)), 4)


# --- On and off ------------------------------------------------------------------------------------

## Cyclops on file `p` (the code panel's): every open file read-only, the lesson read on a worker.
func start(p: String) -> void:
	active = true
	_lock_all()
	if p == "":
		_title.text = "Open a script"
		_body.text = "Cyclops reads the file shown in the code editor: open one (the browser on the left) and its lesson starts."
	open_file(p)


func open_file(p: String) -> void:
	if p == "" or (p == path and lesson != null):
		return
	if path != "" and p != path:
		_drop_edits(false)
	path = p
	lesson = null
	if active:
		_lock_all()   # (a file opened while Cyclops is on: read-only like the rest)
	_title.text = "Reading %s..." % p.get_file()
	_body.text = ""
	_let_go()
	var src := code.text_of(p) if code and code.docs.has(p) else FileAccess.get_file_as_string(p)
	for o: Array in _orphans:   # (its lesson already on the way - closed and opened again: that one, not a new read)
		if o[1] == p and o[3] == src.hash():
			_orphans.erase(o)
			_task = o[0]
			_made = o[2]
			_task_path = p
			_task_hash = o[3]
			return
	var idx := m.get("index") as GdIndex
	var out: Array = []
	_made = out
	_task_path = p
	_task_hash = src.hash()
	_task = WorkerThreadPool.add_task(func(): out.append(CyLesson.make(p, src, idx)), false, "cyclops lesson")


## The lesson being read, not waited for: on its own till it's done (then dropped, or taken if its file comes back).
func _let_go() -> void:
	if _task >= 0:
		_orphans.append([_task, _task_path, _made, _task_hash])
		_task = -1
		_made = []


func stop() -> void:
	_tip_hide()
	active = false
	playing = false
	_let_go()   # (not waited for: a big file's lesson takes seconds - closing would freeze till then)
	_wait_task()
	_save_now()
	_drop_edits(true)
	_unlock_all()
	_unlight()
	if _overlay.get_parent():
		_overlay.get_parent().remove_child(_overlay)
	lesson = null
	path = ""


func _exit_tree() -> void:
	_wait_task()
	for o: Array in _orphans:   # (gone: every task waited for)
		WorkerThreadPool.wait_for_task_completion(int(o[0]))
	_orphans.clear()
	_unlight()
	if _overlay and is_instance_valid(_overlay) and not _overlay.is_inside_tree():
		_overlay.free()


func _wait_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _check != null:
		_check.wait()
		_check = null


## Every open file read-only (open_file calls it again for each file opened while Cyclops is on).
func _lock_all() -> void:
	code.set_meta("cy_locked", true)
	for p in code.docs:
		lock_edit((code.docs[p] as MorpheasCode.Doc).edit)


func lock_edit(c: CodeEdit) -> void:
	if c.editable:
		c.editable = false
		_locked.append(c)


func _unlock_all() -> void:
	if code.has_meta("cy_locked"):
		code.remove_meta("cy_locked")
	for c in _locked:
		if is_instance_valid(c):
			c.editable = true
	_locked.clear()


# --- The steps -------------------------------------------------------------------------------------

func go(k: int) -> void:
	if lesson == null:
		return
	_commit_snippet()
	i = clampi(k, 0, lesson.steps.size() - 1)
	_play_t = 0.0
	_show()
	_save_due = Time.get_ticks_msec() / 1000.0 + 1.0


func next() -> void:
	if lesson == null:
		return
	if i >= lesson.steps.size() - 1:
		set_playing(false)
		_say("[color=#8fe39a]The end of %s.[/color] From the start: the first button." % path.get_file())
		return
	go(i + 1)


func back() -> void:
	go(i - 1)


## Past the block: a header's block; inside one, the rest of it.
func skip() -> void:
	if lesson == null:
		return
	var s: Dictionary = lesson.steps[i]
	var be := int(s.get("block_end", -1))
	if be > i + 1:
		go(be)
	elif int(s.get("parent", -1)) >= 0:
		go(int(lesson.steps[int(s["parent"])].get("block_end", i + 1)))
	else:
		next()


func toggle_play() -> void:
	set_playing(not playing)


func set_playing(on: bool) -> void:
	playing = on and lesson != null
	_play_t = 0.0
	EditorIcons.small(_play_btn, "pause" if playing else "play", EditorIcons.tip("Pause" if playing else "Play", Keybinds.ref("cy_play"),
		"Stops here - Play goes on from this step." if playing else "Goes on by itself, step after step (each as long as it takes to read) - or pauses."))


## How long Play stays on the step shown: as long as it takes to read it.
func _duration() -> float:
	var words := _body.get_parsed_text().split(" ", false).size()
	return clampf(2.5 + words / READ_WPS, 4.0, 30.0)


func _show() -> void:
	var s: Dictionary = lesson.steps[i]
	var col: Color = CyExplain.KINDS.get(str(s.get("kind", "note")), Color.WHITE)
	_title.text = str(s.get("title", ""))
	_title.add_theme_color_override("font_color", col.lightened(0.15))
	var tris := _tris_of(i)
	_body.text = _words(s, tris)
	_body.scroll_to_line(0)
	_graphic.show_spec(s.get("graphic", {}), col, tris)
	_step_lbl.text = "%d / %d" % [i + 1, lesson.steps.size()]
	if int(s.get("pages", 0)) > 1:   # (the block's pages: dots, this one lit)
		_title.text += "   " + "".join(range(int(s["pages"])).map(func(k): return "●" if k == int(s.get("page_i", 0)) else "○"))
	_bar.max_value = lesson.steps.size() - 1
	_bar.set_value_no_signal(i)
	var ch := 0
	for k in lesson.chapters.size():
		if int(lesson.chapters[k]["step"]) <= i:
			ch = k
	if _chapters.item_count > ch:
		_chapters.select(ch)
	# The code: shown, spotlit, scrolled to.
	if code.current != path and code.docs.has(path):
		code.show_file(path)
	var c := code.edit()
	if c and code.current == path:
		_overlay.attach(c)
		_overlay.show_step(s, col)
		var l0 := int(s["line"]) - 1
		var vis := _lines_above(c)   # (the code that shows above Cyclops's panel)
		var first := c.get_first_visible_line()
		if bool(s.get("intro", false)):
			c.set_line_as_first_visible(0)
		elif l0 < first + 1 or l0 > first + vis - 4:   # (the block's start near the top)
			c.set_line_as_first_visible(maxi(l0 - 2, 0))
	# Your code: the step's line (or your change of it).
	_setting = true
	if bool(s.get("intro", false)):
		_snippet.text = ""
		_snippet.editable = false
	else:
		_snippet.editable = true
		_snippet.text = str(edits[int(s["line"])]["text"]) if edits.has(int(s["line"])) else _dedent(s)
	_setting = false
	_snippet.clear_undo_history()
	_reset_btn.disabled = not edits.has(int(s.get("line", -1)))
	_reset_all_btn.disabled = edits.is_empty()
	_light()


func _words(s: Dictionary, tris: int) -> String:
	var b := str(s.get("body", ""))
	if tris > 0:
		b += "\n\n[color=#73f2ff]In the build shown, %s made %s triangle%s[/color] - lit in the viewport." % ["this" if int(s.get("block_end", -1)) <= i + 1 else "its block", CyGraphic._thousands(tris), "" if tris == 1 else "s"]
	return b


## The step's text as typed in Your code: its first line's indent off every line.
func _dedent(s: Dictionary) -> String:
	var lead := str(s.get("lead", ""))
	var out: Array = []
	for l in str(s.get("text", "")).split("\n"):
		out.append(l.trim_prefix(lead) if lead != "" else l)
	return "\n".join(out)


## A box of the picture followed: {line} - this file's block there; {path, line} - that file (its lesson, at that
## block); {cls, fn} - another class's function (found through the game's index).
func _on_go(link: Dictionary) -> void:
	if lesson == null:
		return
	var p := str(link.get("path", path))
	var line := int(link.get("line", 0))
	if link.has("cls"):
		var idx := m.get("index") as GdIndex
		var d: Array = idx.definition(path, str(link["cls"]) + "." + str(link["fn"])) if idx else []
		if d.is_empty():
			_say("Can't find %s.%s in the game's code." % [str(link["cls"]), str(link["fn"])])
			return
		p = str(d[0])
		line = int(d[1])
	if p == path:
		set_playing(false)
		go(lesson.step_of_line(line))
		var c := code.edit()
		if c and line > 0:
			c.set_caret_line(line - 1)
		return
	m.set_meta("cy_jump", [p, line])
	code.open_file(p, line)   # (Cyclops follows: code.shown -> open_file -> its lesson, at that block)


## The words of a flow step clicked in the picture: its statement explained (CyExplain), plain text.
func _card_words(info: Dictionary) -> Array:
	var idx: Array = info.get("stmt", [])
	if lesson == null or idx.is_empty():
		return [str(info.get("title", "")), ""]
	var k := int(idx[0])
	var st: Dictionary = lesson.sts[k]
	var bi := int(lesson.steps[i].get("block", -1))
	var fn := {}
	if bi >= 0:
		var b: Dictionary = lesson.blocks[bi]
		var ps := {}
		for prm in (lesson.funcs.get(str(b["name"]), {}) as Dictionary).get("params", []):
			ps[str(prm["name"])] = str(prm.get("type", ""))
		fn = {"indent": int(b["indent"]), "name": str(b["name"]), "params": ps, "locals": {}}
	var ex := CyExplain.step(st, lesson, fn, "")
	var text := _plain(str(ex.get("body", "")))
	var inner := int(info.get("inner", 0))
	if inner > 0:
		text += "\n\n%d more line%s inside it (lines %d-%d)." % [inner, "" if inner == 1 else "s", int(st["line"]) + 1, int(lesson.sts[int(idx[-1])]["end"])]
	return [str(ex.get("title", info.get("title", ""))), text]


## BBCode made plain text (a card draws plain text).
static func _plain(b: String) -> String:
	var re := RegEx.create_from_string("\\[/?[a-z_]+(=[^\\]]*)?\\]")
	return re.sub(b, "", true).replace("[lb]", "[")


func _say(t: String) -> void:
	_status.text = t


func _process(delta: float) -> void:
	if not has_meta("cy_tips"):   # (the tooltips taken over - here, so a Cyclops made before them gets them too)
		set_meta("cy_tips", true)
		_hook_tips(self)
	_tip_tick(delta)
	for k in range(_orphans.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(int(_orphans[k][0])):
			WorkerThreadPool.wait_for_task_completion(int(_orphans[k][0]))
			_orphans.remove_at(k)
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if not _made.is_empty():
			_take(_made[0])
	if not active or lesson == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if playing:
		_play_t += delta
		var d := _duration()
		_time.value = clampf(_play_t / d, 0.0, 1.0)
		if _play_t >= d:
			next()
	elif _time.value != 0.0:
		_time.value = 0.0
	if _snip_due > 0.0 and now >= _snip_due:
		_snip_due = -1.0
		_commit_snippet()
	if _save_due > 0.0 and now >= _save_due:
		_save_due = -1.0
		_save_now()
	_poll_build()
	_poll_trace()


## The lesson read: shown where you left the file last.
func _take(L: CyLesson) -> void:
	if L.path != path:
		return
	lesson = L
	_chapters.clear()
	for c in L.chapters:
		_chapters.add_item(str(c["title"]), int(c["step"]))
	var at := resume_step(L, _saved.get(path, 0))
	if m.has_meta("cy_jump") and str(m.get_meta("cy_jump")[0]) == path:   # (a link followed here: its block)
		at = L.step_of_line(int(m.get_meta("cy_jump")[1]))
		m.remove_meta("cy_jump")
	i = clampi(at, 0, L.steps.size() - 1)
	_base_tris = int(m.get("view").stats().get("tris", -1)) if m.get("view") else -1
	_show()
	if at > 0:
		_say("Back where you left %s: step %d of %d." % [path.get_file(), i + 1, L.steps.size()])
	else:
		_say("")


# --- Your code ---------------------------------------------------------------------------------------

func _on_snippet() -> void:
	if _setting or lesson == null:
		return
	if playing:
		set_playing(false)   # (typing: it waits for you)
	_snip_due = Time.get_ticks_msec() / 1000.0 + SNIP_AFTER


## The step's text in Your code taken as a change (or, the same as the file's, the change dropped) - built.
func _commit_snippet() -> void:
	if lesson == null or i >= lesson.steps.size():
		return
	var s: Dictionary = lesson.steps[i]
	if bool(s.get("intro", false)):
		return
	var line := int(s["line"])
	var typed := _snippet.text
	var was: Variant = edits.get(line)
	if typed == _dedent(s):
		if was == null:
			return
		edits.erase(line)
	else:
		if was != null and str(was["text"]) == typed:
			return
		edits[line] = {"end": int(s["end"]), "lead": str(s.get("lead", "")), "text": typed}
	_snip_due = -1.0
	_reset_btn.disabled = not edits.has(line)
	_reset_all_btn.disabled = edits.is_empty()
	_push()


func reset_line() -> void:
	if lesson == null:
		return
	var s: Dictionary = lesson.steps[i]
	if edits.erase(int(s.get("line", -1))):
		_show()
		_push()


func reset_all() -> void:
	if edits.is_empty():
		return
	edits.clear()
	if lesson != null:
		_show()
	_push()


## The file with your changes: what the viewport builds while you have some.
func sandbox_src() -> String:
	if lesson == null:
		return ""
	var lines := lesson.src.split("\n")
	var keys := edits.keys()
	keys.sort()
	keys.reverse()
	for k in keys:
		var e: Dictionary = edits[k]
		var new_lines: Array = []
		for l in str(e["text"]).split("\n"):
			new_lines.append(str(e["lead"]) + l if l != "" else "")
		var head := Array(lines.slice(0, int(k) - 1))
		var tail := Array(lines.slice(int(e["end"])))
		lines = PackedStringArray(head + new_lines + tail)
	return "\n".join(lines)


## Your changes handed to Morpheas (its meta "cy_src": the build's source while it's set) and built.
func _push() -> void:
	var is_gen := path != "" and path == _gen_path()
	if edits.is_empty():
		m.remove_meta("cy_src")
		m.remove_meta("cy_path")
	else:
		m.set_meta("cy_src", sandbox_src())
		m.set_meta("cy_path", path)
	_output.visible = false
	if is_gen:
		m.call("request_build", 0.0)
		_await_build = true
		_say("Building %s..." % ("your version" if not edits.is_empty() else "the file as it is"))
	elif not edits.is_empty():
		_check = MorpheasCompile.start(path, sandbox_src())
		_say("Checking your code..." + (" (the viewport shows another file's build: it can't show this one)" if m.get("view") else ""))


func _drop_edits(rebuild: bool) -> void:
	var had := not edits.is_empty() or m.has_meta("cy_src")
	edits.clear()
	if m.has_meta("cy_src"):
		m.remove_meta("cy_src")
		m.remove_meta("cy_path")
	if had and rebuild and _gen_path() != "":
		m.call("request_build", 0.0)


## Where an error's line (of the copy) is: in your code (which line of it), or the file's own line.
func _where(err_line: int) -> String:
	var keys := edits.keys()
	keys.sort()
	var shift := 0
	for k in keys:
		var e: Dictionary = edits[k]
		var n_new := str(e["text"]).split("\n").size()
		var start := int(k) + shift
		if err_line >= start and err_line < start + n_new:
			var mine := lesson != null and int(lesson.steps[i].get("line", -1)) == int(k)
			return "your code's line %d%s" % [err_line - start + 1, "" if mine else " (your change at line %d)" % int(k)]
		if err_line < start:
			break
		shift += n_new - (int(e["end"]) - int(k) + 1)
	return "line %d of the file" % (err_line - shift)


func _poll_build() -> void:
	if _check != null and _check.done():
		_check.wait()
		var r := _check.result
		_check = null
		if bool(r.get("ok", false)):
			_say("[color=#8fe39a]Your code compiles.[/color]")
		else:
			var e: Array = r.get("errors", [[0, "doesn't compile"]])
			_say("[color=#ff7a70]It doesn't compile[/color] - %s: %s" % [_where(int(e[0][0])), CyExplain.esc(str(e[0][1]))])
	if not _await_build or int(m.get("_task")) >= 0 or bool(m.get("_want")):
		return
	_await_build = false
	var last: Dictionary = m.get("last")
	if bool(last.get("ok", false)):
		var tris := int(m.get("view").stats().get("tris", -1))
		if edits.is_empty():
			_say("The file as it is - built (%s triangles)." % CyGraphic._thousands(tris))
		else:
			_say("[color=#8fe39a]Your version built[/color]: %s triangles%s, in %d ms. The file is unchanged." % [CyGraphic._thousands(tris),
				(" (the file's own: %s)" % CyGraphic._thousands(_base_tris)) if _base_tris > 0 and _base_tris != tris else "", int(last.get("build_ms", 0.0))])
	else:
		var e: Array = last.get("errors", [[0, "it failed"]])
		var ln := int(e[0][0])
		_say("[color=#ff7a70]%s[/color] - %s: %s. The viewport keeps the last build that worked." % ["It doesn't compile" if ln > 0 else "It failed", _where(ln) if ln > 0 else "while building", CyExplain.esc(str(e[0][1]))])


## (Morpheas's output, as it comes) Your code's prints - the last few - under it.
func output(said: Array) -> void:
	if not active or edits.is_empty():
		return
	var lines: Array = []
	for o in said:
		if str(o[0]) == "print":
			lines.append(str(o[1]).left(160))
	if lines.is_empty():
		return
	var shown := (_output.text.split("\n", false) as Array) if _output.visible else []
	shown.append_array(lines)
	_output.text = "\n".join(shown.slice(maxi(shown.size() - 4, 0)))
	_output.visible = true


# --- What a line made: the trace, lit in the viewport ---------------------------------------------------

## A trace build of what the viewport shows (once a source), for the triangles each line made.
func _poll_trace() -> void:
	if path == "" or path != _gen_path():
		return
	var src: String = m.call("build_src", path)
	var tr: Dictionary = m.get("_trace")
	if str(tr.get("src", "")) == src:
		if _trace_src != src:
			_trace_src = src
			_line_tris = _per_line(tr)
			_graphic.set_tris(_tris_of(i))
			_body.text = _words(lesson.steps[i], _tris_of(i))
			_light()
		return
	if int(m.get("_task")) >= 0 or bool(m.get("_want")) or _trace_asked == str(src.hash()) or MorpheasDebug.active:
		return
	_trace_asked = str(src.hash())
	m.set("_pending_jump", {"trace": true, "cyclops": true})
	m.call("request_build", 0.0)


## The triangles each line made: {line: triangles} - every builder's growth, by the line it grew on.
static func _per_line(tr: Dictionary) -> Dictionary:
	var out := {}
	var prev := {}
	for r in tr.get("records", []):
		var b = r[0]
		var n := int(r[1])
		var p := int(prev.get(b, 0))
		if n > p:
			out[int(r[2])] = int(out.get(int(r[2]), 0)) + n - p
		prev[b] = maxi(p, n)
	return out


func _tris_of(k: int) -> int:
	if lesson == null or _line_tris.is_empty() or bool(lesson.steps[k].get("intro", false)):
		return -1
	var ls := lesson.lines_of(k)
	var n := 0
	for l in _line_tris:
		if int(l) >= int(ls[0]) and int(l) <= int(ls[1]):
			n += int(_line_tris[l])
	return n


## The triangles the step's lines made, lit in the viewport (over the parts they're in).
func _light() -> void:
	_unlight()
	var view = m.get("view")
	if view == null or _line_tris.is_empty() or lesson == null or bool(lesson.steps[i].get("intro", false)):
		return
	var tr: Dictionary = m.get("_trace")
	var ls := lesson.lines_of(i)
	var recs: Array = tr.get("records", [])
	var st: Array = tr.get("surfaces", [])
	# Each builder's surface: the one whose triangles its count ended at.
	var last := {}
	for r in recs:
		last[r[0]] = maxi(int(last.get(r[0], 0)), int(r[1]))
	var surf := {}
	for b in last:
		var best := -1
		var gap := INF
		for si in st.size():
			var g := absf(float(st[si]) - float(last[b]))
			if g < gap:
				gap = g
				best = si
		if best >= 0 and gap <= 0.5:
			surf[b] = best
	var ranges: Array = []   # [surface, from, to]
	var prev := {}
	for r in recs:
		var b = r[0]
		var n := int(r[1])
		var p := int(prev.get(b, 0))
		if n > p and int(r[2]) >= int(ls[0]) and int(r[2]) <= int(ls[1]) and surf.has(b):
			ranges.append([int(surf[b]), p, n])
		prev[b] = maxi(p, n)
	if ranges.is_empty():
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for part in view.parts:
		var node: Node3D = part["node"]
		if not is_instance_valid(node) or not node.is_visible_in_tree():
			continue
		var tm: TriangleMesh = part.get("tm")
		if tm == null:
			continue
		var faces: PackedVector3Array
		var off := int(part["tri_offset"])
		var nt := int(part["tris"])
		var xf := node.global_transform
		for rg in ranges:
			if int(rg[0]) != int(part["surface"]):
				continue
			var a := maxi(int(rg[1]), off)
			var b := mini(int(rg[2]), off + nt)
			if b <= a:
				continue
			if faces.is_empty():
				faces = tm.get_faces()
			for f in range((a - off) * 3, mini((b - off) * 3, faces.size())):
				tool.add_vertex(xf * faces[f])
				count += 1
			if count > 600000:
				break
	if count < 3:
		return
	_hl = MeshInstance3D.new()
	_hl.name = "CyclopsLit"
	_hl.mesh = tool.commit()
	_hl.material_override = MorpheasView.studio_materials()[1]
	_hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(view.vp as Node).add_child(_hl)


func _unlight() -> void:
	if _hl and is_instance_valid(_hl):
		_hl.queue_free()
	_hl = null


# --- Where you were ------------------------------------------------------------------------------------

## Where to resume a lesson: the saved statement's step (the one with its text nearest its old line - the file
## may have changed since), else the step with the saved line, else the saved step's number.
static func resume_step(L: CyLesson, saved: Variant) -> int:
	if not saved is Dictionary:
		return int(saved) if (saved is int or saved is float) else 0   # (an old save: the step's number)
	var d: Dictionary = saved
	var id := str(d.get("id", ""))
	if id != "":   # (the block, by its id - and the same page of it)
		for j in L.steps.size():
			if str(L.steps[j].get("id", "")) == id and int(L.steps[j].get("page_i", 0)) == int(d.get("page", 0)):
				return j
		for j in L.steps.size():
			if str(L.steps[j].get("id", "")) == id:
				return j
	var text := str(d.get("text", ""))
	var line := int(d.get("line", 0))
	var best := -1
	for j in L.steps.size():
		var st: Dictionary = L.steps[j]
		if text != "" and str(st.get("text", "")).strip_edges() == text and not bool(st.get("intro", false)):
			if best < 0 or absi(int(st["line"]) - line) < absi(int(L.steps[best]["line"]) - line):
				best = j
	if best >= 0:
		return best
	if line > 0:
		var k := L.step_of_line(line)
		if k >= 0:
			return k
	return int(d.get("step", 0))


func _load_saved() -> void:
	if FileAccess.file_exists(SAVE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if d is Dictionary:
			_saved = d


func _save_now() -> void:
	if lesson == null or path == "":
		return
	# (the step's statement and line too: the file edited since, the same statement is found again)
	var st: Dictionary = lesson.steps[i]
	_saved[path] = {"step": i, "id": str(st.get("id", "")), "page": int(st.get("page_i", 0)), "line": int(st.get("line", 0)), "text": str(st.get("text", "")).split("\n")[0].strip_edges()}
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_saved))


## (Morpheas's keys, while Cyclops is on) Alt+Right / Left / Down, Alt+P: true if taken.
func key(k: InputEventKey) -> bool:
	if not active:
		return false
	if Keybinds.pressed_repeat(k, "cy_next"):   # (Keybinds' actions - Settings > Controls)
		next()
	elif Keybinds.pressed_repeat(k, "cy_back"):
		back()
	elif Keybinds.pressed_repeat(k, "cy_skip"):
		skip()
	elif Keybinds.pressed(k, "cy_play"):
		toggle_play()
	else:
		return false
	return true


# --- Tooltips in empty space ------------------------------------------------------------------------------

## Cyclops's controls' tooltips shown by Cyclops itself (not the engine's, which pop up wherever the mouse is):
## the same look and words, placed where nothing is - beside short lines of the code above, under Your code's
## lines, under the words - the nearest such space to the control.
func _hook_tips(n: Node) -> void:
	if n is Control and not n.has_meta("cy_tip_hooked") and n != _tip:
		var c := n as Control
		c.set_meta("cy_tip_hooked", true)
		c.mouse_entered.connect(func(): _tip_enter(c))
		c.mouse_exited.connect(func(): if _tip_on == c: _tip_hide())
		_take_tip(c)
	for ch in n.get_children():
		_hook_tips(ch)


## The control's tooltip moved to its meta "cy_tip" (the engine's would pop up otherwise) - set again later
## (the play button's, as it turns to pause), it's taken again.
func _take_tip(c: Control) -> void:
	if c.tooltip_text != "":
		c.set_meta("cy_tip", c.tooltip_text)
		c.tooltip_text = ""


func _tip_enter(c: Control) -> void:
	_take_tip(c)
	if str(c.get_meta("cy_tip", "")) == "":
		return
	_tip_hide()
	_tip_on = c
	_tip_t = 0.0


func _tip_hide() -> void:
	_tip_on = null
	_tip_t = -1.0
	if _tip:
		_tip.visible = false


func _tip_tick(delta: float) -> void:
	if _tip_t < 0.0:
		return
	if _tip_on == null or not is_instance_valid(_tip_on) or not _tip_on.is_visible_in_tree() \
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_tip_hide()
		return
	var was := _tip_t
	_tip_t += delta
	var delay := float(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec", 0.5))
	if was < delay and _tip_t >= delay:
		_tip_show(_tip_on)


## The tooltip shown for `c` in the nearest empty space that fits it.
func _tip_show(c: Control) -> void:
	_take_tip(c)
	var text := str(c.get_meta("cy_tip", ""))
	if text == "" or m == null:
		return
	if _tip == null or not is_instance_valid(_tip):
		_tip = Panel.new()
		_tip.name = "CyclopsTip"
		_tip.top_level = true
		_tip.z_index = 100
		_tip.mouse_filter = MOUSE_FILTER_IGNORE
		_tip.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "TooltipPanel"))
		_tip_lbl = Label.new()
		_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_tip_lbl.add_theme_font_size_override("font_size", 14)
		_tip_lbl.add_theme_color_override("font_color", get_theme_color("font_color", "TooltipLabel"))
		_tip_lbl.mouse_filter = MOUSE_FILTER_IGNORE
		_tip.add_child(_tip_lbl)
		m.add_child(_tip)
	_tip_lbl.text = text
	var sb := _tip.get_theme_stylebox("panel")
	var pad := sb.get_minimum_size() if sb else Vector2(10, 10)
	var font := _tip_lbl.get_theme_font("font")
	var lines := text.split("\n")
	var natural := 0.0
	for l in lines:
		natural = maxf(natural, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	var w := minf(natural + 4.0, 460.0)
	var spots := _tip_spots()
	var at := c.get_global_rect().get_center()
	var best := Rect2()
	var best_d := INF
	for tw in [w, minf(w, 340.0), minf(w, 260.0)]:
		var th := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, tw, 14).y + pad.y + 8.0
		var sz := Vector2(tw + pad.x, th)
		for r: Rect2 in spots:
			if r.size.x < sz.x or r.size.y < sz.y:
				continue
			# Within the spot, the corner nearest the control.
			var p := Vector2(clampf(at.x - sz.x / 2.0, r.position.x, r.end.x - sz.x), clampf(at.y - sz.y / 2.0, r.position.y, r.end.y - sz.y))
			var d := (p + sz / 2.0).distance_to(at)
			if d < best_d:
				best_d = d
				best = Rect2(p, sz)
		if best_d < INF:
			break
	if best_d == INF:   # (no empty space big enough: under the control, kept on the screen)
		var th := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, 14).y + pad.y + 8.0
		var cr := c.get_global_rect()
		var vr := get_viewport_rect()
		best = Rect2(Vector2(clampf(cr.position.x, 0, vr.size.x - w - pad.x), cr.end.y + 4), Vector2(w + pad.x, th))
		if best.end.y > vr.size.y:
			best.position.y = cr.position.y - th - 4
	# (laid out by hand - a wrapping label in a container measures itself tall before it has a width)
	_tip.size = best.size
	_tip.global_position = best.position
	var ml := sb.get_margin(SIDE_LEFT) if sb else 5.0
	var mt := sb.get_margin(SIDE_TOP) if sb else 5.0
	_tip_lbl.position = Vector2(ml, mt)
	_tip_lbl.size = best.size - pad
	_tip.visible = true


## The empty spaces Cyclops can put a tooltip in (global rects): the code above the panel (its rows right of
## their text, stacked), Your code below its lines, the words below their text.
func _tip_spots() -> Array:
	var out: Array = []
	var gap := 6.0
	# Your code: under its lines.
	if _snippet and _snippet.is_visible_in_tree():
		var r := _snippet.get_global_rect()
		var used := _snippet.get_line_height() * (_snippet.get_line_count() + _snippet_wraps()) + 8.0
		out.append(Rect2(r.position.x + gap, r.position.y + used, r.size.x - 2 * gap - 14, r.size.y - used - gap))
	# The words: under their text.
	if _body and _body.is_visible_in_tree():
		var r := _body.get_global_rect()
		var used := float(_body.get_content_height()) + 6.0
		out.append(Rect2(r.position.x, r.position.y + used, r.size.x - 14, r.size.y - used - gap))
	# The code above the panel: runs of rows, each run's free part right of its longest text.
	var c: CodeEdit = code.edit() if code else null
	var panel := get_parent() as Control
	if c and c.is_visible_in_tree() and panel:
		var top := panel.get_global_rect().position.y
		var cr := c.get_global_rect()
		var right := cr.end.x - 18.0 - (float(c.minimap_width) if c.minimap_draw else 0.0)
		var lh := float(c.get_line_height())
		# (not over the step's lines, nor the labels under them - three rows of them at most)
		var busy := Vector2(INF, -INF)
		if lesson and i < lesson.steps.size() and not bool(lesson.steps[i].get("intro", false)):
			var l0 := int(lesson.steps[i]["line"]) - 1
			var l1 := int(lesson.steps[i]["end"]) - 1
			var y0 := cr.position.y + float(c.get_rect_at_line_column(l0, 0).position.y)
			var y1 := cr.position.y + float(c.get_rect_at_line_column(l1, 0).position.y) + lh * (c.get_line_wrap_count(l1) + 1)
			busy = Vector2(y0 - 4.0, y1 + 3 * 28.0 + 8.0)
		var rows: Array = []   # [top y, text end x] (global), top to bottom
		var x_text := cr.position.x + float(c.get_total_gutter_width())
		for ln in range(c.get_first_visible_line(), c.get_last_full_visible_line() + 1):
			var wrapped := c.get_line_wrapped_text(ln)
			var col := 0
			for wi in wrapped.size():
				col += wrapped[wi].length()
				# (the row's last character: its right edge - the column after it is the next row's first)
				var rr := c.get_rect_at_line_column(ln, clampi(col - 1, 0, maxi(c.get_line(ln).length() - 1, 0)))
				if rr.position.y < 0:
					continue
				var y := cr.position.y + float(rr.position.y)
				if y + lh > top or (y + lh > busy.x and y < busy.y):
					rows.append(null)   # (a break in the runs)
					continue
				var end := cr.position.x + float(rr.end.x) + 16.0 if wrapped[wi].strip_edges() != "" else x_text
				rows.append([y, end])
		# Every run ending at each row (bottom-up): the spot as wide as the run's longest text leaves.
		for b in range(rows.size() - 1, -1, -1):
			if rows[b] == null:
				continue
			var x0 := 0.0
			for a in range(b, -1, -1):
				if rows[a] == null:
					break
				x0 = maxf(x0, float(rows[a][1]))
				var h := float(rows[b][0]) + lh - float(rows[a][0])
				if right - x0 < 200.0:
					break
				if h >= 40.0:
					out.append(Rect2(x0, float(rows[a][0]) + 2.0, right - x0, h - 4.0))
	return out.filter(func(r: Rect2): return r.size.x > 120.0 and r.size.y > 30.0)


## How many extra rows Your code's wrapped lines take.
func _snippet_wraps() -> int:
	var n := 0
	for ln in _snippet.get_line_count():
		n += _snippet.get_line_wrap_count(ln)
	return n
