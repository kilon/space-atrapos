extends TestCase
## The creatures and monsters as ECurve quad cages (creature_ec.gd - track D6; switched by the Engine meta
## "creature_ec"): every kit's mesh turned into valid, neutral quad cages (grids smooth, their caps quads; hand-made parts
## flat), laid out in layers a part, the bones' weights per point summing to 1 - and the arrays given back keeping every
## contract: the channels, the bones, the parts' names, the joints.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const CEC := preload("res://scripts/world/life/creature_ec.gd")


## Every object valid, quads, neutral, its weights (if any) summing to 1: "" or what's wrong.

## (The game builds plain meshes; these tests are of the cages - ec_edited.gd: on, as in Morpheas.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func _cages_ok(objs: Array, tag: String) -> String:
	var bad: Array = []
	for e: Variant in objs:
		var o: Dictionary = e[0] if e is Array else e
		var err := ECO.validate(o)
		if err != "":
			bad.append("%s: %s" % [o["id"], err])
		if int(o.get("state", 0)) != ECO.NEUTRAL:
			bad.append("%s: not neutral" % o["id"])
		var ww: PackedFloat32Array = o.get("ww", PackedFloat32Array())
		for i in range(0, ww.size(), 4):
			var s := ww[i] + ww[i + 1] + ww[i + 2] + ww[i + 3]
			if absf(s - 1.0) > 1e-4:
				bad.append("%s: point %d's weights sum to %f" % [o["id"], i / 4, s])
				break
		if bad.size() > 4:
			break
	return "" if bad.is_empty() else "%s: %s" % [tag, str(bad)]


func _points(objs: Array) -> int:
	var n := 0
	for e: Variant in objs:
		n += ((e[0] if e is Array else e)["p"] as PackedVector3Array).size()
	return n


func test_shapes_are_quad_cages() -> void:
	var keys := ["ball:8", "limb:8:2", "cone:6", "eye:10", "torso:hoof:14", "torso:serpent:14:0.35:0.3:3.0", "torso:grub:10",
		"skull:beast:14", "skull:dragon:14", "djaw:12", "muzzle:canine:10", "neck:8:2:3", "ear:pointed:6", "blade:4", "crest:4",
		"tail:brush:8", "wing:moth:8", "wing:ray:8", "wing:bird:8", "shell:12", "cap:10", "shroom:8", "ribbon:8", "shard:5",
		"vent:10", "leaf:8", "tentacle:8", "horn:spiral:8:0.80:0.04:1.00", "antler:6:1.0", "leg:hoof:hind:lo:8:0.1200:1.1450",
		"leg:bird:hind:lo:8:0.1:1.0", "leg:paw:fore:lo:8:0.1:1.0", "leg:insect:fore:up:6:0.05:0.5"]
	for k: String in keys:
		var s := CreatureMesh.shape(k)
		check(s.size() > 5 and not (s[5] as Array).is_empty(), "%s: its cages" % k)
		if s.size() <= 5:
			continue
		var err := _cages_ok(s[5], k)
		check(err == "", err if err != "" else k)
		var v: PackedVector3Array = s[0]
		var c: PackedColorArray = s[3]
		var uv: PackedVector2Array = s[2]
		var n: PackedVector3Array = s[1]
		var ix: PackedInt32Array = s[4]
		check(v.size() > 0 and c.size() == v.size() and uv.size() == v.size() and n.size() == v.size() and ix.size() % 3 == 0, "%s: its channels" % k)


## Arrays' bones and weights: every vertex's weights summing to 1.
func _weights_ok(arr: Array, tag: String) -> void:
	var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var bad := 0
	for i in range(0, w.size(), 4):
		if absf(w[i] + w[i + 1] + w[i + 2] + w[i + 3] - 1.0) > 1e-3:
			bad += 1
	check(bad == 0 and w.size() == (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4, "%s: every vertex's weights sum to 1 (%d don't)" % [tag, bad])


## A skinned kit (CosmosFox / CosmosMammoth): its parts' cages valid, in layers a part, the parts' names the same on a second build.
func _rigged(kit: GDScript, tag: String) -> void:
	var old: Dictionary = kit.build_parts({})
	var t0 := Time.get_ticks_usec()
	var ec: Dictionary = kit.build_parts({})
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	check(ec.has("ecm"), "%s: its model" % tag)
	if not ec.has("ecm"):
		return
	var objs: Array = []
	var lids: Array = []
	for L: Dictionary in ec["ecm"]["layers"]:
		lids.append(L["id"])
		objs.append_array(L["objects"])
	var err := _cages_ok(objs, tag)
	check(err == "", err if err != "" else tag)
	check("body" in lids, "%s: a body layer (%s)" % [tag, str(lids)])
	var on: Array = (old["surfaces"] as Array).map(func(e): return str(e[0]))
	var en: Array = (ec["surfaces"] as Array).map(func(e): return str(e[0]))
	on.sort()
	en.sort()
	check_eq(en, on, "%s: the same parts" % tag)
	check_eq(ec["joints"], old["joints"], "%s: the same joints" % tag)
	for e: Array in ec["surfaces"]:
		_weights_ok(e[1], "%s %s" % [tag, e[0]])
	print("  %s: %d objects, %d layers, %d points, built in %.0f ms" % [tag, objs.size(), lids.size(), _points(objs), ms])


func test_fox() -> void:
	_rigged(CosmosFox, "fox")


func test_mammoth() -> void:
	_rigged(CosmosMammoth, "mammoth")


## An unskinned kit (CosmosDragonfly / CosmosAeromanta): its parts' cages valid, the parts' names the same on a second build.
func _plain_kit(kit: GDScript, tag: String) -> void:
	var old: Dictionary = kit.build_parts({})
	var t0 := Time.get_ticks_usec()
	var ec: Dictionary = kit.build_parts({})
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	check(ec.has("ecm"), "%s: its model" % tag)
	if not ec.has("ecm"):
		return
	var objs: Array = []
	for L: Dictionary in ec["ecm"]["layers"]:
		objs.append_array(L["objects"])
	var err := _cages_ok(objs, tag)
	check(err == "", err if err != "" else tag)
	var on: Array = (old["surfaces"] as Array).map(func(e): return "%s|%d" % [e[0], e[2]])
	var en: Array = (ec["surfaces"] as Array).map(func(e): return "%s|%d" % [e[0], e[2]])
	on.sort()
	en.sort()
	check_eq(en, on, "%s: the same parts" % tag)
	check_eq(ec["joints"], old["joints"], "%s: the same joints" % tag)
	print("  %s: %d objects, %d points, built in %.0f ms" % [tag, objs.size(), _points(objs), ms])


func test_dragonfly() -> void:
	_plain_kit(CosmosDragonfly, "dragonfly")


func test_aeromanta() -> void:
	_plain_kit(CosmosAeromanta, "aeromanta")


## Arrays as a kit gives them: their channels' sizes agree.
func _arrays_ok(arr: Array, tag: String) -> void:
	var n := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var bad: Array = []
	for slot in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if arr[slot] != null and arr[slot].size() != n:
			bad.append(slot)
	if arr[Mesh.ARRAY_CUSTOM0] != null and arr[Mesh.ARRAY_CUSTOM0].size() % maxi(n, 1) != 0:
		bad.append("custom0")
	check(n > 0 and bad.is_empty() and (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() % 3 == 0, "%s: its arrays (%d vertices; bad %s)" % [tag, n, str(bad)])


func test_monsters() -> void:
	for kind: String in CosmosMonster.KINDS:
		var b := CosmosMonster.Body.new()
		b.rng.seed = 7
		b.build_parts(kind, 300.0, Color(0.4, 1.0, 0.5), {})
		var by: Dictionary = b.by_part()
		check(b.has_meta("ec"), "%s: made cages" % kind)
		if not b.has_meta("ec"):
			continue
		var r: Dictionary = b.get_meta("ec")
		var err := _cages_ok(r["objects"], kind)
		check(err == "", err if err != "" else kind)
		_arrays_ok(r["arrays"], kind)
		var ids: Array = b.ids.duplicate()
		ids.sort()
		var got: Array = by.keys()
		got.sort()
		check_eq(got, ids, "%s: its parts by the same names" % kind)
		var ecm := b.ec_model(kind)
		check((ecm["layers"] as Array).any(func(L): return str(L["id"]) == "body"), "%s: a body layer" % kind)
		var st: Dictionary = r["stats"]
		check(int(st["points"]) < int(st["dense_verts"]), "%s: fewer points than vertices (%d vs %d)" % [kind, st["points"], st["dense_verts"]])
		print("  %s: %d objects, %d faces, %d points (dense %d), %d us  %s" % [kind, st["objects"], st["faces"], st["points"], st["dense_verts"], st["us"], str({"grids": st["grids"], "failed": st["grid_failed"], "tr": st["thinned_rows"], "ts": st["thinned_sides"], "loose_pts": st.get("loose_points", 0)})])
		var made := CosmosMonster.Body.make(kind, 300.0, Color(0.4, 1.0, 0.5), 7)
		check((made["mesh"] as ArrayMesh).get_surface_count() == 1, "%s: the game's mesh" % kind)


func test_sea_and_sky() -> void:
	var w := SkyWhaleLook.build(3, {"species": 1})
	_arrays_ok(w["arrays"], "sky whale")
	var a := ArachneLook.build(2, {})
	_arrays_ok(a["arrays"], "arachne's web")
	var sp := ArachneLook.spider(2, {"frame": 1})
	_arrays_ok(sp["arrays"], "arachne")
	_arrays_ok(ArachneLook.cocoon(3), "cocoon")
	var FL: GDScript = load("res://scripts/world/looks/fish_look.gd")
	for s: String in (FL.get_script_constant_map()["LOOKS"] as Dictionary).keys():
		var f: Dictionary = FL.build(1, {"species": s})
		_arrays_ok(f["arrays"], s)
		var objs: Array = []
		for L: Dictionary in (f["ecm"] as Dictionary).get("layers", []):
			objs.append_array(L["objects"])
		check(not objs.is_empty(), "%s: its cages" % s)
		var err := _cages_ok(objs, s)
		check(err == "", err if err != "" else s)
	var KL: GDScript = load("res://scripts/world/looks/kraken_look.gd")
	var k: Dictionary = KL.build(5)
	for part in ["body", "arm", "tentacle"]:
		_arrays_ok(k[part], "kraken " + part)
	var GW: GDScript = load("res://scripts/world/looks/glowworm_look.gd")
	var gs: Dictionary = GW.ec_shapes()
	for part in ["worm", "thread", "bead"]:
		_arrays_ok(gs[part]["arrays"], "glow-worm's " + part)
		var err := _cages_ok(gs[part]["objects"], part)
		check(err == "", err if err != "" else part)
