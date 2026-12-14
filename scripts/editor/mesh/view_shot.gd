extends RefCounted
## Morpheas's viewport screenshot (Ctrl+F12, the right-click menu's View row): the view's 3D picture - the model as the
## view draws it now (its shading, object views, wireframes), without the 2D overlays (Edit mode's cage, the toolbar) -
## saved as a PNG in user://screenshots/, its full path said in the status line. Loaded by path (no class_name).

const DIR := "user://screenshots"


## Takes the shot: the saved file's path ("" when there's no view to take).
static func take(ed: Node) -> String:
	var img := grab(ed)
	if img == null:
		if ed != null and ed.has_method("_say"):
			ed.call("_say", "No view to take a screenshot of.")
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var path := next_path()
	var err := img.save_png(path)
	var full := ProjectSettings.globalize_path(path)
	if ed != null and ed.has_method("_say"):
		ed.call("_say", ("Screenshot saved: %s" % full) if err == OK else "The screenshot couldn't be saved (%s)." % error_string(err))
	return path if err == OK else ""


## The view's picture now, or null.
static func grab(ed: Node) -> Image:
	if ed == null or not is_instance_valid(ed) or DisplayServer.get_name() == "headless":   # (no pictures drawn headless)
		return null
	var view: Variant = ed.get("view")
	if not view is Object or view == null:
		return null
	var sv: Variant = (view as Object).get("sv")
	if not sv is SubViewport:
		return null
	var tex := (sv as SubViewport).get_texture()
	var img: Image = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		return null
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGBA8)
	return img


## A new file name for the next shot: morpheas_<date>_<time>[_n].png (never over an older one).
static func next_path() -> String:
	var t := Time.get_datetime_dict_from_system()
	var base := "%s/morpheas_%04d-%02d-%02d_%02d-%02d-%02d" % [DIR, t.year, t.month, t.day, t.hour, t.minute, t.second]
	var path := base + ".png"
	var n := 2
	while FileAccess.file_exists(path):
		path = "%s_%d.png" % [base, n]
		n += 1
	return path
