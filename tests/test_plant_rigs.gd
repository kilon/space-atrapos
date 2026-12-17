extends TestCase
## Plants as ECurve objects by part on a skeleton (scripts/world/life/plant_rig.gd): every species' Morpheas entry opens
## as named objects in layers, each bound to a bone of its rig; the Animation editor lists the plants, each with its
## skeleton, skinned parts and a looping "wind" clip.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const PR := preload("res://scripts/world/life/plant_rig.gd")



## (The game builds plain meshes; Morpheas, ECurve cages - ec_edited.gd: on, as Morpheas does when it opens.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func test_every_species_has_parts_and_a_rig() -> void:
	var n := 0
	for sp in CosmosFlora.KIND_OF.keys():
		n += 1
		var d: Dictionary = PR.build(str(sp))
		check(not d.is_empty(), "%s: a rig" % sp)
		if d.is_empty():
			continue
		var bones: Array = d["bones"]
		var names := {}
		for i in bones.size():
			var b: Dictionary = bones[i]
			check(not names.has(b["name"]), "%s: bone name %s once" % [sp, b["name"]])
			names[b["name"]] = i
			check((i == 0 and int(b["parent"]) == -1) or (int(b["parent"]) >= 0 and int(b["parent"]) < i), "%s: bone %s's parent comes before it" % [sp, b["name"]])
		var objs := 0
		var ids := {}
		var bad: Array = []
		for L: Dictionary in d["ecm"]["layers"]:
			check(str(L["name"]) != "", "%s: a layer named" % sp)
			for o: Dictionary in L["objects"]:
				objs += 1
				if ids.has(o["id"]):
					bad.append("%s twice" % o["id"])
				ids[o["id"]] = true
				if str(o["name"]) == "" or str(o["name"]).begins_with("body/"):
					bad.append("%s not named" % o["id"])
				var err := ECO.validate(o)
				if err != "":
					bad.append("%s: %s" % [o["id"], err])
				var bound := PackedStringArray()
				if str(o.get("bone", "")) != "":
					bound.append(str(o["bone"]))
				elif o.get("wb") is PackedInt32Array:
					bound = o["bones"]
					var wb: PackedInt32Array = o["wb"]
					var ww: PackedFloat32Array = o["ww"]
					for i in wb.size() / 4:
						var sum := 0.0
						for k in 4:
							sum += ww[i * 4 + k]
							if wb[i * 4 + k] >= bound.size():
								bad.append("%s: a weight past its bones" % o["id"])
								break
						if absf(sum - 1.0) > 0.001:
							bad.append("%s: weights sum %.3f" % [o["id"], sum])
							break
				if bound.is_empty():
					bad.append("%s: not bound to a bone" % o["id"])
				for bn in bound:
					if not names.has(bn):
						bad.append("%s: bone %s not in the rig" % [o["id"], bn])
		check(objs > 0 and bad.is_empty(), "%s: %d objects named, valid, each bound to a rig bone (%s)" % [sp, objs, str(bad.slice(0, 3))])
		check(objs == int(d["objects"]), "%s: object count" % sp)
		var rig: Dictionary = d["ecm"]["rig"]
		check((rig["bones"] as Array).size() == bones.size(), "%s: the model carries its rig" % sp)
		var clip: Animation = PR.wind_clip(bones, float(d["stiff"]), float(d["sway"]))
		check(clip.loop_mode == Animation.LOOP_LINEAR and clip.length > 1.0, "%s: wind loops" % sp)
		for t in clip.get_track_count():
			var p := str(clip.track_get_path(t))
			check(p.begins_with(PR.RIG_PATH + ":") and names.has(p.get_slice(":", 1)), "%s: wind track %s on a bone" % [sp, p])
		if str(d["kind"]) in ["tree", "spire"] and objs > 3 and sp != "crystaltree":   # (a crystal tree is rigid: the shader never sways a glow)
			check(clip.get_track_count() > 0, "%s: wind moves bones" % sp)
	check(n >= 31, "all %d species (%d)" % [n, n])


func test_trees_by_part() -> void:
	for sp in ["oak", "olive", "plane", "carob", "aleppo_pine"]:
		var d: Dictionary = PR.build(sp)
		var names: Array = []
		for L: Dictionary in d["ecm"]["layers"]:
			for o: Dictionary in L["objects"]:
				names.append(str(o["name"]))
		check(names.any(func(x): return x.begins_with("Trunk")), "%s: a trunk (%s)" % [sp, str(names.slice(0, 4))])
		check(names.any(func(x): return x.begins_with("Branch 1")), "%s: main branches" % sp)
		check(names.any(func(x): return x.ends_with("Cards") or x.ends_with("Leaves")), "%s: leaf clusters apart" % sp)
		check(d["bones"].size() > 20, "%s: a bone hierarchy (%d)" % [sp, d["bones"].size()])


func test_morpheas_entry_opens_by_part() -> void:
	var a := MorpheasAdapters.find(MorpheasAdapters.all_builtin(), "flora")
	var p := MorpheasAdapters.defaults(a)
	p["design"] = "oak"
	var r: Dictionary = (a["build"] as Callable).call(load(str(a["source"])), {"emp": "", "seed": 1, "params": p})
	check(r.get("model") is Dictionary, "the plant entry opens as a model")
	if r.get("model") is Dictionary:
		var m: Dictionary = r["model"]
		check((m["layers"] as Array).size() >= 3, "grouped in layers (%d)" % (m["layers"] as Array).size())
		check(not (m.get("rig", {}) as Dictionary).is_empty(), "the model keeps its rig")
		var back: Dictionary = load("res://scripts/world/ecurve/ec_io.gd").call("model_of_json", load("res://scripts/world/ecurve/ec_io.gd").call("model_to_json", m))
		check((back["rig"]["bones"] as Array).size() == (m["rig"]["bones"] as Array).size(), "the rig survives saving")


func test_animation_editor_lists_plants() -> void:
	var ids: Array = (load("res://scripts/editor/anim_editor.gd") as GDScript).call("characters")
	for sp in CosmosFlora.KIND_OF.keys():
		check(ids.has("plant_" + str(sp)), "plant_%s is listed" % sp)
	check(Stage3D.has_model("plant_oak") and not Stage3D.has_model("plant_nothing"), "Stage3D knows the plants")
	var info := Stage3D.info("plant_oak")
	check(info["clips"].has("wind") and float(info["fps"]) > 0.0, "its facts: a wind clip")


func test_scene_has_skeleton_skin_and_wind() -> void:
	for sp in ["oak", "palm", "turf", "reeds", "cactus"]:
		var id: String = "plant_" + sp
		var model: Node3D = Stage3D._scene(id).instantiate()
		var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
		var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
		var mi: MeshInstance3D = model.find_child("Body", true, false)
		check(sk != null and ap != null and mi != null, "%s: skeleton, player, body" % sp)
		if sk == null or ap == null or mi == null:
			model.free()
			continue
		check(sk.get_bone_count() == PR.build(sp)["bones"].size(), "%s: the skeleton's bones" % sp)
		check(ap.has_animation("wind"), "%s: the wind clip" % sp)
		check(mi.skin != null and mi.mesh.get_surface_count() == 1, "%s: skinned" % sp)
		var arr := (mi.mesh as ArrayMesh).surface_get_arrays(0)
		var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ww: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var ok := bi.size() == (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4 or bi.size() == (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 8
		var in_range := true
		for b in bi:
			in_range = in_range and b < sk.get_bone_count()
		check(ok and in_range and ww.size() == bi.size(), "%s: every vertex weighted to bones of the skeleton" % sp)
		# (a pose from the clip: no vertex far from where it rests - nothing tears)
		var clip := ap.get_animation("wind")
		var moved := 0.0
		for t in clip.get_track_count():
			var bn := sk.find_bone(str(clip.track_get_path(t)).get_slice(":", 1))
			sk.set_bone_pose_rotation(bn, clip.rotation_track_interpolate(t, 1.3))
			moved = maxf(moved, clip.rotation_track_interpolate(t, 1.3).angle_to(sk.get_bone_rest(bn).basis.get_rotation_quaternion()))   # (a pose is the whole local turn: measured from the bone's rest)
		check(moved < 0.2, "%s: the wind's turns are small (%.3f rad)" % [sp, moved])
		model.free()
