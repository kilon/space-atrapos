extends TestCase
## The characters and their gear as ECurve quad cages (scripts/world/models/android/ec/char_ec.gd - tracks D7 / S8; the
## only build): the cages valid quads, neutral, in the declared layers (Body, Detail, one a gear); the names the game counts
## on (bones, node paths, the meshes' surfaces named by their materials, clips, tracks, the facts' materials); every weight
## summing to 1 (the cages' and the drawn vertices'); the gear apart from the body; the signature the cages' own.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const EC := preload("res://scripts/world/models/android/ec/char_ec.gd")
const Characters := preload("res://scripts/world/models/android/characters.gd")
const B := preload("res://scripts/world/models/android/build.gd")
## A body of each kind (the automaton with its Detail, the pirate's coat on its chains, the Minoan's apron weights, the
## skeleton, the Minotaur) and gear (the rifle's moving pieces, the bow's weighted string, the labrys).
const SOME := ["player", "pirate", "minoan", "skeleton", "minotaur", "rifle", "minoan_bow", "minotaur_labrys"]

var _made := {}   # id -> the build



## (The game builds plain meshes; these tests are of the cages - ec_edited.gd: on, as in Morpheas.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func _build(id: String) -> Dictionary:
	if not _made.has(id):
		_made[id] = B.build_gear(id) if B.GEAR.has(id) else B.build(id)
	return _made[id]


func test_signature_is_the_cages() -> void:
	var sig := Characters.signature()
	check(sig.contains("-ec"), "the signature carries the cages' part (%s)" % sig)


func test_cages_valid_quads_neutral_layered() -> void:
	for id: String in SOME:
		var ec: Dictionary = _build(id)
		check(ec.has("ecm"), "%s: its cages (ecm)" % id)
		if not ec.has("ecm"):
			continue
		var bad: Array = []
		var faces := 0
		var tj := 0
		for L: Dictionary in ec["ecm"]["layers"]:
			check(EC.layer_allowed(str(L["id"])), "%s: layer %s declared (char_ec LAYERS)" % [id, L["id"]])
			for o: Dictionary in L["objects"]:
				faces += ECO.face_count(o)
				var err := ECO.validate(o)
				if err != "":
					bad.append("%s: %s" % [o["id"], err])
				if int(o.get("state", 0)) != ECO.NEUTRAL:
					bad.append("%s: not neutral" % o["id"])
				if str(o.get("bone", "")) == "" and not o.has("wb"):
					bad.append("%s: no bone, no weights" % o["id"])
		for l in (ec["info"]["ec"] as Dictionary):
			tj += int(ec["info"]["ec"][l].get("tjunctions", 0))
		check(bad.is_empty(), "%s: every object a valid neutral quad cage on its bones (%d faces) %s" % [id, faces, str(bad.slice(0, 3))])
		check(tj == 0, "%s: no T-junction (every odd face paired: %d left)" % [id, tj])


## Every node, bone, surface (material), clip and track the game counts on.
func test_names_contract() -> void:
	for id: String in SOME:
		var made: Dictionary = _build(id)
		var n: Node = (made["scene"] as PackedScene).instantiate()
		var sk := n.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
		check(sk != null and sk.get_bone_count() > 0, "%s: Rig/Skeleton3D and its bones" % id)
		if not B.GEAR.has(id) and sk != null:
			for b in ["pelvis", "chest", "head", "upper.L", "hand.R", "thigh.L", "foot.R"]:
				if id in ["skeleton", "minotaur"] and b == "chest":
					continue
				check(sk.find_bone(b) >= 0, "%s: bone %s" % [id, b])
		var meshes := n.find_children("*", "MeshInstance3D", true, false)
		check(not meshes.is_empty(), "%s: a mesh" % id)
		var inked := false
		for mi: MeshInstance3D in meshes:
			check(mi.get_parent() == sk and mi.skin != null and mi.skeleton == NodePath(".."), "%s: %s skinned on the skeleton" % [id, mi.name])
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s)
				check(mi.mesh.surface_get_name(s) != "" and m != null, "%s: %s surface %d named and drawn" % [id, mi.name, s])
				inked = inked or mi.mesh.surface_get_name(s).begins_with("KIT_Ink")
		check(not inked, "%s: KIT_Ink never drawn" % id)
		var ap := n.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if ap != null:
			for c in ap.get_animation_list():
				for t in ap.get_animation(c).get_track_count():
					check(str(ap.get_animation(c).track_get_path(t)).begins_with("Rig/Skeleton3D:") or id.find("_") >= 0 or B.GEAR.has(id), "%s: track %s on the skeleton" % [id, ap.get_animation(c).track_get_path(t)])
		check(not (made["info"]["materials"] as Dictionary).is_empty(), "%s: the facts' materials" % id)
		n.free()


## Each cage point's weights and each drawn vertex's sum to 1; the weighted objects only where the old was weighted.
func test_weights_sum_to_one() -> void:
	for id: String in SOME:
		var made: Dictionary = _build(id)
		var worst := 0.0
		for L: Dictionary in made["ecm"]["layers"]:
			for o: Dictionary in L["objects"]:
				if not o.has("ww"):
					continue
				var ww: PackedFloat32Array = o["ww"]
				for i in ww.size() / 4:
					worst = maxf(worst, absf(ww[i * 4] + ww[i * 4 + 1] + ww[i * 4 + 2] + ww[i * 4 + 3] - 1.0))
		var b: Node = (made["scene"] as PackedScene).instantiate()
		var drawn := 0.0
		for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var w: PackedFloat32Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_WEIGHTS]
				for i in w.size() / 4:
					drawn = maxf(drawn, absf(w[i * 4] + w[i * 4 + 1] + w[i * 4 + 2] + w[i * 4 + 3] - 1.0))
		b.free()
		check(worst < 1e-4, "%s: the cages' weights sum to 1 (off by %.6f)" % [id, worst])
		check(drawn < 1e-4, "%s: the drawn vertices' weights sum to 1 (off by %.6f)" % [id, drawn])


## A character's cages hold no gear; a gear's are one layer of its own.
func test_gear_separate() -> void:
	for id: String in SOME:
		var ec: Dictionary = _build(id)
		var ids: Array = (ec["ecm"]["layers"] as Array).map(func(L): return str(L["id"]))
		if B.GEAR.has(id):
			check(ids == ["part:" + id], "%s: one layer of its own (%s)" % [id, ids])
		else:
			check(not ids.any(func(x): return str(x).begins_with("part:")) and ids.has("body"), "%s: Body (+ Detail), no gear (%s)" % [id, ids])
			var mats: Dictionary = ec["info"]["materials"]
			check(not mats.keys().any(func(k): return str(k).begins_with("MIN_Rifle") or str(k).begins_with("MIN_Bow") or str(k).begins_with("MIN_Axe")), "%s: no weapon in its body" % id)


## The shape sane: a character stands about as tall as its facts say, at rest.
func test_shape_sane() -> void:
	for id: String in SOME:
		var made: Dictionary = _build(id)
		var n: Node = (made["scene"] as PackedScene).instantiate()
		var top := -1e9
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			top = maxf(top, mi.mesh.get_aabb().end.y)
			check(mi.mesh.get_aabb().size.length() > 0.05, "%s: %s has a size" % [id, mi.name])
		if not B.GEAR.has(id):
			check(top > 1.0 and top < 4.0, "%s: stands %.2f m" % [id, top])
		n.free()


func _paths(n: Node) -> Array:
	var out: Array = []
	for c in n.find_children("*", "", true, false):
		out.append("%s:%s" % [n.get_path_to(c), c.get_class()])
	out.sort()
	return out


func _surfaces(mi: MeshInstance3D) -> Array:
	var out: Array = []
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		out.append([mi.mesh.surface_get_name(s), m.resource_name if m else ""])
	return out
