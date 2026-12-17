extends CanvasLayer
## The loading screen when the game starts (over the title, its first showing of a run - main_menu): the in-game
## pictures and tips (load_backdrop.gd) behind one bar - every bar of the title's background work merged (TitleWork.jobs:
## the pictures, the game's scenes, the characters made, the models and scripts, the 3D drawn once for its shaders, Talos),
## each kind an equal share, a kind done counting whole; the bar never goes back. The line under it: what's at work now.
## Since 2026-12-17 it lifts AT ONCE - the title's first frames drawn under it (LIFT) - and the warm-up carries on behind
## the menu, its bars in the title's lower-left corner (the user: the menu answering as soon as the title shows; before,
## it waited for all the warm-up - ~11 s more). A game started before the warm-up's through waits for the rest under its
## own loading screen (Cosmos._build: CosmosWarm.loads_done).
## Keys and clicks stop here meanwhile.

const MAX_WAIT := 180.0   # s at the most
const QUIET := 1.0        # s with nothing at work before it lifts
const MIN_SHOW := 2.0     # s at the least (no flash) - (the old wait for the warm-up; unused since LIFT)
const LIFT := 0.35        # s: the title's first frames drawn under it, then it lifts

var work: Node            # the title's TitleWork (its jobs())
var _seen := {}           # job key -> its last fraction done
var _shown := 0.0
var _t := 0.0
var _quiet := 0.0
var _bar: ProgressBar
var _stage: Label
var _root: Control
var _closing := false


func _ready() -> void:
	layer = 127
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(NeonTheme.BG, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	var bd: Control = load("res://scripts/ui/load_backdrop.gd").new()
	bd.name = "Backdrop"
	_root.add_child(bd)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 18)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	var head := Label.new()
	head.text = "SPACE ATRAPOS"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 40)
	head.add_theme_color_override("font_color", NeonTheme.CYAN)
	box.add_child(head)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(620, 22)
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var back := NeonBox.new()
	back.bg_color = Color(NeonTheme.BG, 0.9)
	back.border_color = NeonTheme.HEAD
	var fill := NeonBox.new()
	fill.bg_color = NeonTheme.CYAN
	fill.border_color = NeonTheme.PINK
	fill.light = 0.5
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_bar)
	_stage = Label.new()
	_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_theme_font_size_override("font_size", 22)
	_stage.add_theme_color_override("font_color", Color(NeonTheme.HEAD, 0.85))
	_stage.text = "Starting"
	box.add_child(_stage)


func _input(event: InputEvent) -> void:
	if not _closing and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()   # (the title waits under it)


func _process(delta: float) -> void:
	if _closing:
		return
	_t += delta
	var jobs: Array = work.jobs() if work != null and is_instance_valid(work) and work.has_method("jobs") else []
	jobs = jobs.filter(func(j): return str(j[0]) != "talos")   # (Talos - the editor - goes on loading behind the title: a game needs none of it)
	var now := {}
	for j: Array in jobs:
		var total := float(j[3])
		now[j[0]] = clampf(float(j[2]) / total, 0.0, 1.0) if total > 0.0 else 0.0
	for k in _seen.keys():
		if not now.has(k):
			_seen[k] = 1.0   # (done)
	for k in now:
		_seen[k] = maxf(float(_seen.get(k, 0.0)), float(now[k]))
	var share := 0.0
	for k in _seen:
		share += float(_seen[k])
	var target := share / float(_seen.size()) if not _seen.is_empty() else 0.0
	if jobs.is_empty():
		_quiet += delta
		target = maxf(target, minf(1.0, _quiet / QUIET))
		_stage.text = "Ready"
	else:
		_quiet = 0.0
		var j: Array = jobs[0]
		_stage.text = "%s  ·  %d / %d" % [j[1], int(j[2]), int(j[3])] if int(j[3]) > 0 and str(j[0]) != "talos" else str(j[1])
	_shown = maxf(_shown, move_toward(_shown, target, delta * 1.5))
	_bar.value = _shown
	if _t >= LIFT or _t >= MAX_WAIT:
		_closing = true
		_bar.value = 1.0
		var tw := create_tween()
		tw.tween_property(_root, "modulate:a", 0.0, 0.3)
		tw.tween_callback(queue_free)
