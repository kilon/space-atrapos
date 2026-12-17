extends RefCounted
## Recipes and variants of a generated asset (the user, 2026-12-17 - external/reports/variants/design.md). The code
## builds the asset as it always has (Morpheas never changes code); on top of it:
## - a RECIPE is a named set of edits for an entry (an asset in Morpheas): objects edited, added or deleted, layers,
##   materials, levels (Recipes format 2) - matched to the code's objects by id. A library per entry: new (empty),
##   save, save as, duplicate, rename, delete.
## - a VARIANT belongs to a KIND (the entry plus the params that say what it is: an Athenian hauler, not every ship):
##   a name, a recipe (or none: the code's own objects), params of its own (never the kind's), "game" (in the game) or
##   "stored" (kept for later) and a weight. The kind's Original (the code as it is) has a state and a weight too. The
##   In game ones mix by weight: every copy in the world picks one by its seed - the same copy always the same one.
## The store, through EditTarget (the game's folder or the mod being made):
##   data/variants/<entry>/recipes/<name>.recipe.json
##   data/variants/<entry>/kinds/<kind slug>.json   {"entry", "kind", "original": {state, weight},
##                                                    "variants": [{id, name, recipe, params, state, weight}]}
## Any thread (the game's builders call pick() on workers): reads cached by the file's modified time, so a save in
## Morpheas reaches the running game's next build. No class_name: loaded by path (live code).

const DIR := "res://data/variants/"
const SEEDLIKE := ["seed", "variant"]   # params that vary per copy, never part of a kind

static var dir := DIR      # (tests point it at a folder of their own - never the game's)
static var _cache := {}   # path -> [mtime, data]
static var _lock := Mutex.new()


# --- Kinds -----------------------------------------------------------------------------------------------------------

## The params that say what `params` is: `kind_params` given (a look's KIND_PARAMS), else all but the seed-like ones.
static func kind_of(params: Dictionary, kind_params: Variant = null) -> Dictionary:
	var out := {}
	var keys: Array = kind_params if kind_params is Array else params.keys()
	for k in keys:
		var ks := str(k)
		if ks in SEEDLIKE or not params.has(k):
			continue
		var v: Variant = params[k]
		if v is Object or v is Array or v is Dictionary:
			continue   # (only plain values say what a thing is)
		out[ks] = v
	return out


## A kind's file name: its params sorted, "k=v" joined, file-safe ("_all" - none).
static func slug(kind: Dictionary) -> String:
	if kind.is_empty():
		return "_all"
	var ks := kind.keys()
	ks.sort()
	var parts := PackedStringArray()
	for k in ks:
		parts.append("%s=%s" % [k, str(kind[k])])
	return ",".join(parts).validate_filename().replace(" ", "_")


static func entry_dir(entry: String) -> String:
	return dir + entry.validate_filename() + "/"


static func kind_path(entry: String, kind: Dictionary) -> String:
	return entry_dir(entry) + "kinds/" + slug(kind) + ".json"


static func recipe_base(entry: String, name: String) -> String:
	return entry_dir(entry) + "recipes/" + name.validate_filename()


# --- Recipes ---------------------------------------------------------------------------------------------------------

## The entry's recipes' names, sorted.
static func recipes(entry: String) -> Array:
	var out := {}
	for root in _roots():
		var d := DirAccess.open(_under(root, entry_dir(entry) + "recipes/"))
		if d == null:
			continue
		for f in d.get_files():
			if f.ends_with(Recipes.SUFFIX):
				out[f.trim_suffix(Recipes.SUFFIX)] = true
	var names := out.keys()
	names.sort()
	return names


static func has_recipe(entry: String, name: String) -> bool:
	return name != "" and FileAccess.file_exists(_read_path(recipe_base(entry, name) + Recipes.SUFFIX))


## Recipe `name` ({} - none, or empty).
static func recipe(entry: String, name: String) -> Dictionary:
	if name == "":
		return {}
	var p := _read_path(recipe_base(entry, name) + Recipes.SUFFIX)
	if not FileAccess.file_exists(p):
		return {}
	var mt := FileAccess.get_modified_time(p)
	var c: Variant = _cached(p, mt)
	if c != null:
		return c
	var r := Recipes.read("", p.trim_suffix(Recipes.SUFFIX))
	_keep(p, mt, r)
	return r


## Writes recipe `name` (an empty recipe is kept as an empty file's worth: {"format": 2} - a recipe from scratch). OK
## or an error.
static func save_recipe(entry: String, name: String, r: Dictionary) -> int:
	if name.strip_edges() == "":
		return ERR_INVALID_PARAMETER
	var p := EditTarget.write_path(recipe_base(entry, name) + Recipes.SUFFIX)
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var e := OK
	if r.is_empty() or Recipes.is_empty(r):
		var fa := FileAccess.open(p, FileAccess.WRITE)   # (Recipes.write deletes an empty one: a new recipe is kept)
		if fa == null:
			return FileAccess.get_open_error()
		fa.store_string(JSON.stringify({"format": Recipes.FORMAT, "asset": entry}, "\t") + "\n")
		fa.close()
	else:
		var rr := r.duplicate()
		rr["asset"] = entry
		e = Recipes.write(p.trim_suffix(Recipes.SUFFIX), rr)
	forget()
	return e


## A new recipe from scratch (nothing changed yet): its name (`name` made unique).
static func new_recipe(entry: String, name := "Recipe") -> String:
	var n := unique_recipe(entry, name)
	save_recipe(entry, n, {})
	return n


## Recipe `from` copied as a new one: its name.
static func duplicate_recipe(entry: String, from: String, name := "") -> String:
	var n := unique_recipe(entry, name if name != "" else from + " copy")
	save_recipe(entry, n, recipe(entry, from))
	return n


## Recipe `from` renamed `to` (made unique); the variants using it follow. The new name.
static func rename_recipe(entry: String, from: String, to: String) -> String:
	if to.strip_edges() == "" or to == from:
		return from
	var n := unique_recipe(entry, to)
	save_recipe(entry, n, recipe(entry, from))
	_remove(recipe_base(entry, from) + Recipes.SUFFIX)
	for k in kinds(entry):
		var l := list(entry, k)
		var changed := false
		for v: Dictionary in l["variants"]:
			if str(v["recipe"]) == from:
				v["recipe"] = n
				changed = true
		if changed:
			save_list(l)
	forget()
	return n


## Recipe `name` deleted; the variants that used it keep the code's own objects (recipe "").
static func delete_recipe(entry: String, name: String) -> void:
	_remove(recipe_base(entry, name) + Recipes.SUFFIX)
	for k in kinds(entry):
		var l := list(entry, k)
		var changed := false
		for v: Dictionary in l["variants"]:
			if str(v["recipe"]) == name:
				v["recipe"] = ""
				changed = true
		if changed:
			save_list(l)
	forget()


static func unique_recipe(entry: String, name: String) -> String:
	var base := name.strip_edges() if name.strip_edges() != "" else "Recipe"
	var n := base
	var k := 2
	while has_recipe(entry, n):
		n = "%s %d" % [base, k]
		k += 1
	return n


# --- Variants --------------------------------------------------------------------------------------------------------

## The kinds of `entry` that have a list (kind dictionaries).
static func kinds(entry: String) -> Array:
	var out: Array = []
	var seen := {}
	for root in _roots():
		var d := DirAccess.open(_under(root, entry_dir(entry) + "kinds/"))
		if d == null:
			continue
		for f in d.get_files():
			if f.ends_with(".json") and not seen.has(f):
				seen[f] = true
				var dd: Variant = JSON.parse_string(FileAccess.get_file_as_string(d.get_current_dir() + "/" + f))
				if dd is Dictionary and dd.get("kind") is Dictionary:
					out.append(dd["kind"])
	return out


## The kind's list (nothing saved: an empty one - the Original alone, in the game).
static func list(entry: String, kind: Dictionary) -> Dictionary:
	var p := _read_path(kind_path(entry, kind))
	if not FileAccess.file_exists(p):
		return empty(entry, kind)
	var mt := FileAccess.get_modified_time(p)
	var c: Variant = _cached(p, mt)
	if c != null:
		return (c as Dictionary).duplicate(true)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	var out: Dictionary = normalized(d if d is Dictionary else {}, entry, kind)
	_keep(p, mt, out)
	return out.duplicate(true)


static func empty(entry: String, kind: Dictionary) -> Dictionary:
	return normalized({}, entry, kind)


static func normalized(d: Dictionary, entry: String, kind: Dictionary) -> Dictionary:
	var o: Dictionary = d.get("original", {}) if d.get("original") is Dictionary else {}
	var out := {"entry": entry, "kind": kind, "original": {"state": str(o.get("state", "game")), "weight": maxf(float(o.get("weight", 1.0)), 0.0)},
		"variants": []}
	for v in d.get("variants", []):
		if not v is Dictionary:
			continue
		var id := int(v.get("id", 0))
		(out["variants"] as Array).append({"id": id, "name": str(v.get("name", "Variant %d" % id)), "recipe": str(v.get("recipe", "")),
			"params": (v.get("params", {}) as Dictionary).duplicate() if v.get("params") is Dictionary else {},
			"state": "game" if str(v.get("state", "stored")) == "game" else "stored", "weight": maxf(float(v.get("weight", 1.0)), 0.0)})
	return out


## Saves the kind's list (through EditTarget). OK or an error.
static func save_list(l: Dictionary) -> int:
	var p := EditTarget.write_path(kind_path(str(l["entry"]), l["kind"]))
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var fa := FileAccess.open(p, FileAccess.WRITE)
	if fa == null:
		return FileAccess.get_open_error()
	fa.store_string(JSON.stringify({"entry": l["entry"], "kind": l["kind"], "original": l["original"], "variants": l["variants"]}, "\t") + "\n")
	fa.close()
	forget()
	return OK


static func find(l: Dictionary, id: int) -> Dictionary:
	for v: Dictionary in l["variants"]:
		if int(v["id"]) == id:
			return v
	return {}


## A new variant on the list (not saved - save_list): its id. The kind's first variant goes in the game and the
## Original is set to Stored (a replacement - what saving an edit is expected to do); later ones start Stored.
static func add(l: Dictionary, name := "", recipe_name := "", params := {}) -> int:
	var id := 1
	for v: Dictionary in l["variants"]:
		id = maxi(id, int(v["id"]) + 1)
	var first := (l["variants"] as Array).is_empty()
	(l["variants"] as Array).append({"id": id, "name": unique_variant(l, name if name.strip_edges() != "" else "Variant %d" % id),
		"recipe": recipe_name, "params": params.duplicate(), "state": "game" if first else "stored", "weight": 1.0})
	if first:
		l["original"]["state"] = "stored"
	return id


## Variant `id` copied as a new one (Stored): its id.
static func duplicate_variant(l: Dictionary, id: int, name := "") -> int:
	var v := find(l, id)
	if v.is_empty():
		return 0
	var n := add(l, name if name != "" else str(v["name"]) + " copy", str(v["recipe"]), v["params"])
	var nv := find(l, n)
	nv["state"] = "stored"
	nv["weight"] = float(v["weight"])
	return n


static func rename_variant(l: Dictionary, id: int, name: String) -> void:
	var v := find(l, id)
	if not v.is_empty() and name.strip_edges() != "" and name != str(v["name"]):
		v["name"] = unique_variant(l, name.strip_edges())


## Variant `id` off the list (not saved - save_list); none left: the Original back in the game.
static func delete_variant(l: Dictionary, id: int) -> void:
	l["variants"] = (l["variants"] as Array).filter(func(v): return int(v["id"]) != id)
	if (l["variants"] as Array).is_empty():
		l["original"]["state"] = "game"


static func unique_variant(l: Dictionary, name: String) -> String:
	var n := name
	var k := 2
	var taken := {}
	for v: Dictionary in l["variants"]:
		taken[str(v["name"])] = true
	while taken.has(n):
		n = "%s %d" % [name, k]
		k += 1
	return n


# --- The game --------------------------------------------------------------------------------------------------------

## What a copy of `entry` with `params` and `seed` is built as: {id, name, recipe, params} - id 0, {} the Original
## (or nothing saved for the kind). The In game entries, weighted; the same copy always the same one.
static func pick(entry: String, params: Dictionary, seed: int, kind_params: Variant = null) -> Dictionary:
	var kind := kind_of(params, kind_params)
	var p := _read_path(kind_path(entry, kind))
	if not FileAccess.file_exists(p):
		return {"id": 0, "recipe": {}, "params": {}}
	var l := list(entry, kind)
	var opts: Array = []   # [variant or {} (the Original), weight]
	var total := 0.0
	if str(l["original"]["state"]) == "game" and float(l["original"]["weight"]) > 0.0:
		opts.append([{}, float(l["original"]["weight"])])
		total += float(l["original"]["weight"])
	for v: Dictionary in l["variants"]:
		if str(v["state"]) == "game" and float(v["weight"]) > 0.0:
			opts.append([v, float(v["weight"])])
			total += float(v["weight"])
	if opts.is_empty():
		return {"id": 0, "recipe": {}, "params": {}}   # (nothing In game: the Original, as the code makes it)
	var roll := float(absi(hash([seed, entry, slug(kind)])) % 1000003) / 1000003.0 * total
	var got: Dictionary = opts[-1][0]
	for o: Array in opts:
		roll -= float(o[1])
		if roll < 0.0:
			got = o[0]
			break
	if got.is_empty():
		return {"id": 0, "recipe": {}, "params": {}}
	return {"id": int(got["id"]), "name": str(got["name"]), "recipe": recipe(entry, str(got["recipe"])), "params": got["params"]}


## Every variant of the kind that's In game (pick's form - {id, name, recipe, params}; the Original not among them): what a
## pick could return besides the Original - for warming them all ahead (EmpireHulls.ready: a ship's meshes made before
## it's placed, never waited for on the main thread).
static func in_game(entry: String, params: Dictionary, kind_params: Variant = null) -> Array:
	var kind := kind_of(params, kind_params)
	if not FileAccess.file_exists(_read_path(kind_path(entry, kind))):
		return []
	var out: Array = []
	for v: Dictionary in list(entry, kind)["variants"]:
		if str(v["state"]) == "game" and float(v["weight"]) > 0.0:
			out.append({"id": int(v["id"]), "name": str(v["name"]), "recipe": recipe(entry, str(v["recipe"])), "params": v["params"]})
	return out


## `params` with variant `v`'s own params over them (never the kind's: those say what it is).
static func params_with(params: Dictionary, v: Dictionary, kind_params: Variant = null) -> Dictionary:
	var vp: Dictionary = v.get("params", {})
	if vp.is_empty():
		return params
	var kind := kind_of(params, kind_params)
	var out := params.duplicate()
	for k in vp:
		if not kind.has(str(k)):
			out[k] = vp[k]
	return out


# --- Files -----------------------------------------------------------------------------------------------------------

static func forget() -> void:
	_lock.lock()
	_cache.clear()
	_lock.unlock()


static func _cached(p: String, mt: int) -> Variant:
	_lock.lock()
	var c: Array = _cache.get(p, [])
	_lock.unlock()
	return c[1] if not c.is_empty() and int(c[0]) == mt else null


static func _keep(p: String, mt: int, v: Variant) -> void:
	_lock.lock()
	_cache[p] = [mt, v]
	_lock.unlock()


static func _remove(res_path: String) -> void:
	var p := EditTarget.write_path(res_path)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)


static func _under(root: String, path: String) -> String:
	return root + path.trim_prefix("res://") if path.begins_with("res://") else path


## Where res:// files are listed from: the mod being made's folder first, then the game's.
static func _roots() -> Array:
	return [EditTarget.root(), "res://"] if EditTarget.is_mod() else ["res://"]


static func _read_path(res_path: String) -> String:
	return EditTarget.read_path(res_path)   # (a mod being made: its copy; in the game a mod's files lie over res:// already)
