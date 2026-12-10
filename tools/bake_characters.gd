extends SceneTree
## Makes every character (and its gear) with the game's own code and keeps them in the project, in
## res://art/characters/<signature>/ (Characters - scripts/world/models/android/characters.gd), so the game, the tests
## and an exported build read them instead of making them (the pirate's and Kilon's coats take ~10 s each). Nothing to
## do when they're already there for the code as it is. Run before the tests (tools/test.py does) and before an export
## (the publish-game steps: in the export's worktree).
## With --fixtures it also writes the tests' character files: the automaton, the pirate and the Minoan android exported
## as glTF (+ model.json) into tests/fixtures/art/<id>_3d/ (ignored by git and by Godot's import) - the editor's tests
## open them as rigged models of a mod's kind (tools/test.py runs it so).
##   godot --headless --path . -s tools/bake_characters.gd [-- --fixtures] [--ec]
## (--ec: made as ECurve quad cages - scripts/world/models/android/ec/char_ec.gd - into their own folder, <signature>-ec...)

const FIXTURES := "res://tests/fixtures/"
const FIXTURE_IDS := ["player", "pirate", "minoan"]


func _initialize() -> void:
	if "--ec" in OS.get_cmdline_user_args():
		Engine.set_meta("char_ec", true)
	var C = load("res://scripts/world/models/android/characters.gd")
	var dir: String = C.BAKED + C.signature() + "/"
	var t0 := Time.get_ticks_msec()
	var made := 0
	for id in C.IDS + C.GEAR_OF.keys():
		if FileAccess.file_exists(dir + id + ".scn") and FileAccess.file_exists(dir + id + ".json"):
			continue
		var t := Time.get_ticks_msec()
		var got: Dictionary = C.ensure(id)
		if got.is_empty():
			printerr("bake_characters: %s couldn't be made" % id)
			quit(1)
			return
		made += 1
		print("bake_characters: %s %d ms" % [id, Time.get_ticks_msec() - t])
	var cur := FileAccess.open(C.BAKED + C.CURRENT, FileAccess.WRITE)   # (the exported game's signature)
	cur.store_string(C.signature())
	cur.close()
	print("bake_characters: %s - %d made, %d ms" % [dir, made, Time.get_ticks_msec() - t0])
	if "--fixtures" in OS.get_cmdline_user_args() and not _fixtures(C):
		quit(1)
		return
	quit(0)


## The tests' character files for the code as it is (a stamp of the signature: nothing to do when it matches).
func _fixtures(C) -> bool:
	var stamp := FIXTURES + "art/signature"
	if FileAccess.get_file_as_string(stamp) == C.signature():
		return true
	if not FileAccess.file_exists(FIXTURES + ".gdignore"):
		DirAccess.make_dir_recursive_absolute(FIXTURES)
		FileAccess.open(FIXTURES + ".gdignore", FileAccess.WRITE)
	for id in FIXTURE_IDS:
		var dir: String = FIXTURES + "art/%s_3d/" % id
		DirAccess.make_dir_recursive_absolute(dir)
		var root: Node = (C.scene(id) as PackedScene).instantiate()
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		var err := doc.append_from_scene(root, st)
		if err == OK:
			err = doc.write_to_filesystem(st, dir + id + ".glb")
		var bones := {}   # (the export writes "upper.L" as "upper_L": the names put back - the editor finds bones by them)
		for sk: Skeleton3D in root.find_children("*", "Skeleton3D", true, false):
			for b in sk.get_bone_count():
				bones[sk.get_bone_name(b).validate_node_name().replace(".", "_")] = sk.get_bone_name(b)
		root.free()
		if err == OK:
			err = _rename_nodes(dir + id + ".glb", bones)
		if err != OK:
			printerr("bake_characters: the %s fixture couldn't be written (%s)" % [id, error_string(err)])
			return false
		var f := FileAccess.open(dir + "model.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(C.info(id), "\t"))
		f.close()
	var f := FileAccess.open(stamp, FileAccess.WRITE)
	f.store_string(C.signature())
	f.close()
	print("bake_characters: the tests' fixtures written (%s)" % ", ".join(FIXTURE_IDS))
	return true


## The .glb at `path` with its nodes named again by `names` (as written -> as meant): its JSON chunk rewritten.
func _rename_nodes(path: String, names: Dictionary) -> Error:
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 20 or b.decode_u32(0) != 0x46546C67:
		return ERR_FILE_CORRUPT
	var n := b.decode_u32(12)
	var gltf = JSON.parse_string(b.slice(20, 20 + n).get_string_from_utf8())
	if not (gltf is Dictionary):
		return ERR_PARSE_ERROR
	for node: Dictionary in gltf.get("nodes", []):
		if names.has(str(node.get("name", ""))):
			node["name"] = names[str(node["name"])]
	var js := JSON.stringify(gltf).to_utf8_buffer()
	while js.size() % 4 != 0:
		js.append(0x20)
	var rest := b.slice(20 + n)
	var out := PackedByteArray()
	out.resize(20)
	out.encode_u32(0, 0x46546C67)
	out.encode_u32(4, 2)
	out.encode_u32(8, 20 + js.size() + rest.size())
	out.encode_u32(12, js.size())
	out.encode_u32(16, 0x4E4F534A)
	out.append_array(js)
	out.append_array(rest)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(out)
	f.close()
	return OK
