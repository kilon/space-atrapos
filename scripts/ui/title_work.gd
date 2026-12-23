class_name TitleWork
extends VBoxContainer
## The title screen's lower-left corner: what's being loaded or made in the background, a bar for each - the
## pictures (ProcArt), the game's scenes, the characters (made by code - Characters), the models and scripts a game needs (CosmosWarm's loads), the 3D drawn once
## for its shaders (CosmosWarm: what it's on now), Talos's code and the Archive's 3D examples (DocWarm). Read ten times a second; gone when nothing is.

const HZ := 10.0
const CHARACTERS := preload("res://scripts/world/models/android/characters.gd")   # (the characters being made: Stage3D.warm)
const LATE := preload("res://scripts/core/late.gd")   # (the world's classes, by name when needed: late.gd)
const WIDTH := 380.0
const TALOS := ["res://scenes/editor/editor.tscn"]   # (+ TalosNav.SCENES["morpheas"], read when asked)

var _t := 0.0
var _rows := {}   # key -> [row, label, bar]
var _talos_seen := {}   # path -> true once it was asked for (no bar for one never asked)


func _ready() -> void:
	name = "TitleWork"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = 24.0
	offset_bottom = -20.0
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 8)
	_poll()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0 / HZ
	_poll()


## What's at work now: [key, text, done, total] each (total 0: a bar that moves without a count).
func jobs() -> Array:
	var out: Array = []
	var pa := get_node_or_null("/root/ProcArt")
	if pa != null:
		if not pa.ready_done:
			var c: Vector2i = pa.counts()
			out.append(["art", "Loading pictures", c.x, c.y])
		if not pa.scenes_done:
			var q: Array = pa.get("_scene_queue")
			var n: int = pa.scenes_total
			out.append(["scenes", "Loading the game's scenes", n - q.size(), n])
	var cp: Vector2i = CHARACTERS.progress
	if cp.y > 0 and cp.x < cp.y:
		out.append(["characters", "Making the characters", cp.x, cp.y])
	var cw := LATE.loaded("CosmosWarm")
	if LATE.busy():
		out.append(["code", "Loading the world's code", 0, 0])
	if cw != null and cw.done:
		var lc: Vector2i = cw.loads_count()
		if lc.x < lc.y:
			out.append(["loads", "Loading models and scripts", lc.x, lc.y])
	var w: Variant = cw.current if cw != null else null
	if is_instance_valid(w):
		var p: Dictionary = w.progress()
		if int(p.total) > 0:
			out.append(["warm", "Preparing 3D: %s" % p.now if str(p.now) != "" else "Preparing 3D", int(p.done), int(p.total)])
	if Engine.has_meta("pirate_camp_warm_job"):
		var pc: Vector2i = load("res://scripts/world/looks/pirate_camp_look.gd").call("warm_progress")
		if pc.y > 0:
			out.append(["camps", "Building the pirate camps", pc.x, pc.y])
	var dw := get_node_or_null("/root/DocWarm")   # (the Archive's 3D examples, built once and kept - DocWarm)
	if dw != null and dw.has_method("busy") and dw.call("busy"):
		var dp: Vector2i = dw.call("progress")
		out.append(["docs", "Building the Archive's examples", dp.x, dp.y])
	var paths: Array = TALOS.duplicate()
	paths.append(TalosNav.SCENES.get("morpheas", ""))
	var t_in := 0
	var t_all := 0
	var t_bits := 0.0
	for path: String in paths:
		if path == "":
			continue
		var pr: Array = []
		var st := ResourceLoader.load_threaded_get_status(path, pr)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_talos_seen[path] = true
		if not _talos_seen.has(path):
			continue
		t_all += 1
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			t_bits += float(pr[0]) if not pr.is_empty() else 0.0
		else:
			t_in += 1
			t_bits += 1.0
	if t_all > 0 and t_in < t_all:
		out.append(["talos", "Loading Talos", int(round(t_bits * 100.0)), t_all * 100])
	return out


func _poll() -> void:
	var now := jobs()
	var keep := {}
	for j: Array in now:
		keep[j[0]] = true
		var r: Array = _rows.get(j[0], [])
		if r.is_empty():
			r = _row()
			_rows[j[0]] = r
		var lab: Label = r[1]
		var bar: ProgressBar = r[2]
		var total: int = j[3]
		if j[0] == "talos":   # (its count is in hundredths: a percentage)
			lab.text = "%s  ·  %d%%" % [j[1], int(100.0 * j[2] / maxi(total, 1))]
		else:
			lab.text = "%s  ·  %d / %d" % [j[1], j[2], total]
		bar.max_value = maxi(total, 1)
		bar.value = j[2]
	for k in _rows.keys():
		if not keep.has(k):
			(_rows[k][0] as Node).queue_free()
			_rows.erase(k)
	visible = not now.is_empty()


func _row() -> Array:
	var plate := PanelContainer.new()   # (a dark plate: read over the title's bright grid)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := NeonTheme.box(Color(NeonTheme.CYAN, 0.35), NeonTheme.BG, 1, 4, 6)
	st.set_content_margin_all(8)
	plate.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 3)
	plate.add_child(v)
	var lab := UI.label("", 15, NeonTheme.TEXT_DIM)
	lab.clip_text = true
	lab.custom_minimum_size.x = WIDTH
	v.add_child(lab)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(WIDTH, 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	add_child(plate)
	return [plate, lab, bar]
