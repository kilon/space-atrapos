extends SceneTree
## The generated assets' properties (AssetProps) checked by building them:
##   godot --headless --path . -s tools/asset_props_check.gd -- baseline [ids...]
##       every asset (or these) built as the game makes it (seed 1, its first empire, no properties): its shape's print
##       (AssetProps.shape_print: the same however it's cut into parts) written to tests/data/asset_props_baseline.json
##       (with whether two builds agree - "same")
##   godot --headless --path . -s tools/asset_props_check.gd -- check <id> [id...]
##       its PROPS (AssetProps.problems), its defaults built = the baseline (the game's asset unchanged), and each
##       property moved (AssetProps.others) changes what's built - "DEAD <key>" for one that doesn't
## Run with a scratch XDG_DATA_HOME. Class names are loaded at run time (a -s script that names them doesn't compile).

const BASE := "res://tests/data/asset_props_baseline.json"
const SKIP := []   # (none; the characters - "char_<id>" - have no properties: their code is their knobs, left out below)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := str(args[0]) if args.size() > 0 else "check"
	var ids := Array(args.slice(1)).filter(func(a): return not str(a).begins_with("--"))
	await process_frame
	var AP: GDScript = load("res://scripts/world/assets/asset_props.gd")
	var MA: GDScript = load("res://scripts/editor/morpheas/morpheas_adapters.gd")
	var list: Array = MA.call("all")
	var base: Dictionary = {}
	if FileAccess.file_exists(BASE):
		base = JSON.parse_string(FileAccess.get_file_as_string(BASE))
	var fails := 0
	for a: Dictionary in list:
		var id := str(a["id"])
		if id in SKIP or id.begins_with("char_") or (not ids.is_empty() and not id in ids):
			continue
		if mode == "baseline":
			var h1: int = await _build(a, {}, true)
			var h2: int = await _build(a, {}, true)
			base[id] = {"hash": str(h1), "same": h1 == h2}
			print("BASE %s %s%s" % [id, str(h1), "" if h1 == h2 else "  (two builds differ)"])
			continue
		var s: Script = load(str(a["source"]))
		var schema: Array = AP.call("of", s)
		var why: String = AP.call("problems_all", s)
		var n: int = AP.call("count", AP.call("full", s))
		print("ASSET %s: %d properties%s" % [id, n, "" if why == "" else " - " + why])
		if why != "":
			fails += 1
		var h0: int = await _build(a, {})
		var hs: int = await _build(a, {}, true)
		var b: Dictionary = base.get(id, {})
		if not b.is_empty() and bool(b.get("same", false)) and str(hs) != str(b["hash"]):
			print("CHANGED %s: its defaults build another asset than the game's (%s, was %s)" % [id, str(hs), str(b["hash"])])
			fails += 1
		var dead := []
		for e in AP.call("flat", AP.call("full", s)):
			var d: Array = e[1]
			var alive := false
			for v in AP.call("others", d):   # (a type: any other one changing it will do)
				var hv: int = await _build(a, {str(d[0]): v})
				if hv != h0:
					alive = true
					break
			if not alive:
				dead.append(str(d[0]))
		for k in dead:
			print("DEAD %s.%s: moving it changes nothing" % [id, k])
		fails += dead.size()
		print("DONE %s: %d dead" % [id, dead.size()])
	if mode == "baseline":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/data"))
		var f := FileAccess.open(BASE, FileAccess.WRITE)
		f.store_string(JSON.stringify(base, "\t", true))
		f.close()
	print("RESULT %d problems" % fails)
	quit(1 if fails > 0 else 0)


## Asset `a` built with `params` (over its knobs' defaults) as Morpheas builds it: its fingerprint.
func _build(a: Dictionary, params: Dictionary, shape := false) -> int:
	var MA: GDScript = load("res://scripts/editor/morpheas/morpheas_adapters.gd")
	var AP: GDScript = load("res://scripts/world/assets/asset_props.gd")
	var p: Dictionary = MA.call("defaults", a)
	p.merge(params, true)
	var emps: Array = a.get("empires", [])
	var ctx := {"seed": 1, "emp": str(emps[0]) if not emps.is_empty() else "", "params": p, "anim": {}, "guides": {}, "pre": []}
	var s: Script = load(str(a["source"]))
	var r: Variant = (a["build"] as Callable).call(s, ctx)
	if not r is Dictionary:
		return 0
	(load("res://scripts/world/assets/asset_parts.gd") as GDScript).call("after_build", s, r, p)
	var res: Dictionary = r
	if res.get("node") is Node and not (res["node"] as Node).is_inside_tree():
		root.add_child(res["node"])
		await process_frame
		await process_frame
	var h: int = AP.call("shape_print" if shape else "fingerprint", res)
	if res.get("node") is Node:
		(res["node"] as Node).queue_free()
	return h
