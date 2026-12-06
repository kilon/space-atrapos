extends TestCase
## A character's gear - assets of their own (art/<gear>_3d/: the automaton's rifle and holster), put on at run time:
## not in the character's own model, listed by its model.json, never taken for a character, and merged onto it in
## play (one draw) skinned to its bones - the rifle on "gun" and its folding pieces, the holster on "holster.R".


func test_the_automaton_wears_its_gear() -> void:
	if not Stage3D.has_model("player"):
		return
	var gear: Array = Stage3D.info("player").get("gear", [])
	check(gear.has("rifle") and gear.has("holster"), "the automaton's gear listed (%s)" % [gear])
	for g in ["rifle", "holster"]:
		check(Stage3D.is_gear(g), "%s: gear, a model of its own" % g)
		check(not Stage3D.characters().has(g), "%s: not taken for a character" % g)
	check(Stage3D.characters().has("player"), "the automaton still a character")
	# Its own model has no rifle: no part on the gun's bones.
	var root: Node = (load("res://art/player_3d/player.glb") as PackedScene).instantiate()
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
	check(_on_bone(m, body.skin, sk, sk.find_bone("holster.R")), "the holster merged in, on its bone")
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
	for c in ["idle", "walk", "run", "guard", "jab", "cross", "hook", "hit", "ko", "yield", "yield_idle"]:
		check(clips.has(c), "its clip %s" % c)
	check(bool(clips.get("yield_idle", {}).get("loop", false)) and not bool(clips.get("yield", {}).get("loop", true)), "yield once, then kneeling")
	var root: Node = (load("res://art/minotaur_3d/minotaur.glb") as PackedScene).instantiate()
	var body: MeshInstance3D = root.find_child("Body", true, false)
	var sk := body.get_node(body.skeleton) as Skeleton3D
	var lb := sk.find_bone("labrys")
	check(lb >= 0 and sk.get_bone_name(sk.get_bone_parent(lb)) == "hand.R", "the labrys's bone in its right hand")
	check(not _on_bone(body.mesh, body.skin, sk, lb), "its own mesh has nothing on the labrys's bone")
	var anim := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	check(anim != null and anim.has_animation("yield") and anim.has_animation("yield_idle"), "the yield clips in its model")
	CosmosModels.forget("minotaur")
	CosmosModels.apply(root, "minotaur")
	check(_on_bone(body.mesh, body.skin, sk, lb), "the labrys merged in, on its bone")
	root.free()
	CosmosModels.forget("minotaur")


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
