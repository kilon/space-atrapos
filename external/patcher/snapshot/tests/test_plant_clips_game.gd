extends TestCase
## The plants' wind clips the game plays (scripts/world/life/plant_clips.gd): the clip baked per species into a small
## texture, the game's meshes carrying the species' row, a changed clip a different texture, a changed file read again.

const PC := preload("res://scripts/world/life/plant_clips.gd")
const PR := preload("res://scripts/world/life/plant_rig.gd")
const CC := preload("res://scripts/world/life/creature_clips.gd")

var _mod := ""
var _ids: Array = []



## (The game builds plain meshes; the clips are baked from Morpheas's rig of the cages - ec_edited.gd: on.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func teardown() -> void:
	EditTarget.mod_id = ""
	for id in _ids:
		CC.refresh(id)
		Stage3D.forget_clips(id)
	if _mod != "":
		Mods.remove(_mod)
		_mod = ""


func _save(id: String, a: Animation) -> void:
	if _mod == "":
		_mod = Mods.create("t")
	EditTarget.mod_id = _mod
	if not _ids.has(id):
		_ids.append(id)
	var dir := Mods.files_dir(_mod) + "art/%s_3d/clips/" % id
	DirAccess.make_dir_recursive_absolute(dir)
	check_eq(ResourceSaver.save(a, dir + "wind.tres"), OK, "%s wind saved" % id)
	CC.refresh(id)


## The default clip with every key turned by `ang` about X (a bigger or other sway).
func _bent(species: String, ang: float) -> Animation:
	var d: Dictionary = PR.build(species)
	var a: Animation = PR.wind_clip(d["bones"], float(d["stiff"]), float(d["sway"]))
	for t in a.get_track_count():
		for k in a.track_get_key_count(t):
			var q: Quaternion = a.track_get_key_value(t, k)
			a.track_set_key_value(t, k, Quaternion(Vector3.RIGHT, ang) * q)
	return a


func _peak(design: String) -> float:
	var m := 0.0
	for f in PC.F:
		for b in PC.W:
			m = maxf(m, PC.sample(design, f, b).length())
	return m


func test_default_bake_matches_the_shaders_sway() -> void:
	var prof: Dictionary = PC.bake("olive")
	check(not prof.is_empty(), "olive baked")
	var rows: PackedFloat32Array = prof["rows"]
	check_eq(rows.size(), PC.BLOCK * PC.W * 3, "the texture's size")
	var d: Dictionary = PR.build("olive")
	var top := 0.0
	var ana := 0.0
	for f in PC.F:
		var o := (f * PC.W + PC.W - 1) * 3
		top = maxf(top, Vector2(rows[o], rows[o + 2]).length())
		var t := float(f) / PC.F * float(prof["len"])
		ana = maxf(ana, PR.sway_at(float(prof["h"]), t, float(d["stiff"]), float(d["sway"])).length())
	check(top > 0.001, "the crown sways (%.4f m)" % top)
	check(top > ana * 0.4 and top < ana * 2.0, "as the shader does: %.3f against %.3f m" % [top, ana])
	for i in PC.W * 3:
		check(is_equal_approx(rows[i], rows[PC.F * PC.W * 3 + i]), "the loop closes")
		if not is_equal_approx(rows[i], rows[PC.F * PC.W * 3 + i]):
			break


func test_game_meshes_carry_the_species_row() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for name in ["olive", "oak", "cypress", "turf", "daisy"]:
		var sp: Dictionary = CosmosFlora._species(name, rng, PR.FLORA_LOOK, "ocean")
		PC.pack(sp)
		var row := PC.row_of(name)
		check(row > 0, "%s has a row" % name)
		var lists: Array = [sp["arrays"]]
		if sp.has("lods"):
			for e: Array in sp["lods"]:
				lists.append(e[0])
		var bad := 0
		var n := 0
		for arr: Array in lists:
			for uv: Vector2 in (arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array):
				var u := PC.unpack(uv.y)
				n += 1
				if int(u.x) != row or u.y < -0.01 or u.y > 40.0:
					bad += 1
		check(n > 0 and bad == 0, "%s: every vertex of %d has its row and a sway height (%d bad)" % [name, n, bad])


func test_an_edited_clip_gives_another_texture() -> void:
	var before := PC.bake("olive")
	var edited := PC.bake("olive", _bent("olive", 0.5))
	var diff := 0.0
	for i in (before["rows"] as PackedFloat32Array).size():
		diff += absf(before["rows"][i] - edited["rows"][i])
	check(diff > 0.05, "the bent clip moves the plant otherwise (%.3f)" % diff)
	_save("plant_olive", _bent("olive", 0.5))
	check(PC.bake_now("olive"), "the saved clip baked into the atlas")
	check(_peak("olive") > 0.0, "and the atlas holds it")
	check_eq(PC.rows_hl()[PC.row_of("olive")].y, 6.0, "its loop (s) is in the row's header")
	var s0 := PC.sample("olive", 10, PC.W - 1)
	check(s0.distance_to(Vector3(edited["rows"][(10 * PC.W + PC.W - 1) * 3], edited["rows"][(10 * PC.W + PC.W - 1) * 3 + 1], edited["rows"][(10 * PC.W + PC.W - 1) * 3 + 2])) < 0.01, "the atlas texel is the bake")


func test_reload_when_the_file_changes() -> void:   # (frames pass: the worker's build asks the main thread for things)
	var planet := Node.new()
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar flora = []\nvar _flora_mat = ShaderMaterial.new()\nvar _leaf_mat = ShaderMaterial.new()\n"
	gs.reload()
	planet.set_script(gs)
	planet.set("flora", [{"design": "olive"}])
	_save("plant_olive", _bent("olive", 0.5))
	PC._baked.clear()
	PC._next_ms = 0
	var st := CC.stamp("plant_olive")
	var peak0 := 0.0
	for i in 3000:
		PC._next_ms = 0
		PC.tick(planet)
		if int(PC._baked.get("olive", -1)) == st:
			break
		await tree.process_frame
	check_eq(int(PC._baked.get("olive", -1)), st, "the worker baked the saved clip")
	peak0 = _peak("olive")
	PC._next_ms = 0
	PC.tick(planet)
	check((planet.get("_flora_mat") as ShaderMaterial).get_shader_parameter("clip_tex") == PC.atlas(), "the atlas is on the planet's material")
	# the file written again (a bigger bend): noticed, baked again, another peak
	var path := Mods.files_dir(_mod) + "art/plant_olive_3d/clips/wind.tres"
	check_eq(ResourceSaver.save(_bent("olive", 1.2), path), OK, "rewritten")
	CC._next.clear()
	check(CC.stamp("plant_olive") > st, "the changed file is noticed")
	var st2 := CC.stamp("plant_olive")
	for i in 3000:
		PC._next_ms = 0
		PC.tick(planet)
		if int(PC._baked.get("olive", -1)) == st2:
			break
		await tree.process_frame
	check_eq(int(PC._baked.get("olive", -1)), st2, "baked again")
	check(absf(_peak("olive") - peak0) > 0.0001, "and the atlas changed (%.4f -> %.4f)" % [peak0, _peak("olive")])
	planet.free()
