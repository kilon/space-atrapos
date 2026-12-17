extends TestCase
## The animals, monsters and sea / sky creatures as ECurve objects by part on a skeleton (scripts/world/life/creature_rig.gd):
## every entry's model opens as named objects in layers, each bound to a bone of its rig with weights summing to 1; the rig's
## hierarchy is sane; its clips (walk / run / idle, fly, swim, sway, bite...) move bones of the rig; the Animation editor lists
## them and the scene builds with a Skeleton3D, a skinned Body and an AnimationPlayer.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const CR := preload("res://scripts/world/life/creature_rig.gd")



## (The game builds plain meshes; Morpheas, ECurve cages - ec_edited.gd: on, as Morpheas does when it opens.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func _check_entry(id: String) -> Dictionary:
	var d: Dictionary = CR.build(id)
	check(not d.is_empty(), "%s: a rig" % id)
	if d.is_empty():
		return d
	var bones: Array = d["bones"]
	var names := {}
	for i in bones.size():
		var b: Dictionary = bones[i]
		check(not names.has(b["name"]), "%s: bone name %s once" % [id, b["name"]])
		names[b["name"]] = i
		var pr := int(b["parent"])
		check((i == 0 and pr == -1) or (pr >= 0 and pr < i) or (i > 0 and pr == -1 and bool((d["ecm"]["rig"] as Dictionary).get("plain", false))), "%s: bone %s's parent comes before it" % [id, b["name"]])
		check((b["head"] as Vector3).is_finite() and (b["tail"] as Vector3).is_finite(), "%s: bone %s finite" % [id, b["name"]])
	var bad: Array = []
	var ids := {}
	var objs := 0
	var used := {}
	for L: Dictionary in d["ecm"]["layers"]:
		check(str(L["name"]) != "", "%s: a layer named" % id)
		for o: Dictionary in L["objects"]:
			objs += 1
			if ids.has(o["id"]):
				bad.append("%s twice" % o["id"])
			ids[o["id"]] = true
			if str(o["name"]) == "":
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
				if wb.size() != (o["p"] as PackedVector3Array).size() * 4 or ww.size() != wb.size():
					bad.append("%s: weights not per point" % o["id"])
				else:
					for i in wb.size() / 4:
						var sum := 0.0
						for k in 4:
							sum += ww[i * 4 + k]
							if ww[i * 4 + k] > 0.0 and wb[i * 4 + k] >= bound.size():
								bad.append("%s: a weight past its bones" % o["id"])
						if absf(sum - 1.0) > 0.01:
							bad.append("%s: weights sum %.3f" % [o["id"], sum])
							break
			if bound.is_empty():
				bad.append("%s: not bound to a bone" % o["id"])
			for bn in bound:
				used[bn] = true
				if not names.has(bn):
					bad.append("%s: bone %s not in the rig" % [o["id"], bn])
	check(objs > 0 and bad.is_empty(), "%s: %d objects named, valid, each bound to a rig bone (%s)" % [id, objs, str(bad.slice(0, 3))])
	check(objs == int(d["objects"]), "%s: object count" % id)
	check(used.size() >= 1, "%s: bones in use" % id)
	var rig: Dictionary = d["ecm"]["rig"]
	check((rig["bones"] as Array).size() == bones.size(), "%s: the model carries its rig" % id)
	var cl: Dictionary = CR.clips(bones, d["hints"])
	check(cl.has("idle") or cl.has("walk"), "%s: clips (%s)" % [id, str(cl.keys())])
	for n in cl:
		var a: Animation = cl[n]
		check(a.loop_mode == Animation.LOOP_LINEAR and a.length > 0.1 and a.get_track_count() > 0, "%s: clip %s loops and moves bones" % [id, n])
		for t in a.get_track_count():
			var p := str(a.track_get_path(t))
			check(p.begins_with(CR.RIG_PATH + ":") and names.has(p.get_slice(":", 1)), "%s: %s track %s on a bone" % [id, n, p])
	print("  %s: %d objects, %d bones, clips %s" % [id, objs, bones.size(), str(cl.keys())])
	return d


func test_every_animal() -> void:
	var n := 0
	for sp in CosmosFauna.SPECIES.keys():
		n += 1
		var d := _check_entry("creature_" + str(sp))
		if d.is_empty():
			continue
		var roles := {}
		for b: Dictionary in d["bones"]:
			roles[str(b.get("role", ""))] = true
		var cl: Dictionary = CR.clips(d["bones"], d["hints"])
		if roles.has("leg"):
			check(cl.has("walk") and cl.has("run"), "%s: walks and runs (%s)" % [sp, str(cl.keys())])
		if roles.has("wing") and str(d["hints"].get("plan", "")) in ["bird", "flyer"]:
			check(cl.has("fly"), "%s: flies" % sp)
	check(n >= 40, "all %d species" % n)


func test_goat_by_part() -> void:
	var d := CR.build("creature_goat")
	var parts := {}
	for L: Dictionary in d["ecm"]["layers"]:
		parts[str(L["id"])] = true
	for p in ["body", "part:legs#FL", "part:legs#HR", "part:neck", "part:head", "part:tail"]:
		check(parts.has(p), "goat has the part %s" % p)
	var roles := {}
	for b: Dictionary in d["bones"]:
		roles[str(b["role"])] = int(roles.get(str(b["role"]), 0)) + 1
	check(int(roles.get("leg", 0)) == 8 and int(roles.get("tail", 0)) >= 2 and int(roles.get("head", 0)) == 1 and int(roles.get("neck", 0)) >= 1, "goat bones by role: %s" % str(roles))
	# the legs bend: a knee bone under each hip
	var knee := 0
	for b: Dictionary in d["bones"]:
		knee += 1 if str(b["role"]) == "leg" and int(b["k"]) == 1 else 0
	check(knee == 4, "four knees (%d)" % knee)


func test_monsters_and_sea_and_sky() -> void:
	for k in CosmosMonster.KINDS:
		var d := _check_entry("monster_" + str(k))
		if not d.is_empty():
			check(not CR.clips(d["bones"], d["hints"]).is_empty(), "%s: clips" % k)
	for sp in (load("res://scripts/sim/fish.gd") as GDScript).SPECIES.keys():
		_check_entry("sea_" + str(sp))
	_check_entry("sea_kraken")
	for n in CR.SKY_NAMES:
		_check_entry("sky_" + n.to_lower().replace(" ", "_"))
	_check_entry("monster_arachne")


func test_fox_and_mammoth_keep_their_skeletons() -> void:
	for id in ["creature_fox", "creature_mykelephas"]:
		var d := _check_entry(id)
		if d.is_empty():
			continue
		var cl: Dictionary = CR.clips(d["bones"], d["hints"])
		check(cl.has("walk") and cl.has("run") and cl.has("idle"), "%s: its own Rig's clips (%s)" % [id, str(cl.keys())])
		var sc: GDScript = load(str(d["hints"]["own"]))
		check((d["bones"] as Array).size() == (sc.get_script_constant_map()["BONES"] as Array).size(), "%s: its own bones" % id)


func test_scenes_build() -> void:
	for id in ["creature_goat", "creature_snake", "creature_fox", "monster_cetus", "sea_kraken", "creature_dragonfly"]:
		var ps: PackedScene = CR.scene(id)
		check(ps != null, "%s: a scene" % id)
		if ps == null:
			continue
		var m: Node = ps.instantiate()
		var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
		var body: MeshInstance3D = m.find_child("Body", true, false)
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		check(sk != null and sk.get_bone_count() == (CR.build(id)["bones"] as Array).size(), "%s: a skeleton with its bones" % id)
		check(body != null and body.mesh != null and body.mesh.get_surface_count() == 1 and body.skin != null, "%s: a skinned Body" % id)
		check(ap != null and ap.get_animation_list().size() >= 1, "%s: clips in the player" % id)
		if body != null and body.mesh != null:
			var bb := body.mesh.get_aabb()
			check(bb.size.length() > 0.1 and bb.size.is_finite(), "%s: the skinned mesh has size" % id)
		var info: Dictionary = Stage3D.info(id)
		check((info["clips"] as Dictionary).size() >= 1, "%s: Stage3D.info lists clips" % id)
		m.free()


func test_animation_editor_lists_them() -> void:
	var list: Array = (load("res://scripts/editor/anim_editor.gd") as GDScript).call("characters")
	for id in ["creature_goat", "creature_fox", "monster_hydra", "sea_kraken", "sky_lantern_whale", "plant_oak"]:
		check(list.has(id), "%s is in the Animation editor's list" % id)
		check(Stage3D.has_model(id) and Stage3D.is_rig(id), "%s: Stage3D has its model" % id)
	check(not Stage3D.is_rig("player"), "a character is not a rig")


func test_morpheas_entries_come_rigged() -> void:
	for pair in [["fauna", {"species": "wolf"}], ["monster", {"kind": "cetus"}], ["kraken", {}], ["fox", {}], ["aeromanta", {}]]:
		var a := MorpheasAdapters.find(MorpheasAdapters.all_builtin(), str(pair[0]))
		var p := MorpheasAdapters.defaults(a)
		p.merge(pair[1], true)
		var r: Dictionary = (a["build"] as Callable).call(load(str(a["source"])), {"emp": "", "seed": 1, "params": p})
		check(r.get("model") is Dictionary and ((r["model"] as Dictionary)["rig"] as Dictionary).has("bones"), "%s opens as an ECurve model with its rig" % str(pair[0]))
		if r.get("node") is Node:
			(r["node"] as Node).free()


## A clip's pose keeps every bone near its rest (a pose is the bone's whole local turn: not the delta alone) and a walk moves.
func _poses(id: String, clip: String, fracs: Array) -> Array:
	var m: Node = CR.scene(id).instantiate()
	Engine.get_main_loop().root.add_child(m)
	var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	var roles := {}
	for b: Dictionary in CR.build(id)["bones"]:
		roles[str(b["name"])] = str(b.get("role", ""))
	var out: Array = []
	var worst := 0.0
	var worst_bone := ""
	for fr: float in fracs:
		ap.play(clip)
		ap.seek(ap.get_animation(clip).length * fr, true)
		var rots: Array = []
		for i in sk.get_bone_count():
			var q := sk.get_bone_pose_rotation(i)
			var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
			var ang := rad_to_deg(q.angle_to(rest))
			var lim := 70.0 if str(roles.get(sk.get_bone_name(i), "")) != "wing" else 110.0
			if ang - lim > worst:
				worst = ang - lim
				worst_bone = "%s %.0f" % [sk.get_bone_name(i), ang]
			rots.append(q)
		out.append(rots)
	m.free()
	check(worst <= 0.0, "%s %s: every bone within 70 degrees of its rest (%s)" % [id, clip, worst_bone])
	return out


func test_clips_pose_near_rest_and_walk_moves() -> void:
	for id in ["creature_goat", "creature_wolf", "creature_spider", "creature_owl", "creature_snake", "creature_jelly", "creature_dragonfly", "creature_aeromanta", "monster_hydra", "sea_kraken", "sea_tsipoura", "sky_cloud_leviathan"]:
		var cl: Dictionary = CR.clips(CR.build(id)["bones"], CR.build(id)["hints"])
		for n in cl:
			var p := _poses(id, n, [0.0, 0.25, 0.5, 0.75])
			if n == "walk":
				var moved := 0.0
				for i in (p[0] as Array).size():
					moved = maxf(moved, rad_to_deg((p[0][i] as Quaternion).angle_to(p[1][i])))
				check(moved > 3.0, "%s walk: its pose at 0 and 1/4 differ (%.1f degrees)" % [id, moved])
