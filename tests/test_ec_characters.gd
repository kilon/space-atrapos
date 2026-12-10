extends TestCase
## The characters and their gear as ECurve quad cages (scripts/world/models/android/ec/char_ec.gd - track D7; switched
## off by default, on by the Engine meta "char_ec"): the cages valid quads, neutral, in the declared layers (Body,
## Detail, one a gear); the names the game counts on identical to the old build's (bones, node paths, the meshes'
## surfaces - their materials - clips, tracks, the facts' materials); every weight summing to 1 (the cages' and the
## drawn vertices'); the gear apart from the body; the switch off unless set, and the EC build its own signature.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const EC := preload("res://scripts/world/models/android/ec/char_ec.gd")
const Characters := preload("res://scripts/world/models/android/characters.gd")
const B := preload("res://scripts/world/models/android/build.gd")
## A body of each kind (the automaton with its Detail, the pirate's coat on its chains, the Minoan's apron weights, the
## skeleton, the Minotaur) and gear (the rifle's moving pieces, the bow's weighted string, the labrys).
const SOME := ["player", "pirate", "minoan", "skeleton", "minotaur", "rifle", "minoan_bow", "minotaur_labrys"]

var _made := {}   # id -> [old, ec]


func teardown() -> void:
	Engine.set_meta("char_ec", false)


func _both(id: String) -> Array:
	if _made.has(id):
		return _made[id]
	Engine.set_meta("char_ec", false)
	var old: Dictionary = B.build(id)
	Engine.set_meta("char_ec", true)
	var ec: Dictionary = B.build(id)
	Engine.set_meta("char_ec", false)
	_made[id] = [old, ec]
	return _made[id]


func test_switched_off_by_default() -> void:
	check(not EC.USE_EC, "the cages are off until the user approves them (USE_EC false)")
	if Engine.has_meta("char_ec"):
		Engine.remove_meta("char_ec")
	check(not EC.on(), "off with no meta")
	var sig_old := Characters.signature()
	Engine.set_meta("char_ec", true)
	check(EC.on(), "on by the meta (live)")
	var sig_ec := Characters.signature()
	Engine.set_meta("char_ec", false)
	check(sig_old != sig_ec and sig_ec.begins_with(sig_old + "-ec"), "the EC build its own signature (%s / %s)" % [sig_old, sig_ec])
	check(Characters.signature() == sig_old, "back to the old one when off")


func test_cages_valid_quads_neutral_layered() -> void:
	for id: String in SOME:
		var ec: Dictionary = _both(id)[1]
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


## Every node, bone, surface (material), clip and track as the old build made them.
func test_names_contract_identical() -> void:
	for id: String in SOME:
		var two: Array = _both(id)
		var a: Node = (two[0]["scene"] as PackedScene).instantiate()
		var b: Node = (two[1]["scene"] as PackedScene).instantiate()
		check_eq(_paths(b), _paths(a), "%s: the same node tree" % id)
		var ska := a.get_node("Rig/Skeleton3D") as Skeleton3D
		var skb := b.get_node("Rig/Skeleton3D") as Skeleton3D
		var ba: Array = []
		var bb: Array = []
		for i in ska.get_bone_count():
			ba.append([ska.get_bone_name(i), ska.get_bone_parent(i), ska.get_bone_rest(i)])
		for i in skb.get_bone_count():
			bb.append([skb.get_bone_name(i), skb.get_bone_parent(i), skb.get_bone_rest(i)])
		check(ba == bb, "%s: the same bones (%d)" % [id, ba.size()])
		for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
			var mj := b.get_node(a.get_path_to(mi)) as MeshInstance3D
			check_eq(_surfaces(mj), _surfaces(mi), "%s: %s's surfaces (materials)" % [id, mi.name])
			check(mj.skin != null and mj.skin.get_bind_count() == mi.skin.get_bind_count() and mj.skeleton == mi.skeleton, "%s: %s skinned alike" % [id, mi.name])
		var apa := a.get_node_or_null("AnimationPlayer") as AnimationPlayer
		var apb := b.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if apa != null:
			check(apb != null and apa.get_animation_list() == apb.get_animation_list(), "%s: the same clips" % id)
			var ta: Array = []
			var tb: Array = []
			for c in apa.get_animation_list():
				for t in apa.get_animation(c).get_track_count():
					ta.append(str(apa.get_animation(c).track_get_path(t)))
				for t in apb.get_animation(c).get_track_count():
					tb.append(str(apb.get_animation(c).track_get_path(t)))
			check(ta == tb, "%s: the same tracks (%d)" % [id, ta.size()])
		check_eq((two[1]["info"]["materials"] as Dictionary).keys(), (two[0]["info"]["materials"] as Dictionary).keys(), "%s: the facts' materials" % id)
		var inked := false
		for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				inked = inked or mi.mesh.surface_get_name(s).begins_with("KIT_Ink")
		check(not inked, "%s: KIT_Ink never drawn" % id)
		a.free()
		b.free()


## Each cage point's weights and each drawn vertex's sum to 1; the weighted objects only where the old was weighted.
func test_weights_sum_to_one() -> void:
	for id: String in SOME:
		var two: Array = _both(id)
		var worst := 0.0
		for L: Dictionary in two[1]["ecm"]["layers"]:
			for o: Dictionary in L["objects"]:
				if not o.has("ww"):
					continue
				var ww: PackedFloat32Array = o["ww"]
				for i in ww.size() / 4:
					worst = maxf(worst, absf(ww[i * 4] + ww[i * 4 + 1] + ww[i * 4 + 2] + ww[i * 4 + 3] - 1.0))
		var b: Node = (two[1]["scene"] as PackedScene).instantiate()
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
		var ec: Dictionary = _both(id)[1]
		var ids: Array = (ec["ecm"]["layers"] as Array).map(func(L): return str(L["id"]))
		if B.GEAR.has(id):
			check(ids == ["part:" + id], "%s: one layer of its own (%s)" % [id, ids])
		else:
			check(not ids.any(func(x): return str(x).begins_with("part:")) and ids.has("body"), "%s: Body (+ Detail), no gear (%s)" % [id, ids])
			var mats: Dictionary = ec["info"]["materials"]
			check(not mats.keys().any(func(k): return str(k).begins_with("MIN_Rifle") or str(k).begins_with("MIN_Bow") or str(k).begins_with("MIN_Axe")), "%s: no weapon in its body" % id)


## The shapes kept: the EC build's bounds within a few millimetres of the old's, at rest.
func test_shape_kept() -> void:
	for id: String in SOME:
		var two: Array = _both(id)
		var a: Node = (two[0]["scene"] as PackedScene).instantiate()
		var b: Node = (two[1]["scene"] as PackedScene).instantiate()
		for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
			var mj := b.get_node(a.get_path_to(mi)) as MeshInstance3D
			var ab := mi.mesh.get_aabb()
			var bb := mj.mesh.get_aabb()
			var d := maxf((ab.position - bb.position).length(), (ab.end - bb.end).length())
			check(d < 0.005, "%s: %s's bounds kept (%.4f m off)" % [id, mi.name, d])
		a.free()
		b.free()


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
