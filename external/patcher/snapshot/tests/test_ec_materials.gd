extends TestCase
## ECurve materials (scripts/world/ecurve/ec_materials.gd; design §5): every empire zone and building slot an id with a
## permanent number, the table row's layout round-trips, the palettes are the empires' LOOKS, the shader compiles
## with the table and the palette as its uniforms, and CosmosWarm draws it at the title.

const MAT := preload("res://scripts/world/ecurve/ec_materials.gd")


func test_every_zone_and_slot_numbered() -> void:
	check_eq(MAT.EMPIRE_ZONES.size(), 15, "empire.gdshader's 15 zones")
	check_eq(MAT.BUILDING_SLOTS.size(), 26, "building.gdshader's 26 slots")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAT.IDS_PATH))
	var ids: Dictionary = d["ids"]
	var seen := {}
	for id in ["default"] + MAT.EMPIRE_ZONES + MAT.BUILDING_SLOTS:
		check(ids.has(id), "%s in material_ids.json" % id)
		var n := MAT.number_of(id)
		check_eq(n, int(ids.get(id, -1)), "%s: its number" % id)
		check(n < MAT.USER_FROM, "%s: a game number (< 4096)" % id)
		check(not seen.has(n), "%s: its own number" % id)
		seen[n] = true
		check_eq(MAT.id_of(n), id, "%s: back from its number" % id)
	# the file's numbers are unique and the game's under 4096
	var nums := {}
	for k in ids:
		check(not nums.has(int(ids[k])), "material_ids.json: %s's number unique" % k)
		nums[int(ids[k])] = true
		check(int(ids[k]) < MAT.USER_FROM, "material_ids.json: %s under 4096" % k)
	# EmpireKit's zone numbers and CosmosTown's slots map in order
	check_eq(MAT.zone_id(EmpireKit.STEEL), "empire.steel", "EmpireKit.STEEL")
	check_eq(MAT.zone_id(EmpireKit.ACCENT2), "empire.second", "EmpireKit.ACCENT2")
	check_eq(MAT.slot_id(CosmosTown.ROOF), "building.roof", "CosmosTown.ROOF")
	check_eq(MAT.slot_id(CosmosTown.LAWN), "building.lawn", "CosmosTown.LAWN")
	check_eq(MAT.slot_id(25), "building.lit_window", "slot 25")


func test_user_ids_from_4096() -> void:
	var a := MAT.number_of("test.mine_%d" % Time.get_ticks_usec())
	check(a >= MAT.USER_FROM, "a new id from 4096 up (%d)" % a)
	var b := MAT.number_of("test.mine2_%d" % Time.get_ticks_usec())
	check(b > a, "the next one after it")
	check(FileAccess.file_exists(MAT.USER_IDS), "kept in the user's file")


func test_row_round_trip() -> void:
	check_eq(MAT.BASE + MAT.MAX_LAYERS * MAT.LAYER_TEXELS, MAT.ROW, "64 texels: 8 base + 8 layers x 7")
	var d := MAT.material("test.stack", [
		MAT.solid("p:accent", 0.4, 0.2, 0.0),
		{"kind": "noise", "on": true, "blend": "multiply", "opacity": 0.5, "channels": ["albedo", "rough", "height"],
			"color": Color(0.25, 0.5, 0.75), "color2": "p:steel", "params": {"type": 1.0, "scale": 3.0, "octaves": 4.0, "lo": 0.1, "hi": 0.9, "rough": 0.7, "metal": 0.0},
			"mask": {"kind": "circle", "invert": true, "params": [0.5, 0.25]}},
		{"kind": "frieze", "on": false, "blend": "overlay", "opacity": 1.0, "channels": ["albedo"], "color": "p:frieze_ink",
			"color2": "p:frieze_ground", "params": {"index": 2.0, "repeats": 12.0}, "mask": null}],
		"glass", {"albedo": "p:main", "metal": 0.3, "rough": 0.25, "emit": 1.5, "alpha": 0.4, "emit_color": Color(1, 0.5, 0)},
		{"sway": true, "clean": true})
	var r := MAT.row_of(d)
	check_eq(r.size(), MAT.ROW * 4, "a row: 64 texels x 4")
	var back := MAT.def_of_row("test.stack", r)
	check_eq(back["family"], "glass", "family")
	check_eq(back["flags"], {"sway": true, "clean": true}, "flags")
	check_eq(back["base"]["albedo"], "p:main", "base albedo: a palette slot")
	check(absf(float(back["base"]["alpha"]) - 0.4) < 1e-6, "base alpha")
	check((back["base"]["emit_color"] as Color).is_equal_approx(Color(1, 0.5, 0)), "base emission colour")
	check_eq((back["layers"] as Array).size(), 3, "3 layers")
	var n: Dictionary = back["layers"][1]
	check_eq(n["kind"], "noise", "layer 2's kind")
	check_eq(n["blend"], "multiply", "its blend")
	check_eq(n["channels"], ["albedo", "rough", "height"], "its channels")
	check((n["color"] as Color).is_equal_approx(Color(0.25, 0.5, 0.75)), "its literal colour")
	check_eq(n["color2"], "p:steel", "its palette colour")
	check(absf(float(n["params"]["octaves"]) - 4.0) < 1e-6 and absf(float(n["params"]["rough"]) - 0.7) < 1e-6, "its 7 params")
	check_eq(n["mask"]["kind"], "circle", "its mask")
	check(bool(n["mask"]["invert"]), "its mask inverted")
	check(not bool(back["layers"][2]["on"]), "layer 3 off")
	check_eq(back["layers"][2]["color"], "p:frieze_ink", "layer 3's colour")
	# twice through: identical
	check_eq(MAT.row_of(back), r, "the row again from what it read")
	# the table holds a defined material's row, and a redefinition rewrites it in place
	var tex := MAT.table()
	check(tex != null and tex.get_width() == MAT.ROW, "the table: 64 wide")
	var num := MAT.number_of("empire.main")
	check(tex.get_height() > num, "the table: a row for empire.main")
	check_eq(MAT.table_row(num), MAT.row_of(MAT.def_of("empire.main")), "empire.main's row")
	var mine := MAT.material("empire.main", [MAT.solid(Color(0, 1, 0))])
	MAT.define(mine)
	check(MAT.table() == tex, "the same texture after a redefinition")
	check_eq(MAT.table_row(num), MAT.row_of(mine), "redefined: its row rewritten")
	MAT.define(MAT.builtin("empire.main"))


func test_palette_per_empire() -> void:
	for emp in EmpireKit.LOOKS:
		var L: Dictionary = EmpireKit.LOOKS[emp]
		var m := MAT.palette_mat(emp, "hull")
		var ek := EmpireKit.mat("hull", emp)
		check(m == MAT.palette_mat(emp, "hull"), "%s: one shared material" % emp)
		check(m.get_shader_parameter("ec_table") == MAT.table(), "%s: the table on it" % emp)
		for pair in [["p_main", "cream"], ["p_accent", "red"], ["p_second", "accent2"], ["p_iron", "iron"], ["p_steel", "steel"],
				["p_gold", "gold"], ["p_lamp", "amber"], ["p_emblem_ground", "emblem_ground"], ["p_emblem_ink", "emblem_ink"],
				["p_frieze_ground", "frieze_ground"], ["p_frieze_ink", "frieze_ink"]]:
			check_eq(m.get_shader_parameter(pair[0]), ek.get_shader_parameter(pair[1]), "%s: %s as EmpireKit's %s" % [emp, pair[0], pair[1]])
		check_eq(int(m.get_shader_parameter("emblem")), int(L["emblem"]), "%s: emblem" % emp)
		check_eq(int(m.get_shader_parameter("frieze")), int(L["frieze"]), "%s: frieze" % emp)
		check(is_equal_approx(float(m.get_shader_parameter("wear")), float(L["wear"])), "%s: wear" % emp)
	var ins := MAT.palette_mat("athens", "inside")
	check(is_equal_approx(float(ins.get_shader_parameter("wear")), float(EmpireKit.LOOKS["athens"]["wear"]) * 0.35), "inside: cleaner")
	check_eq(float(ins.get_shader_parameter("inside")), 1.0, "inside: no mirror metal")
	var st := MAT.palette_mat("sparta", "station")
	check(is_equal_approx(float(st.get_shader_parameter("panel")), float(EmpireKit.LOOKS["sparta"]["panel"]) * 4.0), "station: plates at its scale")
	check(is_equal_approx(float(st.get_shader_parameter("flood")), 0.45), "station: floodlit")
	check_eq(MAT.palette_mat("minoa", "glass").shader.resource_path, MAT.GLASS_PATH, "glass: the see-through shader")
	check(MAT.is_glass("empire.glass") and not MAT.is_glass("empire.main"), "glass by family")


func test_shader_compiles() -> void:
	for path in [MAT.SHADER_PATH, MAT.GLASS_PATH]:
		var sh: Shader = load(path)
		check(sh != null, "%s loads" % path)
		if sh == null:
			continue
		var names := []
		for u in sh.get_shader_uniform_list():
			names.append(u["name"])
		# (the uniform list comes from the shader's parse: a shader that doesn't compile lists nothing)
		for n in ["ec_table", "noise_tex", "p_main", "p_frieze_ink", "emblem", "frieze", "wear", "inside", "glow"]:
			check(names.has(n), "%s: uniform %s" % [path.get_file(), n])
	var m := MAT.palette_mat("minoa")
	check(m.shader != null and m.shader.get_mode() == Shader.MODE_SPATIAL, "a spatial material")


func test_warmed_at_the_title() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/world/models/cosmos_warm.gd")
	check(src.contains("_ecurve"), "CosmosWarm draws the ECurve shader")
	check(src.contains("ec_materials.gd"), "with its palettes")


# --- track M: every material defined, every kind, palettes, face assignment, the user's file ------------------------

const ECK := preload("res://scripts/world/ecurve/ec_kit.gd")
const ECO_ := preload("res://scripts/world/ecurve/ec_object.gd")


## A definition's colours are literal or palette slots the shader has.
func _colours_ok(d: Dictionary, what: String) -> void:
	var cs := [(d["base"] as Dictionary).get("albedo"), (d["base"] as Dictionary).get("emit_color")]
	for L: Dictionary in d["layers"]:
		cs.append(L.get("color"))
		cs.append(L.get("color2"))
	for c in cs:
		if c is String and (c as String).begins_with("p:"):
			check(MAT.PALETTE.has((c as String).substr(2)), "%s: palette slot %s known" % [what, c])


func test_every_game_id_defined() -> void:
	var ids: Array = MAT.EMPIRE_ZONES + MAT.BUILDING_SLOTS
	for id in MAT.all_ids():
		if id.begins_with("char."):
			ids.append(id)
	check(ids.size() > 41 + 100, "the characters' materials numbered too (%d ids)" % ids.size())
	for id: String in ids:
		var d := MAT.builtin(id)
		check_eq(d["id"], id, "%s: its id" % id)
		check(not (d["layers"] as Array).is_empty(), "%s: a stack of layers" % id)
		check((d["layers"] as Array).size() <= MAT.MAX_LAYERS, "%s: 8 layers at most" % id)
		check(MAT.number_of(id) < MAT.USER_FROM, "%s: a game number" % id)
		_colours_ok(d, id)
		for L: Dictionary in d["layers"]:
			check(MAT.KINDS.has(L["kind"]), "%s: kind %s known" % [id, L["kind"]])
			check(MAT.BLENDS.has(L["blend"]), "%s: blend %s known" % [id, L["blend"]])
		var back := MAT.def_of_row(id, MAT.row_of(d))
		check_eq(MAT.row_of(back), MAT.row_of(d), "%s: its row round-trips" % id)
	# the empires' painted plates: seams on the palette's panels and wear; the roundel an emblem; the frieze a frieze
	var kinds := func(id: String) -> Array: return (MAT.builtin(id)["layers"] as Array).map(func(L): return L["kind"])
	check(kinds.call("empire.main").has("grid") and kinds.call("empire.main").has("wear"), "empire.main: seams + wear")
	check_eq(MAT.builtin("empire.main")["layers"][0]["color"], "p:main", "empire.main: solid p:main")
	check(kinds.call("empire.roundel").has("emblem"), "empire.roundel: an emblem")
	check(kinds.call("empire.frieze").has("frieze"), "empire.frieze: a frieze")
	check(bool(MAT.builtin("empire.banner")["flags"].get("sway", false)), "empire.banner: sways")
	check(kinds.call("building.stone").has("ashlar"), "building.stone: cut stone")
	check(kinds.call("building.wall").has("plaster"), "building.wall: plaster")
	check(kinds.call("building.flame").has("flame"), "building.flame: a flame")
	check(MAT.is_glass("building.water"), "building.water: see-through")
	# characters: clean, the recolour ones palette slots
	var arm := MAT.builtin("char.aut_armor")
	check(bool(arm["flags"].get("clean", false)), "char.aut_armor: clean")
	check_eq(arm["layers"][0]["color"], "p:main", "char.aut_armor: the palette's main (recoloured)")
	check(float(MAT.builtin("char.aut_glow")["layers"][0]["params"]["emit"]) > 0.5, "char.aut_glow: glows")
	check(not kinds.call("char.aut_armor").has("wear"), "characters: no wear")


func test_every_kind_round_trips() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for kind: String in MAT.KINDS:
		if kind == "":
			continue
		check(MAT.PARAMS.has(kind) and (MAT.PARAMS[kind] as Array).size() <= 7, "%s: up to 7 params" % kind)
		check(MAT.DEFAULTS.has(kind) and MAT.KIND_LOOK.has(kind), "%s: defaults and a look" % kind)
		for k in MAT.PARAMS[kind]:
			check((MAT.DEFAULTS[kind] as Dictionary).has(k), "%s: a default for %s" % [kind, k])
		var params := {}
		for k in MAT.PARAMS[kind]:
			params[k] = snappedf(rng.randf_range(-2.0, 5.0), 0.25)
		var mk: String = MAT.MASK_KINDS[rng.randi() % MAT.MASK_KINDS.size()]
		var L := MAT.layer(kind, params, {"blend": MAT.BLENDS[rng.randi() % MAT.BLENDS.size()], "opacity": 0.75,
			"channels": ["albedo", "metal", "height"], "color": "p:gold", "color2": Color(0.25, 0.5, 1.0), "mask": MAT.mask(mk, 0.5, -1.25, true)})
		var d := MAT.material("test." + kind, [L, MAT.layer(kind)])
		var back := MAT.def_of_row(d["id"], MAT.row_of(d))
		var b: Dictionary = back["layers"][0]
		check_eq(b["kind"], kind, "%s: kind" % kind)
		check_eq(b["blend"], L["blend"], "%s: blend" % kind)
		check(is_equal_approx(float(b["opacity"]), 0.75), "%s: opacity" % kind)
		check_eq(b["channels"], ["albedo", "metal", "height"], "%s: channels" % kind)
		check_eq(b["color"], "p:gold", "%s: colour A a slot" % kind)
		check((b["color2"] as Color).is_equal_approx(Color(0.25, 0.5, 1.0)), "%s: colour B literal" % kind)
		for k in MAT.PARAMS[kind]:
			check(is_equal_approx(float(b["params"][k]), float(params[k])), "%s: param %s" % [kind, k])
		check_eq(b["mask"]["kind"], mk, "%s: mask kind" % kind)
		check(bool(b["mask"]["invert"]) and is_equal_approx(float(b["mask"]["params"][1]), -1.25), "%s: mask params" % kind)
		var b2: Dictionary = back["layers"][1]
		for k in MAT.PARAMS[kind]:
			check(is_equal_approx(float(b2["params"][k]), float(MAT.DEFAULTS[kind][k])), "%s: default %s" % [kind, k])
		check_eq(MAT.row_of(back), MAT.row_of(d), "%s: the row again" % kind)


func test_shader_has_every_kind() -> void:
	var src := FileAccess.get_file_as_string("res://shaders/world/ecurve/ec_layers.gdshaderinc")
	for i in range(1, MAT.KINDS.size()):
		check(src.contains("kind == %d)" % i), "ec_layers: kind %d (%s) evaluated" % [i, MAT.KINDS[i]])
	for mk: String in MAT.MASK_KINDS:
		check(src.contains("k == %d)" % MAT.KINDS.find(mk)), "ec_layers: mask %s" % mk)
	for path in [MAT.SHADER_PATH, MAT.GLASS_PATH]:
		var sh: Shader = load(path)
		var names := []
		for u in sh.get_shader_uniform_list():
			names.append(u["name"])
		# (the dummy renderer parses the whole shader - every include: a shader that doesn't compile lists nothing)
		for n in ["ec_table", "noise_tex", "p_main", "t_ashlar", "t_band", "t_gilt", "sway", "flood", "blocks", "marble", "panel"]:
			check(names.has(n), "%s: uniform %s (it compiles)" % [path.get_file(), n])
	# a material with every kind at once (8 a material): defined, its rows in the table
	var kinds: Array = MAT.KINDS.slice(1)
	var at := 0
	while at < kinds.size():
		var L := []
		for k in kinds.slice(at, at + MAT.MAX_LAYERS):
			L.append(MAT.layer(k))
		var d := MAT.material("test.all_%d" % at, L)
		MAT.define(d)
		check_eq(MAT.table_row(MAT.number_of(d["id"])), MAT.row_of(d), "kinds %d..: in the table" % at)
		at += MAT.MAX_LAYERS


func test_town_and_character_palettes() -> void:
	for town: String in CosmosTown.LOOKS:
		if town == "":
			continue
		var m := MAT.palette_mat(town, "town")
		var tl: Array = CosmosTown.LOOKS[town]
		for i in MAT.PALETTE.size():
			var c: Color = m.get_shader_parameter("p_" + MAT.PALETTE[i])
			check(c.is_equal_approx(Color(tl[i][0], tl[i][1], tl[i][2]).srgb_to_linear()), "%s town: slot %s = LOOKS[%d] (as CosmosTown.material)" % [town, MAT.PALETTE[i], i])
		check_eq(int(m.get_shader_parameter("t_band")), int(CosmosTown.BANDS.get(town, 0)), "%s town: its band" % town)
	check_eq(float(MAT.palette_mat("mycenae", "town").get_shader_parameter("t_cyclopean")), 1.0, "Mycenae: great blocks")
	check_eq(MAT.palette_mat("minoa", "town_glass").shader.resource_path, MAT.GLASS_PATH, "a town's water: the glass shader")
	var pals: Dictionary = MAT.char_table()["palettes"]
	check(pals.has("athenian") and pals.has("minoan"), "the skins' palettes")
	var ath := MAT.palette_mat("athenian", "char")
	var a: Array = pals["athenian"]["main"]
	check((ath.get_shader_parameter("p_main") as Color).is_equal_approx(Color(a[0], a[1], a[2])), "athenian: AUT_Armor's colour on p_main")
	check(not MAT.palette_choices().is_empty(), "palettes to preview with")


func test_char_materials_current() -> void:
	var out := []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/ec_char_materials.py"), "--check"], out, true)
	if code == -1:
		return   # (no python here)
	check_eq(code, 0, "data/ecurve/char_materials.json current with the skins (python3 tools/ec_char_materials.py)")


func test_assign_faces() -> void:
	var o: Dictionary = ECK.box("b", Vector3.ONE, Transform3D.IDENTITY, {"mats": PackedStringArray(["empire.main"]), "level": 0})
	var nf := (o["f"] as PackedInt32Array).size() / 4
	check_eq(nf, 6, "a box: 6 faces")
	var before := o.duplicate(true)
	var a := MAT.assign_faces(o, [1, 3], "empire.accent")
	check_eq(o, before, "the object given isn't changed (an undo keeps it)")
	check_eq(ECO_.validate(a), "", "still valid")
	check_eq(MAT.faces_using(a, "empire.accent"), PackedInt32Array([1, 3]), "faces 1, 3 wear it")
	check_eq(MAT.used_ids(a), PackedStringArray(["empire.main", "empire.accent"]), "two materials")
	var b := MAT.assign_faces(a, [0, 2, 4, 5], "empire.accent")
	check_eq(b["mats"], PackedStringArray(["empire.accent"]), "a slot no face uses dropped")
	check_eq((b["fm"] as PackedInt32Array).size(), 6, "fm a face each")
	check_eq(MAT.faces_using(b, "empire.accent").size(), 6, "every face")
	var c := MAT.replace(b, "empire.accent", "building.wall")
	check_eq(c["mats"], PackedStringArray(["building.wall"]), "replaced")
	var d := MAT.assign_faces({"f": o["f"], "p": o["p"]}, [5, 99, -1], "empire.gold")
	check_eq(d["mats"], PackedStringArray(["default", "empire.gold"]), "no mats yet: default, then the new one")
	check_eq(MAT.faces_using(d, "empire.gold"), PackedInt32Array([5]), "out of range ignored")


func test_mine_json_round_trip() -> void:
	var d := MAT.material("mine.test_rt", [MAT.layer("noise", {"scale": 2.5}), MAT.layer("emblem", {}, {"mask": MAT.mask("circle", 0.3, 0.02)})],
		"opaque", {"albedo": Color(0.2, 0.4, 0.6), "emit_color": "p:lamp"}, {"clean": true})
	var j := MAT.to_json(d)
	var text := JSON.stringify(j)
	check(not text.contains("Color("), "JSON-safe")
	var back := MAT.of_json(JSON.parse_string(text))
	check_eq(MAT.row_of(back), MAT.row_of(d), "the definition back from JSON")
	MAT.define(d)
	check(MAT.mine_ids().has("mine.test_rt"), "listed as the user's")
	var path := "user://test_ec_mine.json"
	check_eq(MAT.save_mine(path), OK, "written")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check((saved["materials"] as Array).any(func(m): return m["id"] == "mine.test_rt"), "in the file")
	MAT.undefine("mine.test_rt")
	check(not MAT.mine_ids().has("mine.test_rt"), "gone")


## Many workers asking the registry at once (the first look-ups included): no crash, the same answers as one thread.
func test_registry_safe_on_workers() -> void:
	var MESH: GDScript = load("res://scripts/world/ecurve/ec_mesher.gd")
	var ids: PackedStringArray = MAT.all_ids()
	if Engine.has_meta("ec_char_mats"):
		Engine.remove_meta("ec_char_mats")   # (the char table made again by the workers themselves)
	var out := []
	out.resize(16)
	var job := func(i: int) -> void:
		var got := {}
		for id in ids:
			got[id] = [MESH.number_of(id), MESH.family_of(id), MAT.is_glass(id)]
		got["chars"] = MAT.char_table().size()
		out[i] = got
	var t := WorkerThreadPool.add_group_task(job, 16, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(t)
	for i in 16:
		check(out[i] is Dictionary and out[i] == out[0], "worker %d saw the same registry" % i)
	check(int(out[0][ids[0]][0]) == MAT.number_of(ids[0]), "and the same numbers as the main thread")


## Workers asking for numbers and definitions while the table is filled again and again: no crash (2026-12-24: one now and
## then in a pirate camp - the table's rows read by workers as the main thread put more in).
func test_table_filled_while_workers_ask() -> void:
	var ids: PackedStringArray = MAT.all_ids()
	MAT.table()
	var stop := [false]
	var asked := []
	asked.resize(6)
	asked.fill(0)
	var t := WorkerThreadPool.add_group_task(func(i: int) -> void:
		while not stop[0]:
			for id in ids:
				MAT.number_of(id)
			if i == 0:
				MAT._rebuild()
			asked[i] += 1, 6, 6, true)
	for k in 12:
		MAT._rebuild()
		await tree.process_frame
	stop[0] = true
	WorkerThreadPool.wait_for_group_task_completion(t)
	check(asked.min() > 0 or OS.get_processor_count() < 7, "every worker asked (%s)" % str(asked))
	check(MAT._written.size() >= ids.size(), "every row in the table (%d of %d)" % [MAT._written.size(), ids.size()])
