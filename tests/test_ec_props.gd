extends TestCase
## The vehicles and props as ECurve quad cages (props_ec.gd - track D4; switched by the Engine meta "props_ec", off by
## default): the hover barge and its stop, the farm vehicles, the cargo loader, the cargo arm, the container, the crate,
## the equipment and the weapons, the loot pouch, the waystone (and CustomAssets' {"model"} contract) - each made as
## valid quad cages, every object neutral, its layers the ones it declares (LAYERS), and every contract the game reads
## (keys, sizes, decks, parts, bones, joints, the meshes' bounds and format) as the old build gives it.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const PEC := preload("res://scripts/world/models/props_ec.gd")
const BARGE := "res://scripts/world/looks/hover_barge_look.gd"
const FARM := "res://scripts/world/looks/farm_hover_look.gd"
const LOADER := "res://scripts/world/looks/loader_look.gd"
const ARM := "res://scripts/world/looks/cargo_arm_look.gd"
const BOX := "res://scripts/world/looks/container_look.gd"
const EQUIP := "res://scripts/world/looks/equipment_look.gd"
const WEAPON := "res://scripts/world/looks/weapon_look.gd"
const LOOT := "res://scripts/world/looks/loot_look.gd"
const STONE := "res://scripts/world/assets/waystone.gd"


func teardown() -> void:
	PEC.set_ec(false)


## `look`'s build both ways: [old, ec].
func _both(path: String, seed := 0, params := {}) -> Array:
	PEC.set_ec(false)
	var old: Dictionary = load(path).call("build", seed, params.duplicate(true))
	PEC.set_ec(true, false)
	var ec: Dictionary = load(path).call("build", seed, params.duplicate(true))
	PEC.set_ec(false)
	return [old, ec]


func _aabb(v: Variant) -> AABB:
	if v is Mesh:
		return (v as Mesh).get_aabb()
	var vs: PackedVector3Array = (v as Array)[Mesh.ARRAY_VERTEX]
	if vs.is_empty():
		return AABB()
	var b := AABB(vs[0], Vector3.ZERO)
	for p in vs:
		b = b.expand(p)
	return b


func _tris(v: Variant) -> int:
	if v is Mesh:
		var n := 0
		for s in (v as Mesh).get_surface_count():
			var a: Array = (v as ArrayMesh).surface_get_arrays(s)
			n += ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		return n
	var a: Array = v
	return ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3


## The same mesh contract: the bounds within `tol` m, the same channels (index or not, custom data), drawn.
func _same_mesh(a: Variant, b: Variant, tag: String, tol := 0.02) -> void:
	var ba := _aabb(a)
	var bb := _aabb(b)
	check(ba.position.distance_to(bb.position) <= tol and ba.end.distance_to(bb.end) <= tol, "%s: bounds %s vs %s" % [tag, ba, bb])
	check(_tris(b) > 0, "%s: drawn (%d triangles, old %d)" % [tag, _tris(b), _tris(a)])
	if a is Array and b is Array:
		for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX, Mesh.ARRAY_CUSTOM0]:
			check((a[ch] == null) == (b[ch] == null), "%s: channel %d as before" % [tag, ch])
		var nv := (b[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for ch in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
			if b[ch] != null:
				check(b[ch].size() == nv, "%s: channel %d a value a vertex" % [tag, ch])
		if b[Mesh.ARRAY_CUSTOM0] != null:
			check((b[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).size() == nv * 4, "%s: CUSTOM0 four floats a vertex" % tag)


## Every non-mesh value of the old build's the same in the new (Dictionaries and Arrays deep), the meshes alike.
func _same(old: Variant, ec: Variant, tag: String) -> void:
	if old is Mesh or (old is Array and (old as Array).size() == Mesh.ARRAY_MAX and (old as Array)[Mesh.ARRAY_VERTEX] is PackedVector3Array):
		_same_mesh(old, ec, tag)
		return
	if old is Dictionary:
		check(ec is Dictionary, "%s: a Dictionary" % tag)
		if not ec is Dictionary:
			return
		for k in old:
			if str(k) == "clasp_from":   # (a vertex index: its own meaning - the first of the clasp's - tested by itself)
				continue
			check((ec as Dictionary).has(k), "%s: has %s" % [tag, k])
			if (ec as Dictionary).has(k):
				_same(old[k], ec[k], "%s.%s" % [tag, k])
		return
	if old is Array:
		check(ec is Array and (ec as Array).size() == (old as Array).size(), "%s: %d items" % [tag, (old as Array).size()])
		if ec is Array and (ec as Array).size() == (old as Array).size():
			for i in (old as Array).size():
				_same(old[i], ec[i], "%s[%d]" % [tag, i])
		return
	check(typeof(old) == typeof(ec) and str(old) == str(ec), "%s: %s (was %s)" % [tag, str(ec).left(60), str(old).left(60)])


## The cage: every object valid, neutral; the layers its look's LAYERS. [objects, faces].
func _cage(r: Dictionary, path: String, tag: String) -> Array:
	check(r.get("model") is Dictionary, "%s: its model (ECM)" % tag)
	if not r.get("model") is Dictionary:
		return [0, 0]
	var m: Dictionary = r["model"]
	check(PEC.check(m) == "", "%s: valid neutral quad cages (%s)" % [tag, PEC.check(m)])
	var L: Variant = (load(path) as GDScript).get_script_constant_map().get("LAYERS")
	check(L is Array, "%s: LAYERS declared" % tag)
	if L is Array:
		check(PEC.layers_ok(m, L) == "", "%s: %s" % [tag, PEC.layers_ok(m, L)])
	check((m["layers"] as Array).size() > 0 and str(m["layers"][0]["id"]) == "body", "%s: a body layer first" % tag)
	var objs := 0
	var faces := 0
	for l: Dictionary in m["layers"]:
		for o: Dictionary in l["objects"]:
			objs += 1
			faces += ECO.face_count(o)
	check(faces > 0, "%s: %d faces in %d objects" % [tag, faces, objs])
	return [objs, faces]


func _pair(path: String, seed: int, params: Dictionary, tag: String) -> Array:
	var b := _both(path, seed, params)
	check(not (b[0] as Dictionary).has("model"), "%s: the old build as it was (no model)" % tag)
	_same(b[0], b[1], tag)
	_cage(b[1], path, tag)
	return b


func test_off_by_default() -> void:
	check(not PEC.USE_EC, "props_ec: off until approved")
	check(not PEC.use_ec(), "props_ec: off now")
	check(not (load(BARGE).call("build", 0, {}) as Dictionary).has("model"), "the barge as before")


func test_barge_and_stop() -> void:
	_pair(BARGE, 3, {}, "barge")
	_pair(BARGE, 0, {"part": "stop"}, "stop")


func test_farm_vehicles() -> void:
	for kind in ["tiller", "harvester", "sprayer", "loader"]:
		_pair(FARM, 5, {"kind": kind}, kind)


func test_loader_parts() -> void:
	var b := _pair(LOADER, 0, {}, "loader")
	var ids: Array = (b[1]["model"]["layers"] as Array).map(func(L): return str(L["id"]))
	check(ids == ["body", "glow", "part:clamp#F", "part:clamp#R"], "loader: body, its plumes + its two clamps (%s)" % str(ids))
	for L: Dictionary in b[1]["model"]["layers"]:
		if str(L["id"]).begins_with("part:"):
			check((L["pivot"] as Dictionary).has("moves"), "loader: %s moves" % L["id"])


func test_cargo_arm_parts() -> void:
	var b := _pair(ARM, 0, {"runway": [6.0, 0.2]}, "arm")
	var ids: Array = (b[1]["model"]["layers"] as Array).map(func(L): return str(L["id"]))
	for want in ["body", "part:runway", "part:stage#0", "part:stage#2", "part:trolley#1", "part:spreader", "part:jaws#p", "part:jaws#n", "part:cable#3"]:
		check(want in ids, "arm: layer %s" % want)
	check(b[0]["housing"] != b[1]["housing"], "arm: the cages' cache kept apart from the old")


## The light effects' shapes (design §13): a "glow" layer of quads, the arrays as the old SurfaceTool's.
func test_glow_cages() -> void:
	for c: Array in [[BARGE, {}, "glow"], [BARGE, {"part": "stop"}, "glow"], [FARM, {"kind": "tiller"}, "glow"],
			[FARM, {"kind": "sprayer"}, "glow"], [LOADER, {}, "plumes"]]:
		var b := _both(str(c[0]), 1, c[1])
		var tag := "%s %s" % [str(c[0]).get_file().get_basename(), str(c[1])]
		var L: Array = (b[1]["model"]["layers"] as Array).filter(func(l): return str(l["id"]) == "glow")
		check(L.size() == 1 and (L[0]["objects"] as Array).size() > 0 and str(L[0].get("part", "")) == "", "%s: a still glow layer" % tag)
		if L.size() == 1:
			for o: Dictionary in L[0]["objects"]:
				check(ECO.validate(o) == "" and Array(o["mats"]) == ["fx.glow"], "%s: valid quads in fx.glow" % tag)
		var g_old: Variant = b[0][c[2]]
		var g_ec: Variant = b[1][c[2]]
		check(_tris(g_ec) >= _tris(g_old) and _tris(g_ec) <= _tris(g_old) * 6, "%s: drawn (%d triangles, old %d)" % [tag, _tris(g_ec), _tris(g_old)])
		if g_old is Array:   # (its light: as bright at the pads, nothing at the tips)
			var mx := func(a: Array) -> float:
				var m := 0.0
				for col: Color in a[Mesh.ARRAY_COLOR]:
					m = maxf(m, col.a)
				return m
			check(absf(float(mx.call(g_old)) - float(mx.call(g_ec))) < 0.01, "%s: its brightest as before" % tag)


## The cages the game makes on the main thread come from workers (props_ec.soon): the old look drawn meanwhile, never
## a frame's build - the loader, a container, a crate, an equipment look, the cargo arm's parts.
func test_main_thread_builds_on_workers() -> void:
	PEC.set_ec(true, false)
	var HL: GDScript = load("res://scripts/world/station/hover_loader.gd")
	var first: Dictionary = HL.look_of()
	check(not first.has("model"), "loader: the old look while its cages are made")
	PEC.soon_now("loader|ec", func(): return null)
	check((HL.look_of() as Dictionary).has("model"), "loader: the cages once made")
	var m0: ArrayMesh = load(BOX).call("mesh_of", 2)
	check(not m0.has_meta("ec_objects"), "container: the old mesh while it's made")
	PEC.soon_now("container|ec2", func(): return null)
	check((load(BOX).call("mesh_of", 2) as ArrayMesh).has_meta("ec_objects"), "container: the cage once made")
	var c0 := EmpireKit.crate_mesh(false)
	check(not c0.has_meta("ec_objects"), "crate: the old mesh while it's made")
	PEC.soon_now("crate|ecfalse", func(): return null)
	check(EmpireKit.crate_mesh(false).has_meta("ec_objects"), "crate: the cage once made")
	var RIG: GDScript = load("res://scripts/world/models/equip_rig.gd")
	RIG.call("forget")
	var l0: Dictionary = RIG.call("look_of", "player", "crested_helmet")
	check(not l0.has("model"), "equipment: the old look while it's made")
	PEC.soon_now("equip|player|crested_helmet", func(): return null)
	check((RIG.call("look_of", "player", "crested_helmet") as Dictionary).has("model"), "equipment: the cage once made")
	PEC.set_ec(false)
	check(not (HL.look_of() as Dictionary).has("model"), "switched off: the old loader again")
	RIG.call("forget")


func test_container_and_crate() -> void:
	for s in 3:
		_pair(BOX, s, {}, "container %d" % s)
	PEC.set_ec(true, false)
	var ec_arr: Array = load(BOX).call("arrays_of", 1)
	PEC.soon_now("crate|ectrue", func(): return PEC.crate(true))
	var ec_crate := EmpireKit.crate_mesh(true)
	PEC.set_ec(false)
	var old_arr: Array = load(BOX).call("arrays_of", 1)
	var old_crate := EmpireKit.crate_mesh(true)
	_same_mesh(old_arr, ec_arr, "container arrays")
	_same_mesh(old_crate, ec_crate, "crate")
	check(ec_crate.has_meta("ec_objects") and not old_crate.has_meta("ec_objects"), "crate: the cage's own mesh")
	var m := PEC.model("crate", [["body", "Crate", ec_crate]])
	check(PEC.check(m) == "", "crate: valid neutral quads (%s)" % PEC.check(m))


func test_equipment() -> void:
	var EQ: GDScript = load(EQUIP)
	for item in ["bronze_helmet", "crested_helmet", "visor_helmet", "bronze_vambraces", "plated_vambraces", "buckler_field", "aegis_field"]:
		for w in ["player", ""]:
			var fit: Dictionary = EQ.get_script_constant_map()["FIT"].get(w, EQ.get_script_constant_map()["FIT"][""])
			var b := _pair(EQUIP, 0, {"item": item, "fit": fit}, "%s/%s" % [item, w])
			for p: Dictionary in b[1]["parts"]:
				check(not p.has("ec"), "%s: no recorder left in its parts" % item)


func test_weapons() -> void:
	for item in ["bolt_pistol", "plasma_pistol", "marksman_rifle", "labrys", "storm_labrys", "dory_spear", "lightning_spear"]:
		var b := _pair(WEAPON, 0, {"item": item}, item)
		var pieces: Array = (b[1]["parts"] as Array).map(func(p): return str(p["piece"]))
		var layers: Array = (b[1]["model"]["layers"] as Array).map(func(L): return str(L["id"]))
		check(layers.size() == pieces.size(), "%s: a layer a piece (%s / %s)" % [item, layers, pieces])


func test_loot() -> void:
	for p in [{}, {"clasp_shape": 2, "pin": 0.03, "segments": 15, "wear": 0.5}, {"clasp_shape": 1, "slump": 0.2, "dye": 2}]:
		var b := _pair(LOOT, 0, p, "loot %s" % str(p))
		check(int(b[1]["clasp_from"]) > 0 and int(b[1]["clasp_from"]) < (b[1]["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size(),
			"loot: the clasp's vertices after the sack's")
		check(str(b[1]["model"]["layers"][1]["id"]) == "part:clasp", "loot: the clasp a layer")
		check((_front(b[0]["arrays"]) > 0.5) == (_front(b[1]["arrays"]) > 0.5) and absf(_front(b[0]["arrays"]) - _front(b[1]["arrays"])) < 0.1, "loot: its triangles turned as before (%.3f / %.3f)" % [_front(b[0]["arrays"]), _front(b[1]["arrays"])])


## The share of triangles whose winding agrees with their normals (Godot's clockwise fronts).
func _front(a: Array) -> float:
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
	var good := 0
	for t in I.size() / 3:
		var n := (V[I[t * 3 + 1]] - V[I[t * 3]]).cross(V[I[t * 3 + 2]] - V[I[t * 3]])
		if n.dot(N[I[t * 3]] + N[I[t * 3 + 1]] + N[I[t * 3 + 2]]) < 0.0:
			good += 1
	return float(good) / maxf(1.0, I.size() / 3.0)


func test_waystone_and_custom_assets() -> void:
	var S: GDScript = load(STONE)
	for split in [false, true]:
		PEC.set_ec(false)
		var old := CustomAssets.make(S, 4, {"_split": split})
		PEC.set_ec(true, false)
		var ec := CustomAssets.make(S, 4, {"_split": split})
		PEC.set_ec(false)
		check(not old.has("error") and not ec.has("error"), "waystone: built (%s)" % str(ec.get("error", "")))
		if old.has("error") or ec.has("error"):
			continue
		check((old["surfaces"] as Array).size() == (ec["surfaces"] as Array).size(), "waystone split=%s: its surfaces" % split)
		var all_old: Array = (old["surfaces"] as Array).map(func(s): return s["arrays"])
		var all_ec: Array = (ec["surfaces"] as Array).map(func(s): return s["arrays"])
		_same_mesh(PEC.concat(all_old), PEC.concat(all_ec), "waystone split=%s" % split, 0.03)
		if split:
			check(str(old["joints"]) == str(ec["joints"]), "waystone: its joints as before")
		check(ec.get("model") is Dictionary and PEC.check(ec["model"]) == "", "waystone: its model")
		_cage({"model": ec["model"]}, STONE, "waystone")
	# A build that returns only {"model"}: meshed by CustomAssets (design §3.2).
	PEC.set_ec(true, false)
	var only_model := {"model": (CustomAssets.make(S, 4, {}) as Dictionary)["model"]}
	PEC.set_ec(false)
	var made := CustomAssets.make(_ModelOnly.new(only_model).get_script(), 0, {})
	check(not made.has("error"), "a model-only build: made (%s)" % str(made.get("error", "")))
	var sfs: Array = CustomAssets.model_surfaces(only_model["model"])
	check(sfs.size() >= 2, "a model-only build: the body + its parts' surfaces (%d)" % sfs.size())
	check(sfs.any(func(s): return s.has("part")), "a model-only build: its moving parts placed")


## (A stand-in look returning only a model - static build reads the meta it's handed through Engine.)
class _ModelOnly extends RefCounted:
	func _init(m: Dictionary) -> void:
		Engine.set_meta("_ec_props_model", m)

	static func build(_seed: int, _params: Dictionary) -> Dictionary:
		return {"model": (Engine.get_meta("_ec_props_model") as Dictionary)["model"], "size": 2.0}


func test_bench() -> void:
	var cases := [[BARGE, {}], [FARM, {"kind": "harvester"}], [LOADER, {}], [ARM, {"h": 2.3}], [BOX, {}],
		[EQUIP, {"item": "crested_helmet"}], [WEAPON, {"item": "marksman_rifle"}], [LOOT, {"wear": 0.1}], [STONE, {"_split": true}]]
	var lines: Array = []
	for c: Array in cases:
		var t := [0, 0]
		for on in [false, true]:
			PEC.set_ec(on, false)
			var t0 := Time.get_ticks_usec()
			if str(c[0]) == STONE:
				CustomAssets.make(load(c[0]), 2, c[1])
			elif str(c[0]) == BOX:
				load(c[0]).call("_make", 2)
			else:
				load(c[0]).call("build", 7, c[1].duplicate())
			t[int(on)] = Time.get_ticks_usec() - t0
		lines.append("%s %.1f ms -> %.1f ms" % [str(c[0]).get_file().get_basename(), t[0] / 1000.0, t[1] / 1000.0])
	PEC.set_ec(false)
	print("ec_props bench (old -> cages): " + ", ".join(lines))
	check(true, "bench")
