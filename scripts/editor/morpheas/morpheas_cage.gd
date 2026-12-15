extends RefCounted
## A generated ship made of spline cages in the scene (the user, 2026-12-10: "convert the entire asset spaceship to use
## the new ecurves conversion workflow ... delete its old parts and replace them with the new ones"): its design built
## again with ship_cage.gd's recorder (each primitive the fewest points that keep its shape, each face its zone's
## material and colour - nothing sampled, nothing grey), its layers grouped by kind under one top layer named after
## the asset, each part's objects named as its reference mesh was; every reference mesh and every older "Converted"
## object taken out. No class_name (loaded by path).

const MECM := preload("res://scripts/editor/morpheas/morpheas_ecm.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const HULLS := "res://scripts/world/models/empire_hulls.gd"


## The design of the ship Morpheas shows (ctx: {emp, params} - its adapter's) recorded as spline cages: EmpireHulls'
## design dictionary, its "ecm" the model. Main thread or a worker (every ship is a spline cage now).
static func design(c: Dictionary) -> Dictionary:
	var s: GDScript = load(HULLS)
	var k: Dictionary = s.get_script_constant_map()
	var emp := str(c.get("emp", "minoa"))
	var params: Dictionary = c.get("params", {})
	var size := str(params.get("size", "small"))
	var big := size == "big" or size in ["shuttle", "trader", "freighter", "hauler"]
	var reach := float(k.get("BIG", 40.0) if big else k.get("SMALL", 13.0))
	if not size in ["small", "big"]:
		reach = CosmosHull.size_of(size, emp) * 11.0
	var v := clampi(int(str(params.get("design", "1"))) - 1, 0, int(k.get("VARIANTS", 2)) - 1)
	var dz: Dictionary = s.call("design", emp, big, v, reach, AssetProps.values(s, params), true)
	return dz


## design()'s "ecm" named and grouped as the scene has it (pure data - also run on the build's worker): each layer and object
## named by its part's label (`labels`: {part: name} - the references' own), the objects smoothed, grouped under `title`.
static func prepare(ecm: Dictionary, title: String, labels := {}) -> void:
	for l: Dictionary in ecm.get("layers", []):
		var part := "hull" if str(l["id"]) == "body" else str(l["id"]).trim_prefix("part:")
		var lab := str(labels.get(part, AssetParts.label_of((load(HULLS) as GDScript).get_script_constant_map().get("PARTS", []), part)))
		l["name"] = lab
		var os: Array = l.get("objects", [])
		for o: Dictionary in os:
			o["name"] = lab if os.size() == 1 else "%s %s" % [lab, str(o.get("name", ""))]
			o["gen"] = ""
			smooth_auto(o)
	ECM.group_by_kind(ecm, title)


## The title the ships' cages are grouped under (an empire's size class).
static func title_of(emp: String, params: Dictionary) -> String:
	return "%s ships - %s" % [{"minoa": "Minoan", "athens": "Athenian", "sparta": "Spartan", "mycenae": "Mycenaean", "ionia": "Ionian",
		"cyclades": "Cycladic", "pirates": "Pirate"}.get(emp, str(emp).capitalize()), str(params.get("size", "small")).capitalize()]


## The scene's ship (editor `ed` - the ECurves editor; its model holds the reference) made of the cages of `ecm`
## (design()'s "ecm"), titled `title`: the references and older conversions out, the new layers in. Their nodes.
static func replace(ed: Node, ecm: Dictionary, title: String) -> Array:
	var r := MECM.ensure_root(ed)
	if r == null:
		return []
	var labels := {}   # (each part's name as its reference mesh had it)
	var refs: Array = []
	for mi in (ed.model as Node).find_children("*", "MeshInstance3D", true, false):
		if r.is_ancestor_of(mi):
			continue
		if MECM.is_reference(mi) or mi.has_meta("asset_part"):
			refs.append(mi)
			if mi.has_meta("asset_part") and not labels.has(str(mi.get_meta("asset_part"))):
				labels[str(mi.get_meta("asset_part"))] = str(mi.name)
	for mi in refs:
		MECM._drop_ref(mi)
	var ids := {}   # (an earlier run of this: its objects, wherever they went - the layers it made left empty)
	for l: Dictionary in ecm.get("layers", []):
		for o: Dictionary in l.get("objects", []):
			ids[str(o["id"])] = true
	for ln in MECM.tree_layers(r):
		for mi in MECM.objects(ln):
			if ids.has(str(MECM.eco(mi).get("id", ""))):
				mi.get_parent().remove_child(mi)
				mi.queue_free()
	var gone := true
	while gone:
		gone = false
		for ln in MECM.tree_layers(r):
			var lid := str(MECM.info(ln).get("id", ""))
			if not ln.is_queued_for_deletion() and ln.get_parent() and (lid.contains("/") or lid.begins_with("part:") or lid.begins_with("group:")) \
					and MECM.objects(ln).is_empty() and MECM.sublayers(ln).is_empty():
				ln.get_parent().remove_child(ln)
				ln.queue_free()
				gone = true
	for ln in MECM.tree_layers(r):   # (older conversions, an earlier run of this, the empty default layer)
		if not is_instance_valid(ln) or ln.is_queued_for_deletion():
			continue
		var id := str(MECM.info(ln).get("id", ""))
		if id == "converted" or id == "asset" or (id == "body" and MECM.parent_layer(ln) == null and MECM.unit_objects(ln).is_empty()):
			if ln.get_parent():
				ln.get_parent().remove_child(ln)
			ln.queue_free()
	prepare(ecm, title, labels)
	var have := {}   # (ids the scene's own layers already use - your "Body": the new ones renamed, never filed under them)
	for ln in MECM.tree_layers(r):
		if is_instance_valid(ln) and not ln.is_queued_for_deletion():
			have[str(MECM.info(ln).get("id", ""))] = true
	var ren := {}
	for l: Dictionary in ecm.get("layers", []):
		var id := str(l["id"])
		if have.has(id):
			var k := 2
			while have.has("%s~%d" % [id, k]):
				k += 1
			ren[id] = "%s~%d" % [id, k]
			have[ren[id]] = true
	for l: Dictionary in ecm.get("layers", []):
		l["id"] = ren.get(str(l["id"]), str(l["id"]))
		if str(l.get("parent", "")) != "":
			l["parent"] = ren.get(str(l["parent"]), str(l["parent"]))
	var made: Array = []
	for l: Dictionary in ecm.get("layers", []):
		var ln := MECM.add_layer(r, l)
		for o: Dictionary in l.get("objects", []):
			made.append(MECM.add_object(ln, o))
	MECM.check(ed)
	return made


## Points, faces and objects of `ecm` by kind (a part's id without its instance: "engines", "fittings", "body"...).
static func counts(ecm: Dictionary) -> Dictionary:
	var out := {}
	for l: Dictionary in ecm.get("layers", []):
		var kind := str(l.get("part", "")).get_slice("#", 0)
		if kind == "":
			kind = str(l["id"])
		if not out.has(kind):
			out[kind] = {"points": 0, "faces": 0, "objects": 0}
		for o: Dictionary in l.get("objects", []):
			out[kind]["points"] += (o["p"] as PackedVector3Array).size()
			out[kind]["faces"] += (o["f"] as PackedInt32Array).size() / 4
			out[kind]["objects"] += 1
	return out


## Object `o`'s curved edges whose handles are the ones the loop gives (Catmull-Rom through its neighbours - what the
## recorder computed) made Smooth (AUTO: the handles follow the points as they move, none drawn to drag) rather than
## Freestyle (handles of their own, drawn on a picked vertex - the user, 2026-12-10: "why is that?"). The shape is
## unchanged. In place; how many edges changed.
static func smooth_auto(o: Dictionary) -> int:
	return (load("res://scripts/world/models/ship_cage.gd") as GDScript).get_script_constant_map()["MCage"].smooth_auto(o)
