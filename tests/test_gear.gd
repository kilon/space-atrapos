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
