extends TestCase
## The looks of the space monsters and of the sea's animals: each monster one mesh (CosmosMonster.Body) carrying what
## its shader paints from - where on the body (UV), what it's made of (hide, scales, eyes, bone, fins... a number in
## CUSTOM0's last channel beside the sway group) - with real eyes, within a budget of triangles and built quickly;
## the fish, ray, eel and jellyfish (UnderwaterLook) with their eyes and fins marked for underwater_life.gdshader.

# (the triangles of each before the looks were redone: the new ones stay within twice that)
const WAS := {"void_leviathan": 5982, "cetus": 4822, "charybdis": 10166, "skylla": 11508, "hydra": 18912,
	"cerberus": 8916, "chimera": 6768, "echidna": 5784, "minotaur": 3828}
const SEA_WAS := {"fish": 190, "ray": 466, "eel": 480, "jelly": 280}
const MATS := 10   # (CosmosMonster.Body's kinds of surface: HIDE .. WET)


func _monster(kind: String) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var out: Dictionary = CosmosMonster.Body.make(kind, 400.0, Color(0.5, 1.0, 0.5), 3)
	out["ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	return out


func test_monsters_one_mesh_with_painted_surfaces() -> void:
	for kind in CosmosMonster.KINDS:
		var out := _monster(kind)
		var mesh: ArrayMesh = out["mesh"]
		check_eq(mesh.get_surface_count(), 1, "%s: one surface (one draw)" % kind)
		var a := mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		check(a[Mesh.ARRAY_TEX_UV] != null and (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() == vs.size(), "%s: a UV a vertex" % kind)
		check(a[Mesh.ARRAY_COLOR] != null and (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() == vs.size(), "%s: a colour a vertex" % kind)
		var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
		check_eq(c0.size(), vs.size() * 4, "%s: sway + material a vertex" % kind)
		if c0.size() != vs.size() * 4:
			continue
		var tris := idx.size() / 3
		check(tris <= int(WAS[kind]) * 4, "%s: within 4x its old triangles - the cages at level 1, LodKit thins them (%d of %d)" % [kind, tris, int(WAS[kind]) * 4])
		check(tris > int(WAS[kind]), "%s: more of a shape than it was (%d)" % [kind, tris])
		check_lt(float(out["ms"]), 3000.0 * patience(1), "%s: built quickly (cages meshed one after another)" % kind)
		var seen := {}
		var bad := 0
		var eyes := 0
		for i in vs.size():
			var w := int(c0[i * 4 + 3] + 0.5)
			var m := w / 8
			if m < 0 or m >= MATS or not vs[i].is_finite() or absf(ns[i].length() - 1.0) > 0.05:
				bad += 1
			seen[m] = true
			if m == CosmosMonster.Body.EYE:
				eyes += 1
		check_eq(bad, 0, "%s: every vertex finite, its normal a unit, its material a known one" % kind)
		if kind != "charybdis":   # (the maw: a ring of teeth, no eyes)
			check(eyes >= 20, "%s: eyes of their own surface (%d vertices)" % [kind, eyes])
		check(seen.size() >= 3, "%s: several kinds of surface on it (%d)" % [kind, seen.size()])
		check((out["spheres"] as Array).size() >= 4, "%s: its hit shape kept (%d spheres)" % [kind, (out["spheres"] as Array).size()])


func test_monster_eyes_carry_their_own_axis() -> void:
	# An eye's UV.x runs 0 (back) to 1 (the pupil's pole): the shader's iris and slit pupil are drawn round the pole.
	var out := _monster("hydra")
	var a := (out["mesh"] as ArrayMesh).surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var lo := 9.0
	var hi := -9.0
	for i in uv.size():
		if int(c0[i * 4 + 3] + 0.5) / 8 == CosmosMonster.Body.EYE:
			lo = minf(lo, uv[i].x)
			hi = maxf(hi, uv[i].x)
	check(lo >= -0.001 and lo < 0.2, "the eyes' backs at 0 (%.2f)" % lo)
	check(hi > 0.8 and hi <= 1.001, "the pupils' poles at 1 (%.2f)" % hi)


func test_monster_shader_and_warm_up() -> void:
	var names := []
	for u in CosmosMonster.SHADER.get_shader_uniform_list():
		names.append(u["name"])
	for n in ["scale", "glow_color", "charge", "flash", "speed"]:
		check(names.has(n), "the shader's %s" % n)
	# (the scrap CosmosWarm draws at the title: the real mesh's channels, so its pipeline is the game's)
	var wm := CosmosMonster.warm_mesh()
	var fmt := wm.surface_get_format(0)
	for f in [Mesh.ARRAY_FORMAT_NORMAL, Mesh.ARRAY_FORMAT_COLOR, Mesh.ARRAY_FORMAT_TEX_UV, Mesh.ARRAY_FORMAT_CUSTOM0]:
		check(fmt & f != 0, "the warm-up mesh's channel %d" % f)
	var real := (_monster("minotaur")["mesh"] as ArrayMesh).surface_get_format(0)
	for f in [Mesh.ARRAY_FORMAT_NORMAL, Mesh.ARRAY_FORMAT_COLOR, Mesh.ARRAY_FORMAT_TEX_UV, Mesh.ARRAY_FORMAT_CUSTOM0]:
		check(real & f != 0, "a monster's channel %d" % f)


func _design() -> Dictionary:
	var sh := PlanetShape.new()
	sh.look = {"land_mid": Color(0.3, 0.45, 0.25), "land_low": Color(0.7, 0.65, 0.5)}
	return UnderwaterLook.design_of(sh, 3)


func _marks(arrays: Array) -> Dictionary:
	# (what a sea animal's vertices say they are: UV2.y - 0 skin, 1 fin, 2 eye, 3+ patterned skin)
	var out := {"skin": 0, "fin": 0, "eye": 0, "pattern": 0, "bad": 0, "tris": 0, "verts": 0}
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	out["verts"] = vs.size()
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	out["tris"] = ((idx as PackedInt32Array).size() if idx != null else vs.size()) / 3
	var uv2: Variant = arrays[Mesh.ARRAY_TEX_UV2]
	if uv2 == null or (uv2 as PackedVector2Array).size() != vs.size():
		out["bad"] = vs.size()
		return out
	for u in (uv2 as PackedVector2Array):
		if u.y < -0.01 or u.y > 6.0:
			out["bad"] += 1
		elif u.y < 0.5:
			out["skin"] += 1
		elif u.y < 1.5:
			out["fin"] += 1
		elif u.y < 2.5:
			out["eye"] += 1
		else:
			out["pattern"] += 1
	return out


func test_sea_animals_marked_for_their_shader() -> void:
	var dz := _design()
	var all := {"ray": dz["ray"]["arrays"], "eel": dz["eel"]["arrays"], "jelly": dz["jelly"]["arrays"]}
	for i in (dz["fish"] as Array).size():
		all["fish%d" % i] = dz["fish"][i]["arrays"]
	for id in all:
		var m := _marks(all[id])
		var kind: String = "fish" if id.begins_with("fish") else id
		check_eq(int(m["bad"]), 0, "%s: every vertex marked" % id)
		check(int(m["tris"]) <= int(SEA_WAS[kind]) * 2, "%s: within twice its old triangles (%d)" % [id, int(m["tris"])])
		if kind == "jelly":
			check(int(m["verts"]) < int(m["tris"]) * 2, "the jellyfish's bell smooth (shared vertices: %d for %d triangles)" % [int(m["verts"]), int(m["tris"])])
			continue
		check(int(m["eye"]) >= 8, "%s: eyes (%d vertices)" % [id, int(m["eye"])])
		check(int(m["fin"]) >= 6, "%s: fins (%d vertices)" % [id, int(m["fin"])])
		check(int(m["skin"]) + int(m["pattern"]) > int(m["fin"]), "%s: more body than fin" % id)
	# (the same sea twice: the same animals - the looks draw the same random numbers)
	var again := _design()
	check((dz["eel"]["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array) == (again["eel"]["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array), "the same eel from the same seed")
	check_eq(float(dz["jelly"]["size"]), float(again["jelly"]["size"]), "the same jellyfish from the same seed")


func test_sea_material_per_kind() -> void:
	for kind in 4:
		var mat := UnderwaterLook.life_material(kind, 1.0, 0.0)
		check(mat.shader == UnderwaterLook.LIFE, "kind %d: the sea life's shader" % kind)
		check_eq(int(mat.get_shader_parameter("kind")), kind, "kind %d set" % kind)
