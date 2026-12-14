extends RefCounted
## Where an ECurve object or layer was made in the code (for Morpheas's Code pane: selecting an object or a layer selects
## the code that made it). While `on` (Morpheas's Code pane open - only then: off, nothing is recorded and the game pays
## nothing), ECO.make and ECM.layer stamp their dictionary's "src": the script frames that called them, innermost first -
## [[path, line]...], the ECurve core's own frames left out (and a Morpheas trial copy's "::morpheas" dropped from its
## path: its lines are the file's). "src" is never saved (ec_io writes known keys) nor hashed (ECO.canonical).
## No class name: ec_object.gd / ec_model.gd preload it.

const CORE := "res://scripts/world/ecurve/"
const DEPTH := 32   # (deep enough for a ship: its recorder, its kit, the hull functions, the look)

## Recording (set on the main thread; the builds' workers only read it).
static var on := false


## `d` (an ECO or an ECL being made) stamped with where the code made it.
static func stamp(d: Dictionary) -> void:
	var out: Array = []
	for bt: ScriptBacktrace in Engine.capture_script_backtraces():
		if bt.get_language_name() != "GDScript":
			continue
		for i in bt.get_frame_count():
			var f := bt.get_frame_file(i)
			if f.begins_with(CORE) or f == "":
				continue
			out.append([f.replace("::morpheas", ""), bt.get_frame_line(i)])
			if out.size() >= DEPTH:
				break
	if not out.is_empty():
		d["src"] = out


## The frame of `src` to show for file `prefer`: its innermost frame in that file, else the innermost. [] when none.
static func pick(src: Variant, prefer := "") -> Array:
	if not src is Array or (src as Array).is_empty():
		return []
	for f: Array in src:
		if str(f[0]) == prefer:
			return f
	return src[0]
