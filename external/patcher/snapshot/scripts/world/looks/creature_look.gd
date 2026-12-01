class_name CreatureLook
extends RefCounted
## The planet animals' bodies (CosmosCreature builds a species with it - CosmosFauna's table - and walks it, swings
## its legs, flaps its wings): each species an ECurve model, art/models/fauna/<species>.glb (on 2026-12-01 made
## them once; edited in Morpheas's modelling - the Models browser's Creatures), its solids grouped by what moves them:
## "Body", "Head", "Leg1".."Leg8", "Tail", "WingL" / "WingR", "Tentacle1".. - a solid's group its name up to "_"
## (Head_EyeL is the head's). The groups' pivots are laid out here from the species' numbers (pivots(): the hips, the
## head, the tail's root, the wings' roots - where the gait turns them); each group's solids are one mesh shared by
## every animal of the species (FaunaModels), in the species' skin (creature.gdshader: c1, c2, pattern, glow; a
## vertex's COLOR r 0 - an eye, lit in `eyes`; g 0 - a cap, plain c2).
## (The fox, the mushroom mammoth, the dragonfly and the aeromanta are models on rigs and shaders of their own.)

const SHADER := preload("res://shaders/world/creature.gdshader")
const EYE_GLOW := 2.5
const SEEN := 220.0             # m: drawn within this
## The groups made with their own pivots (anything else in a model rides on the body).
const MOVED := ["Head", "Tail", "WingL", "WingR"]


## Its species' model: a planet's own designs ride on the body of the species they were matched to (body_of).
static func model_of(k: Dictionary) -> String:
	return FaunaModels.fauna(str(k.get("body_of", k.get("id", "goat"))))


## Its model's meshes started on a worker.
static func start(k: Dictionary) -> void:
	FaunaModels.start(model_of(k), "groups")


## The species' skin.
static func material(k: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("c1", k["c1"])
	m.set_shader_parameter("c2", k["c2"])
	m.set_shader_parameter("pattern", int(k["pattern"]))
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	m.set_shader_parameter("glow", float(k.get("glow", 0.0)))
	m.set_shader_parameter("eyes", (k["eyes"] as Color) * EYE_GLOW)
	return m


## Where the body sits (its hips' height, unit space - the model's own; CosmosCreature scales it by the species' size).
static func body_y(k: Dictionary) -> float:
	var b: Vector3 = k["body"]
	return (float(k["leg_len"]) if int(k["legs"]) > 0 else b.y * 0.45) + b.y * 0.35


## The pivots, in the body's space: {legs [[place, gait phase, splay (z turn)]], head place, tail place (or null),
## wings [[place, side]], tentacles [[place, angle]]} - forward is -z.
static func pivots(k: Dictionary) -> Dictionary:
	var b: Vector3 = k["body"]
	var legs := []
	var pairs: int = int(k["legs"]) / 2
	for i in pairs:
		var z := 0.0 if pairs == 1 else lerpf(-b.z * 0.32, b.z * 0.32, float(i) / (pairs - 1))
		for side in [-1.0, 1.0]:
			legs.append([Vector3(side * b.x * 0.38, 0.0, z), (0.0 if side < 0 else PI) + i * PI * 0.5, side * 0.75 if k.get("splay", false) else 0.0])
	var neck: float = k["neck"]
	var wings := []
	if float(k.get("wings", 0.0)) > 0.0:
		for side in [-1.0, 1.0]:
			wings.append([Vector3(side * b.x * 0.35, b.y * 0.2, -b.z * 0.05), side])
	var tent := []
	for i in int(k.get("tentacles", 0)):
		var a := TAU * i / float(k["tentacles"])
		tent.append([Vector3(cos(a) * b.x * 0.3, -b.y * 0.3, sin(a) * b.z * 0.3), a])
	return {"legs": legs, "head": Vector3(0, b.y * 0.25 + neck * 0.7, -b.z * 0.5 - neck * 0.3),
		"tail": Vector3(0, b.y * 0.1, b.z * 0.5) if float(k["tail"]) > 0.15 else null, "wings": wings, "tentacles": tent}


## Each group's pivot at rest in the model's space (the ground under the animal, unit space): {group: Transform3D}.
static func rest(k: Dictionary) -> Dictionary:
	var pv := pivots(k)
	var body := Transform3D(Basis(), Vector3(0, body_y(k), 0))
	var out := {"Body": body, "Head": body * Transform3D(Basis(), pv["head"])}
	for i in (pv["legs"] as Array).size():
		var l: Array = pv["legs"][i]
		out["Leg%d" % (i + 1)] = body * Transform3D(Basis.from_euler(Vector3(0, 0, float(l[2]))), l[0])
	if pv["tail"] != null:
		out["Tail"] = body * Transform3D(Basis(), pv["tail"])
	for w: Array in pv["wings"]:
		out["WingL" if float(w[1]) < 0.0 else "WingR"] = body * Transform3D(Basis(), w[0])
	for i in (pv["tentacles"] as Array).size():
		out["Tentacle%d" % (i + 1)] = body * Transform3D(Basis(), pv["tentacles"][i][0])
	return out


## A species' pivots into its `body` (a node at its hips' height): {legs [[pivot, gait phase]], head, tail (or null),
## wings [[pivot, side]], tentacles [[pivot, angle]], groups {group: its pivot}} - their meshes put on by fill() once its
## model's in.
static func attach(body: Node3D, k: Dictionary) -> Dictionary:
	var pv := pivots(k)
	var legs: Array = []
	var groups := {"Body": body}
	for i in (pv["legs"] as Array).size():
		var l: Array = pv["legs"][i]
		var piv := Node3D.new()
		piv.position = l[0]
		piv.rotation.z = float(l[2])   # (an insect's legs, out to the sides)
		body.add_child(piv)
		legs.append([piv, l[1]])
		groups["Leg%d" % (i + 1)] = piv
	var head := Node3D.new()
	head.position = pv["head"]
	body.add_child(head)
	groups["Head"] = head
	var tail: Node3D = null
	if pv["tail"] != null:
		tail = Node3D.new()
		tail.position = pv["tail"]
		body.add_child(tail)
		groups["Tail"] = tail
	var wings: Array = []
	for w: Array in pv["wings"]:
		var piv := Node3D.new()
		piv.position = w[0]
		body.add_child(piv)
		wings.append([piv, w[1]])
		groups["WingL" if float(w[1]) < 0.0 else "WingR"] = piv
	var tentacles: Array = []
	for i in (pv["tentacles"] as Array).size():
		var t: Array = pv["tentacles"][i]
		var piv := Node3D.new()
		piv.position = t[0]
		body.add_child(piv)
		tentacles.append([piv, t[1]])
		groups["Tentacle%d" % (i + 1)] = piv
	return {"legs": legs, "head": head, "tail": tail, "wings": wings, "tentacles": tentacles, "groups": groups}


static var _meshes := {}   # model path -> {group: ArrayMesh} (shared)


## (Main thread) Its model's meshes onto its pivots (`parts`: attach()'s) - false while the model's still being read.
static func fill(parts: Dictionary, k: Dictionary, mat: Material) -> bool:
	var path := model_of(k)
	if not FaunaModels.is_ready(path, "groups"):
		return false
	if not _meshes.has(path):
		var d: Dictionary = FaunaModels.arrays(path, "groups")
		var ms := {}
		for g in d:
			ms[g] = FaunaModels.mesh_of(d[g])
		_meshes[path] = ms
	var meshes: Dictionary = _meshes[path]
	var at := rest(k)
	var groups: Dictionary = parts["groups"]
	for g in meshes:
		var piv: Node3D = groups.get(g, groups["Body"])
		var home: Transform3D = at.get(g, at["Body"]) if groups.has(g) else at["Body"]
		var mi := MeshInstance3D.new()
		mi.name = "Mesh_" + str(g)
		mi.mesh = meshes[g]
		mi.material_override = mat
		mi.transform = home.affine_inverse()   # (the model's space under its pivot)
		mi.visibility_range_end = SEEN
		var box := (meshes[g] as ArrayMesh).get_aabb()
		if box.size.length() < 0.5:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piv.add_child(mi)
	return true


## (A save in Morpheas) The species' meshes made again.
static func forget(path := "") -> void:
	if path == "":
		_meshes.clear()
	else:
		_meshes.erase(path)
