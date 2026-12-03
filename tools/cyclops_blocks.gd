extends SceneTree
## For tools/cyclops_notes.py: the blocks of scripts as Cyclops sees them (CyBlocks - the one place a file is cut
## into blocks and each block's code hashed), printed as one JSON line:
##   godot --headless --path . -s tools/cyclops_blocks.gd -- res://scripts/a.gd res://scripts/b.gd
##   -> {"res://scripts/a.gd": [{"id", "kind", "word", "line", "end", "hash", "code"}...], ...}
## (class_name scripts loaded at run time: naming them in a -s script fails to compile.)


func _initialize() -> void:
	var CyCodeS = load("res://scripts/editor/cyclops/cy_code.gd")
	var CyBlocksS = load("res://scripts/editor/cyclops/cy_blocks.gd")
	var out := {}
	for p in OS.get_cmdline_user_args():
		if not p.begins_with("res://"):
			continue
		var text := FileAccess.get_file_as_string(p)
		var lines := text.split("\n")
		var sts: Array = CyCodeS.statements(text)
		var bl: Array = []
		for b in CyBlocksS.split(sts):
			bl.append({"id": b["id"], "kind": b["kind"], "word": b["word"], "line": b["line"], "end": b["end"], "hash": b["hash"],
				"code": "\n".join(lines.slice(int(b["line"]) - 1, int(b["end"])))})
		out[p] = bl
	print("CYCLOPS_BLOCKS " + JSON.stringify(out))
	quit()
