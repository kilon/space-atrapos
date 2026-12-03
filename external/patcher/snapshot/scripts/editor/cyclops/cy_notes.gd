class_name CyNotes
## Cyclops's written explanations: data/cyclops/notes/<the script's path under res://>.json - for the file
## {"file": {role, principles, change}} and each block (CyBlocks' ids) {"blocks": {id: {hash, role, how, why,
## change}}}: what it's for, how it works, why (why this way, what depends on it), how to change it safely - short
## paragraphs; `code` in backticks. Each block's note carries the hash of the code it was written for: when the
## code changes, the note is stale (Cyclops says so; tests/test_cyclops.gd fails until it's rewritten -
## python3 tools/cyclops_notes.py helps).

const DIR := "res://data/cyclops/notes/"


static func file_of(script_path: String) -> String:
	return DIR + script_path.trim_prefix("res://") + ".json"


## The notes of a script: {file: {...}, blocks: {id: {...}}} ({} parts when it has none).
static func of(script_path: String) -> Dictionary:
	var f := file_of(script_path)
	if not FileAccess.file_exists(f):
		return {"file": {}, "blocks": {}}
	var d = JSON.parse_string(FileAccess.get_file_as_string(f))
	if not d is Dictionary:
		return {"file": {}, "blocks": {}}
	return {"file": d.get("file", {}) if d.get("file") is Dictionary else {}, "blocks": d.get("blocks", {}) if d.get("blocks") is Dictionary else {}}


## A note's text as BBCode: `code` -> [code], "- " lines -> bullets.
static func bb(text: String) -> String:
	var out := PackedStringArray()
	for line in text.split("\n"):
		var l := CyExplain.esc(line)
		if l.strip_edges().begins_with("- "):
			l = "  •  " + l.strip_edges().substr(2)
		var parts := l.split("`")
		var s := ""
		for k in parts.size():
			s += ("[code]%s[/code]" % parts[k]) if k % 2 == 1 else parts[k]
		out.append(s)
	return "\n".join(out)
