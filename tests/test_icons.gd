extends TestCase
## The icons as one family: every editor / menu icon painted by the one painter at DENSITY pixels a
## point (sharp on a 4K screen) yet laid out at its size in points; a changed drawing gets a new
## cached file; and Cyclops's eye - the one icon left as it was - still painted by the old painter.


func _alpha_pixels(img: Image) -> int:
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.1:
				n += 1
	return n


func test_every_editor_icon_paints_sharp() -> void:
	var bad := []
	for nm in EditorIcons.NAMES:
		var t := EditorIcons.get_icon(nm)
		if t == null:
			bad.append("%s: none" % nm)
			continue
		if t.get_size() != Vector2(20, 20):
			bad.append("%s: %s points" % [nm, t.get_size()])
			continue
		var img := t.get_image()
		var want := 20 if nm == EditorIcons.CYCLOPS_EYE else 20 * Icons.DENSITY
		if img.get_width() != want:
			bad.append("%s: %d pixels wide, not %d" % [nm, img.get_width(), want])
		elif _alpha_pixels(img) < want:
			bad.append("%s: (nearly) empty" % nm)
	check(bad.is_empty(), "every editor icon: 20 points, painted at %d px a point, not empty (%s)" % [Icons.DENSITY, ", ".join(bad)])


func test_curve_icons_paint() -> void:
	var bad := []
	for nm in load("res://scripts/editor/mesh/curve_icons.gd").NAMES:
		var t := EditorIcons.get_icon(nm)
		if t == null or t.get_size() != Vector2(20, 20):
			bad.append(nm)
	check(bad.is_empty(), "every curve tool icon paints at 20 points (%s)" % ", ".join(bad))


func test_changed_drawing_new_cache_file() -> void:
	var a := [{"pts": Icons.poly([[2, 2], [18, 2], [18, 18]]), "fill": Color.WHITE}]
	var b := [{"pts": Icons.poly([[2, 2], [18, 2], [18, 17]]), "fill": Color.WHITE}]
	check(Icons._key(20, 20, a, 2) != Icons._key(20, 20, b, 2), "a changed drawing is a new file")
	check(Icons._key(20, 20, a, 2) != Icons._key(20, 20, a, 1), "so is another density")
	check(Icons._key(20, 20, a, 2).contains("/%d_" % Icons.VERSION), "and the painter's version is in the name")


func test_cyclops_eye_kept() -> void:
	var layers := EditorIcons.layers_of(EditorIcons.CYCLOPS_EYE)
	check(not layers.is_empty(), "Cyclops's eye is still drawn")
	var img := EditorIcons.get_icon(EditorIcons.CYCLOPS_EYE).get_image()
	var old := Icons._paint_v1(20, 20, layers)
	var same := img.get_size() == old.get_size()
	if same:
		for y in 20:
			for x in 20:
				if not img.get_pixel(x, y).is_equal_approx(old.get_pixel(x, y)):
					same = false
	check(same, "Cyclops's eye: the old painter's picture, pixel for pixel")
	check(EditorIcons.get_icon("visible") != null, "the other eyes (shown / look at it) have their own icon")


func test_map_and_compass_marks() -> void:
	for kind in CompassIcons.KINDS:
		check(CompassIcons.index(kind) >= 0, "the compass has a mark for %s" % kind)
	for kind in CompassIcons.KINDS:
		check(kind in MapIcons.KINDS, "the compass's %s is the maps' mark too (one drawing)" % kind)
