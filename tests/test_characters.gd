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
	check(not (mn["materials"] as Dictionary).keys().any(func(k): return str(k).begins_with("MIN_Rifle") or str(k).begins_with("MIN_Bow") or str(k).begins_with("MIN_Axe")), "the Minoan android's body: no weapon in it")
	var worn: Array = []
	for g in mn.get("gear", []):
		worn.append_array((Characters.info(str(g))["materials"] as Dictionary).keys())
	for pre in ["MIN_Rifle", "MIN_Bow", "MIN_Axe"]:   # (the game hides the other two by these prefixes)
		check(worn.any(func(k): return str(k).begins_with(pre)), "the Minoan android's gear in %s*" % pre)
	check(not ((Characters.info("minoan_axe")["materials"] as Dictionary).keys().any(func(k): return str(k).begins_with("MIN_Bow"))), "its labrys in its own materials (not hidden with the bow)")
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
	var B = load("res://scripts/world/models/android/build.gd")
	check(B.GEAR.keys().all(func(g): return Characters.GEAR_OF.get(g, "") == str(B.GEAR[g][1])) and B.GEAR.size() == Characters.GEAR_OF.size(), "build.gd's GEAR and Characters.GEAR_OF agree")


## Every weapon an asset of its own (2026-12-07): on its own skeleton - its root ("grip", where it's held) first, a
## bone for each moving piece - its mesh in its own space, its clips; its facts name the wearer's socket bone; each
## character lists its gear, and none of it is in the character's own mesh.
func test_gear_on_its_own_skeleton() -> void:
	for g in Characters.GEAR_OF:
		var info: Dictionary = Characters.info(g)
		var ps := Characters.scene(g)
		if ps == null:
			check(false, "%s made" % g)
			continue
		var r: Node = ps.instantiate()
		var sk := r.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
		check(sk != null and sk.get_bone_name(0) == str(info.get("root", "")) and sk.get_bone_count() == (info.get("bones", []) as Array).size(), "%s: its own skeleton (%s)" % [g, info.get("bones", [])])
		check(sk != null and sk.get_bone_count() < 20 and sk.find_bone("pelvis") < 0, "%s: not a character's skeleton" % g)
		var wearer := str(Characters.GEAR_OF[g])
		check((Characters.info(wearer).get("gear", []) as Array).has(g) or (Characters.info(wearer).get("held", []) as Array).has(g), "%s listed in %s's facts" % [g, wearer])
		var wsk: Node = Characters.scene(wearer).instantiate()
		var ws := wsk.find_child("Skeleton3D", true, false) as Skeleton3D
		check(ws != null and ws.find_bone(str(info.get("socket", ""))) >= 0, "%s: %s has its socket bone (%s)" % [g, wearer, info.get("socket", "")])
		wsk.free()
		var ap := r.get_node_or_null("AnimationPlayer") as AnimationPlayer
		for c in info.get("clips", {}):
			check(ap != null and ap.has_animation(str(c)), "%s: its clip %s" % [g, c])
		r.free()
	check((Characters.info("minoan_bow").get("bones", []) as Array).has("gun.string") and Characters.info("minoan_bow").get("clips", {}).has("draw"), "the bow: its string a bone, its draw a clip")
	check((Characters.info("rifle").get("bones", []) as Array).has("gun.stock") and Characters.info("rifle").get("clips", {}).has("fold"), "the automaton's rifle: its folding pieces, its fold")


func test_no_model_files_and_the_signature() -> void:
	for id in Characters.ids() + Characters.GEAR_OF.keys():
		check(not FileAccess.file_exists("res://art/%s_3d/%s.glb" % [id, id]), "%s: no model file - made by code" % id)
	var sig := Characters.signature()
	check(sig.length() == 27 and sig.substr(0, 16).is_valid_hex_number() and sig.substr(16, 3) == "-ec" and sig.substr(19).is_valid_hex_number(), "the signature: 16 hex + the cages' -ec<8 hex> (%s)" % sig)
	check(not Characters.stale(), "the code unchanged: nothing stale")
	check(Stage3D.characters().size() == Characters.ids().size(), "Stage3D lists them all")


## The automaton's gaits: the foot that bears goes back under it at the clip's own pace (aut_moves.gd PACE), so it stays
## where it was put; never under the ground.
func test_the_automatons_feet_dont_slide() -> void:
	const A := "res://scripts/world/models/android/"
	var r = load(A + "rig.gd").for_skin(load(A + "skins/automaton.gd").new())
	var cs: Dictionary = load(A + "moves.gd").new(r).clips("automaton")
	var k: Dictionary = (load(A + "aut_moves.gd") as GDScript).get_script_constant_map()
	var up: float = load(A + "bones.gd").ANKLE_Z
	for q in [["walk", "WALK"], ["jog", "JOG"], ["run", "RUN"], ["crouch_walk", "SNEAK"]]:
		var ps: Array = cs[q[0]]["poses"]
		var st := int(floorf(float(k[q[1]]["st"]) * ps.size()))
		var slid := 0.0
		var low := 9.0
		var was := Vector3.ZERO
		for i in ps.size():
			var f: Transform3D = r.solve(ps[i], false)["foot.L"]
			var ball: Vector3 = f * Vector3(0, float(k["BALL"]), -up)
			low = minf(low, minf(ball.z, (f * Vector3(0, float(k["HEEL"]), -up)).z))
			if i > 0 and i <= st and i > ceili(ps.size() * float(k[q[1]]["st"]) * 0.16) + 1:
				slid = maxf(slid, absf((ball.y - was.y) * 30.0 - float(k["PACE"][q[0]])))
			was = ball
		check(slid < float(k["PACE"][q[0]]) * 0.12, "%s: its foot planted (%.2f m/s off at worst)" % [q[0], slid])
		check(low > -0.02, "%s: not under the ground (%.3f m)" % [q[0], low])
