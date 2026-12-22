extends TestCase
## A character's gear - assets of their own (made by the game's code, each by a maker of its own on its own skeleton:
## the automaton's rifle, the Minoan's rifle, bow, quiver and labrys), put on at run time on a socket bone: not in the character's own model, listed in its facts, never taken for a character, and merged onto it in
## play (one draw) skinned to its bones - the rifle on "gun" and its folding pieces. No box on its hip (2026-12-06).


func test_the_automaton_wears_its_gear() -> void:
	if not Stage3D.has_model("player"):
		return
	var gear: Array = Stage3D.info("player").get("gear", [])
	check(gear.has("rifle"), "the automaton's gear listed (%s)" % [gear])
	check(not gear.has("holster") and not Stage3D.has_model("holster"), "no hip box: the holster gear gone (%s)" % [gear])
	check(Stage3D.is_gear("rifle"), "rifle: gear, a model of its own")
	check(not Stage3D.characters().has("rifle"), "rifle: not taken for a character")
	check(Stage3D.characters().has("player"), "the automaton still a character")
	# Its own model has no rifle: no part on the gun's bones.
	var root: Node = Stage3D._scene("player").instantiate()
	var body: MeshInstance3D = root.find_child("Body", true, false)
	var sk := body.get_node(body.skeleton) as Skeleton3D
	var gun := sk.find_bone("gun")
	check(gun >= 0, "the gun's bone kept in the automaton's skeleton (its clips move the rifle)")
	check(not _on_bone(body.mesh, body.skin, sk, gun), "the automaton's own mesh has nothing on the gun's bone")
	# Dressed for play: the gear merged in, on its bones.
	CosmosModels.forget("player")
	CosmosModels.apply(root, "player")
	var m: Mesh = body.mesh
	check_eq(m.get_surface_count(), 1, "one surface, the gear in it")
	check(_on_bone(m, body.skin, sk, gun), "the rifle merged in, on the gun's bone")
	for b in ["holster.R", "holster.R.lid"]:
		check(sk.find_bone(b) >= 0, "%s: the bone kept (the draw and holster clips move it)" % b)
		check(not _on_bone(m, body.skin, sk, sk.find_bone(b)), "nothing on %s: no box on the hip" % b)
	root.free()
	CosmosModels.forget("player")


## The Minotaur (the labyrinth's boss): its labrys gear of its own, held on a bone in its right fist; the clips the
## dungeon's foes play, and its yield (kneeling, beaten).
func test_the_minotaur_carries_its_labrys() -> void:
	if not Stage3D.has_model("minotaur"):
		return
	check(Stage3D.characters().has("minotaur"), "the Minotaur a character")
	check(Stage3D.is_gear("minotaur_labrys") and not Stage3D.characters().has("minotaur_labrys"), "its labrys gear, not a character")
	check(Stage3D.info("minotaur").get("gear", []).has("minotaur_labrys"), "its gear listed")
	var clips: Dictionary = Stage3D.info("minotaur").get("clips", {})
	for c in ["idle", "walk", "run", "guard", "jab", "cross", "hook", "hit", "ko", "yield", "yield_idle",
			"axe_swing", "axe_overhead", "axe_backhand", "leap_slam", "throne_idle", "throne_rise"]:
		check(clips.has(c), "its clip %s" % c)
	check(bool(clips.get("yield_idle", {}).get("loop", false)) and not bool(clips.get("yield", {}).get("loop", true)), "yield once, then kneeling")
	# (his labrys's blows land on their clips' hit frames - the game's timing, MinotaurFight.BLOWS - and the leap's
	# feet leave and touch the ground where the game carries him through the air)
	var mf: GDScript = load("res://scripts/world/life/minotaur_fight.gd")
	for b: String in mf.BLOWS:
		var m: Dictionary = clips.get(b, {}).get("marks", {})
		check_eq(int(m.get("hit", -1)), int(mf.BLOWS[b][1]), "%s: its hit frame as the game times it" % b)
		check_eq(int(clips.get(b, {}).get("n", 0)), int(mf.BLOWS[b][2]), "%s: its length as the game times it" % b)
	var lm: Dictionary = clips.get("leap_slam", {}).get("marks", {})
	check(int(lm.get("off", -1)) == mf.LEAP_OFF and int(lm.get("land", -1)) == mf.LEAP_LAND and int(clips.get("leap_slam", {}).get("n", 0)) == mf.LEAP_N,
		"leap_slam: off the ground and down again where the game carries him")
	check(int(clips.get("throne_rise", {}).get("n", 0)) == mf.RISE_N and int(clips.get("throne_rise", {}).get("marks", {}).get("roar", -1)) == mf.ROAR_AT,
		"throne_rise: its length and its roar as the game times them")
	check(bool(clips.get("throne_idle", {}).get("loop", false)) and bool(clips.get("guard", {}).get("loop", false)), "seated, and on guard: loops")
	# (sculpted since 2026-12-22 - muscles, mane, horns, cape: as fine as the other people, its distant levels made by LodKit)
	check(int(Stage3D.info("minotaur").get("triangles", 0)) < 72000, "a boss in full detail, still under 72,000 triangles (%d)" % int(Stage3D.info("minotaur").get("triangles", 0)))
	var root: Node = Stage3D._scene("minotaur").instantiate()
	var body: MeshInstance3D = root.find_child("Body", true, false)
	var sk := body.get_node(body.skeleton) as Skeleton3D
	var lb := sk.find_bone("labrys")
	check(lb >= 0 and sk.get_bone_name(sk.get_bone_parent(lb)) == "hand.R", "the labrys's bone in its right hand")
	check(not _on_bone(body.mesh, body.skin, sk, lb), "its own mesh has nothing on the labrys's bone")
	var anim := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	# (in his fist whatever he does: the socket never moves in his hand - the cape's solver isn't its)
	var rest: Transform3D = sk.get_bone_rest(lb)
	for c in ["idle", "guard", "axe_overhead", "throne_idle"]:
		for q in [0.1, 0.4, 0.8]:
			var a: Animation = anim.get_animation(c)
			var tr := a.find_track(NodePath("Rig/Skeleton3D:labrys"), Animation.TYPE_POSITION_3D)
			var rt := a.find_track(NodePath("Rig/Skeleton3D:labrys"), Animation.TYPE_ROTATION_3D)
			var at: Vector3 = a.position_track_interpolate(tr, a.length * q) if tr >= 0 else rest.origin
			var rot: Quaternion = a.rotation_track_interpolate(rt, a.length * q) if rt >= 0 else rest.basis.get_rotation_quaternion()
			check(at.distance_to(rest.origin) < 0.01 and rot.angle_to(rest.basis.get_rotation_quaternion()) < 0.03, "%s at %.1f: the labrys held in the fist (%.3f m, %.2f rad off)" % [c, q, at.distance_to(rest.origin), rot.angle_to(rest.basis.get_rotation_quaternion())])
	check(anim != null and anim.has_animation("yield") and anim.has_animation("yield_idle"), "the yield clips in its model")
	CosmosModels.forget("minotaur")
	CosmosModels.apply(root, "minotaur")
	check(_on_bone(body.mesh, body.skin, sk, lb), "the labrys merged in, on its bone")
	root.free()
	CosmosModels.forget("minotaur")


## The Minoan android: its rifle, bow, quiver and labrys weapons of their own - none in its own mesh - merged on in play,
## one shown (the others hidden by their materials' prefixes, as CosmosNpc arms it): the rifle on its "gun" bone.
func test_the_minoan_wears_one_weapon() -> void:
	if not Stage3D.has_model("minoan"):
		return
	var gear: Array = Stage3D.info("minoan").get("gear", [])
	for g in ["minoan_rifle", "minoan_bow", "minoan_quiver", "minoan_axe"]:
		check(gear.has(g) and Stage3D.is_gear(g), "%s: the Minoan's gear, an asset of its own" % g)
	var root: Node = Stage3D._scene("minoan").instantiate()
	var body: MeshInstance3D = root.find_child("Body", true, false)
	var sk := body.get_node(body.skeleton) as Skeleton3D
	var gun := sk.find_bone("gun")
	check(not _on_bone(body.mesh, body.skin, sk, gun), "its own mesh has nothing in its hands")
	root.free()
	CosmosModels.forget("minoan")
	var meshes: Array = []
	for hide in [["MIN_Bow", "MIN_Axe"], ["MIN_Rifle", "MIN_Bow"], ["MIN_Bow", "MIN_Axe"]]:
		var r: Node = Stage3D._scene("minoan").instantiate()
		var b: MeshInstance3D = r.find_child("Body", true, false)
		CosmosModels.apply(r, "minoan", [], hide)
		check(_on_bone(b.mesh, b.skin, b.get_node(b.skeleton) as Skeleton3D, gun), "hiding %s: its weapon merged in, on the gun's bone" % [hide])
		meshes.append(b.mesh)
		r.free()
	check(meshes[0] != meshes[1], "the rifle and the labrys: two merges")
	check(meshes[0] == meshes[2], "the rifle-carrier's merge kept and shared")
	CosmosModels.forget("minoan")


## Some vertex of `m` held by bone `b` (through `skin`'s binds).
static func _on_bone(m: Mesh, skin: Skin, sk: Skeleton3D, b: int) -> bool:
	var binds := {}
	for k in skin.get_bind_count():
		var bb := skin.get_bind_bone(k)
		if bb < 0:
			bb = sk.find_bone(skin.get_bind_name(k))
		if bb == b:
			binds[k] = true
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i)
		var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		for k in bs.size():
			if binds.has(bs[k]) and ws[k] > 0.5:
				return true
	return false
