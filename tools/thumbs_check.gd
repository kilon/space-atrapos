extends SceneTree
## Morpheas's asset browser's turntables checked: every Generated entry and every part (the Parts tab) made as
## the browser makes it (MorpheasThumbs.make on a worker, drawn by MeshThumbs) and its pictures looked at -
## "NONE" (nothing made), "BLANK" (drawn, nothing in sight on any of its pictures; BLANK0: on its first - the icon), "SMALL" (a speck: under 1% of
## the picture). In a real window (it draws):
##   godot --path . -s tools/thumbs_check.gd -- --bot --mute [gen|parts] [filter...] [--sheet=DIR]
## --sheet: each turntable's pictures saved there in a row (<n>_<key>.png) to look over. Use a scratch XDG_DATA_HOME
## (the pictures are kept on disk). Class names loaded at run time (a -s script that names them doesn't compile).

const FRAMES := 6


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var which := "all"
	var words: Array = []
	var sheet := ""
	for a in args:
		var s := str(a)
		if s.begins_with("--sheet="):
			sheet = s.substr(8)
		elif s in ["gen", "parts"]:
			which = s
		elif not s.begins_with("--"):
			words.append(s)
	await process_frame
	var MA: GDScript = load("res://scripts/editor/morpheas/morpheas_adapters.gd")
	var MT: GDScript = load("res://scripts/editor/morpheas/morpheas_thumbs.gd")
	var MM: GDScript = load("res://scripts/editor/morpheas/morpheas_model.gd")
	var AP: GDScript = load("res://scripts/world/assets/asset_parts.gd")
	var adapters: Array = MA.call("all")
	var host := GDScript.new()   # (what MorpheasModel.entries() reads of Morpheas: its adapters)
	host.source_code = "extends Node\nvar adapters: Array = []\n"
	host.reload()
	var hn: Node = host.new()
	hn.set("adapters", adapters)
	root.add_child(hn)
	var model: Object = MM.new()
	model.set("m", hn)
	var jobs: Array = []   # [label, key, maker]
	if which != "parts":
		for e: Dictionary in model.call("entries"):
			var ad: Dictionary = MA.call("find", adapters, str(e["id"]))
			if ad.is_empty():
				continue
			var emp: Variant = e.get("emp")
			var st: Dictionary = e["set"]
			jobs.append(["gen %s %s %s" % [e["id"], str(emp), var_to_str(st).replace("\n", "")], func(): return MT.call("make", ad, emp, st)])
	if which != "gen":
		for ad: Dictionary in adapters:
			var src := str(ad.get("source", ""))
			if src == "" or not ResourceLoader.exists(src) or ad.get("custom", false):
				continue
			var sc: Variant = load(src)
			if not sc is Script:
				continue
			var own: Variant = load("res://scripts/world/assets/asset_props.gd").call("source_of", sc)
			if own is Script and (own as Script).resource_path != src:
				continue   # (borrowed parts: listed under their own asset - as the Parts tab does)
			for p in AP.call("of", sc):
				if not (p is Array and p.size() >= 4):
					continue
				var ents: Array = p[4] if p.size() > 4 and p[4] is Array else []
				var pids: Array = [str(p[0])] if ents.is_empty() else ents.map(func(en): return "%s#%s" % [str(p[0]), str(en)])
				for pid: String in pids:
					var a2 := ad
					jobs.append(["part %s %s" % [ad["id"], pid], func(): return MT.call("make", a2, null, {}, pid)])
	jobs = jobs.filter(func(j): return words.is_empty() or words.any(func(w): return str(j[0]).contains(str(w))))
	print("THUMBS %d to make" % jobs.size())
	var th: Node = load("res://scripts/editor/mesh/mesh_thumbs.gd").new()
	th.set_meta("size", 160)
	th.set_meta("fill", 1.45)
	th.set_meta("frames", FRAMES)
	root.add_child(th)
	if sheet != "":
		DirAccess.make_dir_recursive_absolute(sheet)
	var bad := 0
	var n := 0
	for j: Array in jobs:
		n += 1
		var key := "check|%d|%s" % [n, j[0]]
		var got: Array = []
		var cb := func(k: String, _t: Texture2D): if k == key: got.append(true)
		th.made.connect(cb)
		th.ask_mesh(key, j[1])
		var t0 := Time.get_ticks_msec()
		await process_frame
		while got.is_empty() and (str(th.get("_busy")) != "" or not (th.get("_queue") as Array).is_empty()) and Time.get_ticks_msec() - t0 < 120000:
			await process_frame
		th.made.disconnect(cb)
		if got.is_empty():
			print("NONE %s" % j[0])
			bad += 1
			continue
		var fr: Array = th.call("frames", key)
		var best := 0.0
		for f: Texture2D in fr:
			best = maxf(best, _cover(f.get_image()))
		if sheet != "" and not fr.is_empty():
			var f0: Image = (fr[0] as Texture2D).get_image()
			var strip := Image.create_empty(f0.get_width() * fr.size(), f0.get_height(), false, Image.FORMAT_RGBA8)
			for i in fr.size():
				var fi: Image = (fr[i] as Texture2D).get_image()
				fi.convert(Image.FORMAT_RGBA8)
				strip.blit_rect(fi, Rect2i(Vector2i.ZERO, fi.get_size()), Vector2i(i * f0.get_width(), 0))
			strip.save_png("%s/%04d_%s.png" % [sheet, n, str(j[0]).validate_filename().left(80)])
		var c0 := _cover((fr[0] as Texture2D).get_image()) if not fr.is_empty() else 0.0
		if best > 0.0005 and c0 <= 0.0005:
			print("BLANK0 %s (its first picture - the list's icon - empty)" % j[0])
			bad += 1
		elif best <= 0.0005:
			print("BLANK %s" % j[0])
			bad += 1
		elif best < 0.01:
			print("SMALL %s (%.2f%%)" % [j[0], best * 100.0])
			bad += 1
		elif n % 50 == 0:
			print("... %d/%d" % [n, jobs.size()])
	print("RESULT %d of %d bad" % [bad, jobs.size()])
	quit(0)


## How much of a picture is something (not the clear background).
static func _cover(img: Image) -> float:
	if img == null or img.is_empty():
		return 0.0
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var k := 0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			if img.get_pixel(x, y).a > 0.1:
				k += 1
	return float(k) / float((w / 2) * (h / 2))
