extends RefCounted
## ECurve models on disk (design §1.3): a model made by hand is `<name>.ecm.json` - the ECM as JSON: points as flat
## float lists rounded to 1e-5, faces as flat int lists, edges as [[a, b, k, [controls flat], s]...], transforms as 12
## numbers (Recipes.xf_of's order). Anything else - not {"format": "ecm", "v": 2} (glb extras `atrapos_curves`,
## `.curves.json`, `curve_solid` "edges", `.mods.scn`) - is an older ECurve model: dropped, with a log line.
## Written through EditTarget (the game or a mod). Plain data, any thread. No class name:
## `const ECIO := preload("res://scripts/world/ecurve/ec_io.gd")`.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const SUFFIX := ".ecm.json"
const V := 2
## Points kept to this (1e-5 m).
const ROUND := 1e-5
## An object's optional keys and their kinds ("pv3" points, "i" ints, "f" floats, "c" colours, "s" strings).
const OPTIONAL := {"fa": "c", "fuv": "f", "wb": "i", "ww": "f", "bones": "s", "ng": "i", "ngc": "i", "ngm": "i"}


## The model at `path` (a res:// path is read from the mod's copy when it has one): the ECM, or {} - none there, or an
## older ECurve model (dropped: logged).
static func read(path: String) -> Dictionary:
	var f := EditTarget.read_path(path) if path.begins_with("res://") else path
	if not FileAccess.file_exists(f):
		return {}
	if not f.ends_with(SUFFIX):
		print("ECurves: an older ECurve model: dropped (%s)" % path)
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
	if not d is Dictionary or str(d.get("format", "")) != "ecm" or int(d.get("v", 0)) != V:
		print("ECurves: an older ECurve model: dropped (%s)" % path)
		return {}
	return model_of_json(d)


## `ecm` written to `path` (res://: where EditTarget saves now - the game or a mod). OK or an error.
static func write(path: String, ecm: Dictionary) -> int:
	var f := EditTarget.write_path(path) if path.begins_with("res://") else path
	DirAccess.make_dir_recursive_absolute(f.get_base_dir())
	var fa := FileAccess.open(f, FileAccess.WRITE)
	if fa == null:
		return FileAccess.get_open_error()
	fa.store_string(JSON.stringify(model_to_json(ecm), "\t", false) + "\n")
	fa.close()
	return OK


# --- The model and its layers ---------------------------------------------------------------------

static func model_to_json(ecm: Dictionary) -> Dictionary:
	var layers: Array = []
	for l in ecm.get("layers", []):
		layers.append(layer_to_json(l))
	var out := {"format": "ecm", "v": V, "name": str(ecm.get("name", "")), "layers": layers, "guides": enc(ecm.get("guides", [])), "rig": enc(ecm.get("rig", {}))}
	if not (ecm.get("notes", []) as Array).is_empty():
		out["notes"] = enc(ecm["notes"])   # (Morpheas's annotations - editor/mesh/annotate.gd)
	return out


static func model_of_json(d: Dictionary) -> Dictionary:
	var layers: Array = []
	for l in d.get("layers", []):
		if l is Dictionary:
			layers.append(layer_of_json(l))
	var g: Variant = dec(d.get("guides", []))
	var r: Variant = dec(d.get("rig", {}))
	var out := {"format": "ecm", "v": V, "name": str(d.get("name", "")), "layers": layers, "guides": g if g is Array else [], "rig": r if r is Dictionary else {}}
	var nt: Variant = dec(d.get("notes", []))
	if nt is Array and not (nt as Array).is_empty():
		out["notes"] = nt
	return out


## A layer (ECL) as JSON.
static func layer_to_json(l: Dictionary) -> Dictionary:
	var objs: Array = []
	for o in l.get("objects", []):
		objs.append(to_json(o))
	var out := {"id": str(l.get("id", "")), "name": str(l.get("name", "")), "visible": bool(l.get("visible", true)), "locked": bool(l.get("locked", false)),
		"xf": xf_arr(l.get("xf", Transform3D.IDENTITY)), "part": str(l.get("part", "")), "pivot": enc(l.get("pivot", {})), "objects": objs}
	if l.has("weight") and float(l["weight"]) != 1.0:
		out["weight"] = float(l["weight"])
	if str(l.get("parent", "")) != "":
		out["parent"] = str(l["parent"])
	return out


static func layer_of_json(d: Dictionary) -> Dictionary:
	var objs: Array = []
	for o in d.get("objects", []):
		if o is Dictionary:
			objs.append(of_json(o))
	var pv: Variant = dec(d.get("pivot", {}))
	var out := {"id": str(d.get("id", "")), "name": str(d.get("name", "")), "visible": bool(d.get("visible", true)), "locked": bool(d.get("locked", false)),
		"xf": xf_of(d.get("xf")), "part": str(d.get("part", "")), "pivot": pv if pv is Dictionary else {}, "objects": objs}
	if d.has("weight"):
		out["weight"] = float(d["weight"])
	if str(d.get("parent", "")) != "":
		out["parent"] = str(d["parent"])
	return out


# --- An object ------------------------------------------------------------------------------------

## An ECO as JSON.
static func to_json(o: Dictionary) -> Dictionary:
	var pts: Array = []
	for q: Vector3 in (o.get("p", PackedVector3Array()) as PackedVector3Array):
		pts.append_array([_r(q.x), _r(q.y), _r(q.z)])
	var es: Array = []
	var keys: Array = (o.get("e", {}) as Dictionary).keys()
	keys.sort()
	for k: Vector2i in keys:
		var r: Dictionary = o["e"][k]
		var c: Array = []
		for q: Vector3 in (r.get("c", PackedVector3Array()) as PackedVector3Array):
			c.append_array([_r(q.x), _r(q.y), _r(q.z)])
		es.append([k.x, k.y, int(r.get("k", 0)), c, int(r.get("s", 0))])
	var out := {"id": str(o.get("id", "")), "name": str(o.get("name", "")), "state": int(o.get("state", 0)), "level": int(o.get("level", 2)),
		"smooth": bool(o.get("smooth", false)), "xf": xf_arr(o.get("xf", Transform3D.IDENTITY)), "p": pts,
		"pf": Array(o.get("pf", PackedByteArray())), "f": Array(o.get("f", PackedInt32Array())), "fm": Array(o.get("fm", PackedInt32Array())),
		"mats": Array(PackedStringArray(o.get("mats", PackedStringArray()))), "e": es, "mirror": int(o.get("mirror", 0)), "bone": str(o.get("bone", "")),
		"part": str(o.get("part", "")), "tags": Array(PackedStringArray(o.get("tags", PackedStringArray()))), "gen": str(o.get("gen", ""))}
	for k in OPTIONAL:
		if o.get(k) != null and o.has(k):
			out[k] = _flat(o[k])
	for k in ["hidden", "locked"]:
		if bool(o.get(k, false)):
			out[k] = true
	if str(o.get("link", "")) != "":
		out["link"] = str(o["link"])   # (a linked duplicate's group: its members share one shape)
	if str(o.get("display", "")) != "":
		out["display"] = str(o["display"])   # (Morpheas's Object view: "solid" / "wire" - the editor's only)
	if str(o.get("wire_color", "")) != "":
		out["wire_color"] = str(o["wire_color"])   # (its lines' colour in the Wireframe display - html)
	return out


## An ECO from its JSON (every key there, typed as in memory).
static func of_json(d: Dictionary) -> Dictionary:
	var o := ECO.make(str(d.get("id", "")), str(d.get("name", "")))
	o["name"] = str(d.get("name", ""))
	o["state"] = int(d.get("state", 0))
	o["level"] = int(d.get("level", 2))
	o["smooth"] = bool(d.get("smooth", false))
	o["xf"] = xf_of(d.get("xf"))
	o["p"] = _v3s(d.get("p", []))
	var pf := PackedByteArray()
	for x in d.get("pf", []):
		pf.append(int(x))
	o["pf"] = pf
	o["f"] = _ints(d.get("f", []))
	o["fm"] = _ints(d.get("fm", []))
	o["mats"] = PackedStringArray((d.get("mats", []) as Array).map(func(x): return str(x)))
	var e := {}
	for r in d.get("e", []):
		if r is Array and (r as Array).size() >= 5:
			e[ECO.ekey(int(r[0]), int(r[1]))] = {"k": int(r[2]), "c": _v3s(r[3]), "s": int(r[4])}
	o["e"] = e
	o["mirror"] = int(d.get("mirror", 0))
	o["bone"] = str(d.get("bone", ""))
	o["part"] = str(d.get("part", ""))
	o["tags"] = PackedStringArray((d.get("tags", []) as Array).map(func(x): return str(x)))
	o["gen"] = str(d.get("gen", ""))
	for k in OPTIONAL:
		if d.get(k) is Array:
			o[k] = _unflat(d[k], OPTIONAL[k])
	for k in ["hidden", "locked"]:
		if bool(d.get(k, false)):
			o[k] = true
	if str(d.get("link", "")) != "":
		o["link"] = str(d["link"])
	if str(d.get("display", "")) != "":
		o["display"] = str(d["display"])
	if str(d.get("wire_color", "")) != "":
		o["wire_color"] = str(d["wire_color"])
	return o


static func _r(x: float) -> float:
	return snappedf(x, ROUND)


static func _v3s(a: Variant) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not a is Array:
		return out
	for i in range(0, (a as Array).size() - 2, 3):
		out.append(Vector3(float(a[i]), float(a[i + 1]), float(a[i + 2])))
	return out


static func _ints(a: Variant) -> PackedInt32Array:
	var out := PackedInt32Array()
	for x in (a if a is Array else []):
		out.append(int(x))
	return out


static func _flat(v: Variant) -> Array:
	if v is PackedColorArray:
		var out: Array = []
		for c: Color in (v as PackedColorArray):
			out.append_array([c.r, c.g, c.b, c.a])
		return out
	if v is PackedStringArray:
		return Array(v)
	return Array(v)


static func _unflat(a: Array, kind: String) -> Variant:
	match kind:
		"c":
			var out := PackedColorArray()
			for i in range(0, a.size() - 3, 4):
				out.append(Color(float(a[i]), float(a[i + 1]), float(a[i + 2]), float(a[i + 3])))
			return out
		"f":
			return PackedFloat32Array(a.map(func(x): return float(x)))
		"i":
			return _ints(a)
		"s":
			return PackedStringArray(a.map(func(x): return str(x)))
	return a


# --- Values JSON has no word for (pivots, guides, the rig) ---------------------------------------

## `v` made JSON-safe: Transform3D / Vector3 / Vector2 / Color / packed arrays as tagged lists ({"@xf": [12]}...),
## anything else odd as {"@var": var_to_str}.
static func enc(v: Variant) -> Variant:
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return v
		TYPE_STRING_NAME:
			return str(v)
		TYPE_TRANSFORM3D:
			return {"@xf": xf_arr(v)}
		TYPE_VECTOR3:
			return {"@v3": [v.x, v.y, v.z]}
		TYPE_VECTOR2:
			return {"@v2": [v.x, v.y]}
		TYPE_COLOR:
			return {"@c": [v.r, v.g, v.b, v.a]}
		TYPE_PACKED_VECTOR3_ARRAY:
			var f: Array = []
			for q: Vector3 in v:
				f.append_array([q.x, q.y, q.z])
			return {"@pv3": f}
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY:
			return {"@pi": Array(v)}
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY:
			return {"@pf": Array(v)}
		TYPE_PACKED_STRING_ARRAY:
			return {"@ps": Array(v)}
		TYPE_PACKED_BYTE_ARRAY:
			return {"@pb": Array(v)}
		TYPE_ARRAY:
			return (v as Array).map(func(x): return enc(x))
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[str(k) if k is String or k is StringName else var_to_str(k)] = enc(v[k])
			return out
	return {"@var": var_to_str(v)}


## enc() undone.
static func dec(v: Variant) -> Variant:
	if v is Array:
		return (v as Array).map(func(x): return dec(x))
	if not v is Dictionary:
		return v
	var d: Dictionary = v
	if d.size() == 1:
		var k: String = str(d.keys()[0])
		var a: Variant = d[k]
		match k:
			"@xf":
				return xf_of(a)
			"@v3":
				return Vector3(float(a[0]), float(a[1]), float(a[2]))
			"@v2":
				return Vector2(float(a[0]), float(a[1]))
			"@c":
				return Color(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
			"@pv3":
				return _v3s(a)
			"@pi":
				return _ints(a)
			"@pf":
				return PackedFloat32Array((a as Array).map(func(x): return float(x)))
			"@ps":
				return PackedStringArray((a as Array).map(func(x): return str(x)))
			"@pb":
				return PackedByteArray((a as Array).map(func(x): return int(x)))
			"@var":
				return str_to_var(str(a))
	var out := {}
	for k in d:
		out[k] = dec(d[k])
	return out


static func xf_arr(t: Transform3D) -> Array:
	return [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]


static func xf_of(a: Variant) -> Transform3D:
	if not a is Array or (a as Array).size() < 12:
		return Transform3D.IDENTITY
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))
