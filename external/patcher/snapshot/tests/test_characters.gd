extends TestCase
## The characters made by the game's own code (scripts/world/models/android/ - Characters, characters.gd): every one
## and its gear made (or read from the bake) with the node tree, bones, clips and facts the game counts on; the names
## that are a contract (bones, materials, nodes) as they were; no model file left for them; the signature names the
## cache's folder.

const Characters := preload("res://scripts/world/models/android/characters.gd")
const HUMANS := ["player", "pirate", "kilon", "minoan", "guard", "athenian", "spartan", "mycenaean", "ionian", "cycladic"]


func test_every_character_made() -> void:
	for id in Characters.ids():
		var got: Dictionary = Characters.ensure(id)
		check(not got.is_empty() and got.get("scene") is PackedScene, "%s made" % id)
		if got.is_empty():
			continue
		var root: Node = (got["scene"] as PackedScene).instantiate()
		var sk := root.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
		var body := root.find_child("Body", true, false) as MeshInstance3D
		var ap := root.get_node_or_null("AnimationPlayer") as AnimationPlayer
		check(sk != null and sk.get_bone_count() > 10, "%s: Rig/Skeleton3D, its bones (%d)" % [id, sk.get_bone_count() if sk else 0])
		check(body != null and body.mesh != null and body.skin != null and body.get_parent() == sk, "%s: its Body, skinned on the skeleton" % id)
		check(ap != null and ap.get_animation_list().size() > 3, "%s: its clips (%d)" % [id, ap.get_animation_list().size() if ap else 0])
		var info: Dictionary = got["info"]
		check(float(info["fps"]) > 0.0 and float(info["stand_m"]) > 0.5 and not (info["clips"] as Dictionary).is_empty() and not (info["materials"] as Dictionary).is_empty(), "%s: its facts (fps, height, clips, materials)" % id)
		if ap:
			for c in (info["clips"] as Dictionary):
				check(ap.has_animation(str(c)), "%s: the clip %s in the facts is played" % [id, c])
		if id in HUMANS and sk and ap:
			for b in ["pelvis", "chest", "head", "upper.L", "hand.R", "thigh.L", "foot.R"]:
				check(sk.find_bone(b) >= 0, "%s: the bone %s (the game finds it by name)" % [id, b])
			for c in ["walk", "guard", "jab"]:
				check(ap.has_animation(c), "%s: the clip %s" % [id, c])
			var track := ap.get_animation("walk").track_get_path(0) if ap.has_animation("walk") else NodePath()
			check(str(track).begins_with("Rig/Skeleton3D:"), "%s: its tracks on Rig/Skeleton3D (%s)" % [id, track])
		root.free()


func test_contract_names() -> void:
	var p: Dictionary = Characters.info("player")
	for m in ["AUT_Armor", "AUT_Red", "AUT_Glow"]:   # (the recolour slots)
		check((p["materials"] as Dictionary).has(m), "the automaton's %s" % m)
	var mn: Dictionary = Characters.info("minoan")
	check((mn["materials"] as Dictionary).keys().any(func(k): return str(k).begins_with("MIN_Rifle")) and (mn["materials"] as Dictionary).keys().any(func(k): return str(k).begins_with("MIN_Bow")), "the Minoan android's weapons (hidden by their prefixes)")
	var r: Node = Characters.scene("player").instantiate()
	var inked := false
	for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mt := mi.mesh.surface_get_material(i)
			inked = inked or (mt != null and mt.resource_name.begins_with("KIT_Ink"))
	r.free()
	check(not inked, "no ink outline drawn (no surface of KIT_Ink)")


func test_gear() -> void:
	for g in Characters.GEAR_OF:
		check(Characters.is_gear(g) and Characters.has(g), "%s is gear" % g)
		var ps := Characters.scene(g)
		check(ps != null, "%s made with %s" % [g, Characters.GEAR_OF[g]])
		if ps:
			var r: Node = ps.instantiate()
			check(not r.find_children("*", "MeshInstance3D", true, false).is_empty(), "%s: its meshes" % g)
			r.free()
	check(Stage3D.is_gear("rifle") and not Stage3D.is_gear("player"), "Stage3D asks Characters what's gear")


func test_no_model_files_and_the_signature() -> void:
	for id in Characters.ids() + Characters.GEAR_OF.keys():
		check(not FileAccess.file_exists("res://art/%s_3d/%s.glb" % [id, id]), "%s: no model file - made by code" % id)
	var sig := Characters.signature()
	check(sig.length() == 16 and sig.is_valid_hex_number(), "the signature: 16 hex (%s)" % sig)
	check(not Characters.stale(), "the code unchanged: nothing stale")
	check(Stage3D.characters().size() == Characters.ids().size(), "Stage3D lists them all")
