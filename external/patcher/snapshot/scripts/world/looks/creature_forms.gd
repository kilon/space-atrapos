extends RefCounted
## The animals' own forms: a species with "form" in CosmosFauna.SPECIES has its body, head and coverings sculpted here
## after its reference picture (external/images/forest_creatures*.png), in place of the kit's general ones - on the same
## pivots (CreatureLook.dress: the legs, the head, the tail, the wings the gait turns), of the kit's own pieces
## (CreatureMesh's shapes and SECS below), joined, kept and drawn as the rest. Few triangles: 3,000 to 6,000 an animal.
## Feathers, fur tufts and petals are pieces of kind PAINT (creature.gdshader): `tone` their colour, `mask` their tip's -
## a step of the species' palette c1, c2, c3, c4, then a dark one, a moss green, a lit pale blue.
## No class_name (loaded by path - live code).

const BEASTS := "res://scripts/world/looks/creature_beasts.gd"   # (the rest of the animals')
const PAINT := 15
const STEP := 0.125   # (a palette step in COLOR r / a)
enum {C1, C2, C3, C4, DARK, MOSS, LIT}

## Lofted forms: "axis" (z: front to back, y: upward), "rows" [along, centre across, half width, half height (depth),
## below x := 1, squareness := 0], "rings"; "pale": which way its pale side faces.
const SECS := {
	"owl_body": {"axis": "y", "rings": 11, "pale": Vector3(0, -0.15, -1), "rows": [[-0.24, 0.17, 0.0, 0.0], [-0.21, 0.15, 0.1, 0.1], [-0.12, 0.08, 0.19, 0.18], [0.02, 0.02, 0.225, 0.21],
		[0.17, -0.02, 0.245, 0.22], [0.32, -0.04, 0.215, 0.195], [0.44, -0.05, 0.17, 0.16], [0.52, -0.05, 0.12, 0.12], [0.55, -0.05, 0.0, 0.0]]},
	"owl_head": {"axis": "z", "rings": 9, "pale": Vector3(0, -0.4, -1), "rows": [[-0.46, -0.06, 0.12, 0.14], [-0.4, -0.03, 0.34, 0.33], [-0.24, 0.0, 0.5, 0.45], [0.0, 0.03, 0.56, 0.49],
		[0.22, 0.02, 0.5, 0.45], [0.4, -0.03, 0.32, 0.31], [0.5, -0.06, 0.0, 0.0]]},
	"goat_head": {"axis": "z", "rings": 14, "pale": Vector3(0, -0.8, -0.6), "rows": [[-1.2, -0.42, 0.0, 0.0], [-1.17, -0.42, 0.13, 0.12], [-1.05, -0.38, 0.2, 0.19, 1.0, 0.2], [-0.8, -0.27, 0.2, 0.22, 1.0, 0.15], [-0.5, -0.12, 0.27, 0.31],
		[-0.22, 0.02, 0.38, 0.4], [0.02, 0.05, 0.42, 0.44], [0.25, 0.01, 0.38, 0.4], [0.42, -0.06, 0.26, 0.28], [0.5, -0.08, 0.0, 0.0]]},
	"pumpkin": {"axis": "z", "rings": 8, "lobes": 7, "rows": [[-0.5, 0.0, 0.0, 0.0], [-0.47, 0.0, 0.2, 0.2], [-0.32, 0.0, 0.42, 0.42], [0.0, 0.0, 0.5, 0.5], [0.32, 0.0, 0.42, 0.42], [0.47, 0.0, 0.2, 0.2], [0.5, 0.0, 0.0, 0.0]]},
	"lantern": {"axis": "y", "rings": 7, "rows": [[-0.5, 0.0, 0.0, 0.0], [-0.36, 0.0, 0.1, 0.1], [-0.05, 0.0, 0.3, 0.3], [0.18, 0.0, 0.26, 0.26], [0.32, 0.0, 0.12, 0.12], [0.5, 0.0, 0.05, 0.05]]},
	"snake_body": {"axis": "path", "rings": 60, "pale": Vector3(0, -0.5, -1), "rows": []},
	"snake_hood": {"axis": "y", "rings": 10, "pale": Vector3(0, 0, -1), "rows": [[-0.04, -1.19, 0.0, 0.0], [0.03, -1.17, 0.13, 0.05], [0.16, -1.13, 0.25, 0.06], [0.3, -1.12, 0.31, 0.06], [0.42, -1.17, 0.26, 0.07], [0.52, -1.3, 0.16, 0.07], [0.56, -1.42, 0.0, 0.0]]},
	"snake_head": {"axis": "z", "rings": 12, "pale": Vector3(0, -1, -0.2), "rows": [[-0.95, -0.08, 0.0, 0.0], [-0.92, -0.07, 0.15, 0.1, 0.8], [-0.75, -0.03, 0.24, 0.17, 0.8, 0.3], [-0.45, 0.02, 0.3, 0.24, 0.8, 0.3], [-0.12, 0.06, 0.44, 0.32, 0.85, 0.2],
		[0.16, 0.05, 0.48, 0.33, 0.9], [0.42, 0.0, 0.38, 0.28], [0.65, -0.04, 0.26, 0.22]]},
}


## The shape of a "form:<name>:<sides>" key.
static func shape(name: String, sides: int) -> Array:
	var more: Dictionary = (load(BEASTS) as GDScript).get_script_constant_map()["SECS"]
	var d: Dictionary = SECS[name] if SECS.has(name) else more[name]
	if name == "snake_body":
		return _pale(CreatureMesh.loft(_snake_path(), sides, int(d["rings"])), d["pale"])
	var secs: Array = CreatureMesh._z(d["rows"]) if str(d["axis"]) == "z" else (d["rows"] as Array).map(func(r: Array) -> Array: return [Vector3(0, r[0], r[1]), r[2], r[3]])
	var a := CreatureMesh.loft(secs, sides, int(d["rings"]), {} if str(d["axis"]) == "z" else {"up": Vector3.BACK})
	if d.has("lobes"):   # (a pumpkin's: furrowed from end to end - the normals left: its furrows drawn by their shade)
		var vs: PackedVector3Array = a[0]
		for i in vs.size():
			var q := absf(cos(atan2(vs[i].y, vs[i].x) * float(d["lobes"]) * 0.5))
			vs[i] = Vector3(vs[i].x * (1.0 - 0.14 * pow(1.0 - q, 2.0)), vs[i].y * (1.0 - 0.14 * pow(1.0 - q, 2.0)), vs[i].z)
		a[0] = vs
	if d.has("pale"):
		_pale(a, d["pale"])
	return a


## Shape `a`, pale (COLOR r) where it faces `to`.
static func _pale(a: Array, to: Vector3) -> Array:
	var t := to.normalized()
	var ns: PackedVector3Array = a[1]
	var cs: PackedColorArray = a[3]
	for i in cs.size():
		cs[i].r = smoothstep(0.1, 0.75, ns[i].dot(t))
	a[3] = cs
	return a


## A snake's body, reared: down from its head in an S, then along the ground in its coils (units - CosmosFauna's
## "serpent" box, 0.35 x 0.3 x 3).
static func _snake_path() -> Array:
	var out: Array = []
	for r: Array in [[0.5, -1.52, 0.1, 0.09], [0.5, -1.38, 0.115, 0.1], [0.42, -1.23, 0.13, 0.11], [0.28, -1.16, 0.145, 0.125], [0.1, -1.2, 0.165, 0.15], [-0.03, -1.26, 0.185, 0.165], [-0.09, -1.1, 0.195, 0.175]]:
		out.append([Vector3(0, r[0], r[1]), r[2], r[3], 0.85])
	for i in range(1, 19):
		var t := i / 18.0
		var w := lerpf(0.2, 0.085, smoothstep(0.35, 1.0, t))
		out.append([Vector3(0.5 * sin(t * PI * 3.5) * pow(sin(PI * minf(t, 1.0)), 0.7), -0.24 + w * 0.7, lerpf(-1.02, 1.5, t)), w, w * 0.88, 0.75])
	return out


## Species `k`'s pieces made its form's (`parts`: the pivots - "head", "tail", "wings" [[pivot, side]...], "legs"
## [[hip, , knee, ]...]).
static func rework(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	if (load(BEASTS) as GDScript).call("rework", kit, body, parts, k):
		return
	match str(k["form"]):
		"owl":
			_owl(kit, body, parts, k)
		"pack_goat":
			_pack_goat(kit, body, parts, k)
		"hooded_snake":
			_hooded_snake(kit, body, parts, k)
		"drakaina":
			_drakaina(kit, body, parts, k)


## The kit's own pieces of these parts taken away (an id ending "*": all that begin so).
static func _drop(kit, ids: Array) -> void:
	kit.pieces = (kit.pieces as Array).filter(func(p) -> bool:
		for id: String in ids:
			if p.part == id or id.ends_with("*") and str(p.part).begins_with(id.trim_suffix("*")):
				return false
		return true)


## A feather (a tuft, a petal): a slim blade from `at` along `dir`, `ln` long, `w` wide, its flat side facing `face`;
## coloured `base`, its tip `tip`.
static func _feather(kit, on: Node3D, at: Vector3, dir: Vector3, face: Vector3, ln: float, w: float, part: String, base: int, tip: int, thick := 0.14) -> void:
	var d := dir.normalized()
	var p = CreatureLook._part(kit, "blade:4", on, at + d * ln * 0.46, Vector3(w, ln, w * thick), part, PAINT)
	p.rotation = CreatureLook._aim(d, face)
	p.tone = base * STEP
	p.mask = tip * STEP


# ------------------------------------------------------------------ the owl

## Upright; a broad head under two great brow plumes, blue discs round lit eyes, a cream breast in rows of feathers,
## orange coverts over blue flight feathers with eye-spots, feathered thighs over its bare feet.
static func _owl(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var L := CreatureLook
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["body", "head", "head#tuft*", "head#eye*", "legs#wing*", "tail*"])
	L._part(kit, "form:owl_body:14", body, Vector3.ZERO, Vector3.ONE, "body")
	# Its breast: rows of feathers lapping down, cream, tipped brown.
	for row in 5:
		var y := 0.42 - row * 0.115
		var n := 5 + (row + 1) % 2
		for i in n:
			var a := lerpf(-1.05, 1.05, (i + 0.5) / n)
			var r := 0.17 + 0.08 * sin(PI * (row + 0.9) / 5.2)
			var o := Vector3(sin(a), 0.0, -cos(a))
			_feather(kit, body, Vector3(o.x * r * 1.05, y, -0.03 + 0.02 * row + o.z * r * 0.92), Vector3(o.x * 0.12, -1.0, o.z * 0.12 + 0.02 * row), o, 0.17, 0.13, "body#breast", C2, C1 if (i + row) % 2 else C3)
	# Its mantle: brown, tipped cream, down its back.
	for row in 3:
		for i in 5:
			var a := lerpf(-1.0, 1.0, (i + 0.5) / 5.0) + PI
			var o := Vector3(sin(a), 0.0, -cos(a))
			_feather(kit, body, Vector3(o.x * 0.21, 0.4 - row * 0.17, -0.02 + 0.035 * row + o.z * 0.2), Vector3(o.x * 0.1, -1.0, 0.22), o, 0.27, 0.17, "body#mantle", C1, C3 if row == 2 else C2)
	# Its ruff, round its neck.
	for i in 12:
		var a := TAU * i / 12.0
		var o := Vector3(sin(a), 0.0, -cos(a))
		_feather(kit, body, Vector3(0, 0.475, -0.05) + o * 0.13, Vector3(o.x * 0.75, -0.75, o.z * 0.75), o + Vector3.UP * 0.6, 0.18, 0.12, "body#ruff", C2 if o.z < 0.3 else C1, C1 if o.z < 0.3 else C2)
	# Its head: the skull, a disc round each eye - rays of blue, tipped cream -, the brow plumes, its beak and beard.
	L._part(kit, "form:owl_head:14", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	for sd: float in [-1.0, 1.0]:
		var c := Vector3(sd * 0.215, 0.0, -0.455) * hs
		var f := Vector3(sd * 0.36, 0.06, -0.93).normalized()
		var u := Vector3.UP.cross(f).normalized()
		var v := f.cross(u)
		for i in 11:
			var a := TAU * (i + 0.5) / 11.0
			var d := u * cos(a) + v * sin(a)
			_feather(kit, head, c + d * hs * 0.07 + f * hs * 0.02, d - f * 0.34, f, hs * 0.3, hs * 0.18, "head#disc" + ("L" if sd < 0 else "R"), C4, C2, 0.3)
		var eye = L._part(kit, "eye:10", head, c - f * hs * 0.05, Vector3.ONE * hs * 0.25, "head#eye" + ("L" if sd < 0 else "R"), L.EYE)
		eye.rotation = L._aim(f, Vector3.UP)
		# (the brow: a long plume from over its beak, out and up past its head; a shorter one under it, a dark one behind)
		var s := "L" if sd < 0 else "R"
		var root := Vector3(sd * 0.0, 0.02, -0.53) * hs
		_feather(kit, head, root, Vector3(sd * 0.92, 0.56, 0.1), Vector3(0, 0.5, -1), hs * 1.05, hs * 0.23, "head#tuft" + s, C2, C1, 0.4)
		_feather(kit, head, root + Vector3(sd * 0.1, 0.17, 0.05) * hs, Vector3(sd * 0.9, 0.66, 0.24), Vector3(0, 0.55, -1), hs * 0.86, hs * 0.2, "head#tuft" + s, C3, C2, 0.4)
		_feather(kit, head, root + Vector3(sd * 0.2, 0.3, 0.16) * hs, Vector3(sd * 0.8, 0.72, 0.45), Vector3(0, 0.4, -1), hs * 0.62, hs * 0.18, "head#tuft" + s, C1, C4, 0.4)
	for i in 5:   # (its crown, laid back)
		var a := lerpf(-0.9, 0.9, i / 4.0)
		_feather(kit, head, Vector3(sin(a) * 0.36, 0.42 * cos(a) + 0.06, -0.2) * hs, Vector3(sin(a) * 0.3, 0.18, 1.0), Vector3(sin(a), 1, 0), hs * 0.55, hs * 0.26, "head#crown", C1, C4 if i % 2 else C2)
	var bk = L._part(kit, "muzzle:bird:8", head, Vector3(0, -0.1, -0.52) * hs, Vector3(0.18, 0.3, 0.32) * hs, "head", L.CLAW)
	bk.mask = 1.0
	bk.rotation.x = -0.75
	for i in 3:
		_feather(kit, head, Vector3((i - 1) * 0.08, -0.2, -0.42) * hs, Vector3((i - 1) * 0.35, -1.0, -0.12), Vector3.FORWARD, hs * 0.26, hs * 0.12, "head#beard", C2, C3)
	# Its wings (each on its pivot: out along x, its trailing edge +z): the arm, two rows of coverts, the flight feathers.
	for w: Array in parts["wings"]:
		var piv: Node3D = w[0]
		var sd := float(w[1])
		var id := "legs#wing" + ("L" if sd < 0 else "R")
		piv.position = Vector3(sd * 0.2, 0.34, 0.0)
		var span := float(k["wings"]) * 0.62
		var arm = L._part(kit, "limb:6:2", piv, Vector3(sd * span * 0.3, 0.0, 0.0), Vector3(0.1, span * 0.34, 0.075), id, PAINT)
		arm.rotation = L._aim(Vector3(sd, 0, 0), Vector3.UP)
		arm.tone = C1 * STEP
		arm.mask = C3 * STEP
		for i in 9:   # (the flight feathers: inner short and straight back, outer long, fanned out to the wing's end)
			var t := i / 8.0
			var a := lerpf(1.45, 0.12, pow(t, 1.3))
			_feather(kit, piv, Vector3(sd * lerpf(0.06, span * 0.6, t), -0.012 + 0.003 * i, 0.03), Vector3(sd * cos(a), 0, sin(a)), Vector3.UP, lerpf(0.3, 0.52, sin(t * 2.0)), 0.125, id, C4, C4 if i % 3 == 1 else DARK, 0.1)
		for i in 7:
			var t := i / 6.0
			var a := lerpf(1.5, 0.5, t)
			_feather(kit, piv, Vector3(sd * lerpf(0.03, span * 0.58, t), 0.022, 0.0), Vector3(sd * cos(a), 0, sin(a)), Vector3.UP, 0.25, 0.13, id, C3, C2 if i % 2 else C1, 0.14)
		for i in 5:
			var t := i / 4.0
			var a := lerpf(1.5, 0.8, t)
			_feather(kit, piv, Vector3(sd * lerpf(0.0, span * 0.5, t), 0.045, -0.035), Vector3(sd * cos(a), 0, sin(a)), Vector3.UP, 0.16, 0.12, id, C1, C2, 0.16)
	# Its tail: five long feathers from its rump.
	var tail: Node3D = parts["tail"]
	if tail != null:
		tail.position = Vector3(0, -0.12, 0.16)
		for i in 5:
			var a := (i - 2) * 0.2
			_feather(kit, tail, Vector3(a * 0.12, 0.004 * absi(i - 2), 0), Vector3(sin(a), -0.72, 0.7), Vector3(0, 0.7, 0.72), 0.4 - 0.03 * absi(i - 2), 0.12, "tail", C4 if i % 2 else C1, C2 if i % 2 else C3, 0.1)
	# Its thighs.
	for l: Array in parts["legs"]:
		var hip: Node3D = l[0]
		var s := "legs#HL" if hip.position.x < 0.0 else "legs#HR"
		for i in 6:
			var a := TAU * i / 6.0
			var o := Vector3(sin(a), 0, cos(a))
			_feather(kit, hip, Vector3(0, -0.1, 0) + o * 0.05, Vector3(o.x * 0.16, -1, o.z * 0.16), o, 0.2, 0.12, s, C2, C1)


# ------------------------------------------------------------------ the pack goat (the towns' "donkey")

## A piece of PAINT: shape `key`, `base` to `tip`.
static func _paint(kit, key: String, on: Node3D, at: Vector3, size: Vector3, part: String, base: int, tip := -1) -> Variant:
	var p = CreatureLook._part(kit, key, on, at, size, part, PAINT)
	p.tone = base * STEP
	p.mask = (base if tip < 0 else tip) * STEP
	return p


## A strap or a rope: a flat band from `a` to `b`, its flat side facing `face`.
static func _strap(kit, on: Node3D, a: Vector3, b: Vector3, face: Vector3, w: float, part: String, col := DARK) -> void:
	var p = _paint(kit, "limb:4:1", on, (a + b) * 0.5, Vector3(w, a.distance_to(b) * 0.53, w * 0.45), part, col)
	p.rotation = CreatureLook._aim((b - a).normalized(), face)


## Cream under an indigo back, a long fine face, ear plumes swept back in pairs, a moss beard, a lantern on a cord from
## its cheek; its load: moss and blossoms heaped on its back, a bedroll, a great gourd in ropes each side; a tail of
## dark feathers, tufts at its elbows, round knees.
static func _pack_goat(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var L := CreatureLook
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["head", "head#ear*", "tail*", "body#pack"])
	L._part(kit, "form:goat_head:12", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		var face := Vector3(sd, 0.15, 0.2)
		# (three plumes a side: the long blue one, an orange one over it, a dark one behind)
		_feather(kit, head, Vector3(sd * 0.26, 0.3, 0.0) * hs, Vector3(sd * 0.32, 0.75, 0.95), face, hs * 2.1, hs * 0.5, "head#ear" + s, C3, C2, 0.2)
		_feather(kit, head, Vector3(sd * 0.32, 0.22, 0.1) * hs, Vector3(sd * 0.62, 0.45, 1.0), face, hs * 1.75, hs * 0.46, "head#ear" + s, C4, C2, 0.2)
		_feather(kit, head, Vector3(sd * 0.16, 0.38, -0.1) * hs, Vector3(sd * 0.14, 1.0, 0.72), face, hs * 1.5, hs * 0.34, "head#ear" + s, C4, C4, 0.2)
		# (nostril, mouth, cheek tuft)
		var no = _paint(kit, "limb:5:1", head, Vector3(sd * 0.135, -0.36, -1.1) * hs, Vector3(0.05, 0.05, 0.03) * hs, "head", DARK)
		no.rotation = Vector3(0.5, 0, sd * 0.6)
		_strap(kit, head, Vector3(sd * 0.185, -0.5, -1.02) * hs, Vector3(sd * 0.25, -0.34, -0.55) * hs, Vector3(sd, 0, 0), hs * 0.035, "head")
		_feather(kit, head, Vector3(sd * 0.32, -0.12, 0.05) * hs, Vector3(sd * 0.25, -0.5, 0.9), face, hs * 0.6, hs * 0.26, "head", C2, C3, 0.2)
	for i in 3:
		_feather(kit, head, Vector3((i - 1) * 0.07, -0.52, -0.98 + 0.06 * absi(i - 1)) * hs, Vector3((i - 1) * 0.12, -1, 0.06), Vector3.FORWARD, hs * (0.72 - 0.16 * absi(i - 1)), hs * 0.15, "head#beard", MOSS, MOSS, 0.3)
	var lp := Vector3(-0.36, -0.2, -0.12) * hs   # (the lantern on its cord)
	_strap(kit, head, lp, lp + Vector3(0, -hs * 0.7, 0), Vector3.FORWARD, hs * 0.03, "head#lantern")
	_paint(kit, "form:lantern:8", head, lp + Vector3(0, -hs * 0.98, 0), Vector3(0.6, 0.66, 0.6) * hs, "head#lantern", LIT, C3)
	# Its mane: short, down the back of its neck.
	var n1 := Vector3(0, b.y * 0.5, -b.z * 0.36)
	for i in 6:
		var t := (i + 0.5) / 6.0
		_feather(kit, body, head.position.lerp(n1, t) + Vector3(0, hs * 0.3 * (1.0 - t), hs * 0.4 * (1.0 - t) + 0.05), Vector3(0, 0.75, 0.8), Vector3.RIGHT, 0.2, 0.1, "neck#mane", C4, C3, 0.3)
	# Its load.
	var y := b.y * 0.43
	for q: Array in [[Vector3(0, 0.04, 0.12), Vector3(0.95, 0.34, 0.5)], [Vector3(0.09, 0.14, 0.02), Vector3(0.55, 0.3, 0.26)], [Vector3(-0.08, 0.13, 0.24), Vector3(0.6, 0.32, 0.27)]]:
		_paint(kit, "ball:8", body, Vector3(0, y, 0) + q[0], Vector3(b.x, 1.0, b.z) * q[1], "body#pack", MOSS)
	var roll = _paint(kit, "limb:8:1", body, Vector3(0, y + 0.13, -0.26), Vector3(0.21, b.x * 0.5, 0.21), "body#pack", C3, C2)
	roll.rotation.z = PI * 0.5
	for sd: float in [-1.0, 1.0]:
		var c := Vector3(sd * b.x * 0.68, y - 0.13, 0.14)
		_paint(kit, "form:pumpkin:14", body, c, Vector3(0.4, 0.44, 0.52), "body#pack", C3)
		for i in 3:   # (its ropes: over it, from the heap down and under)
			var z := (i - 1) * 0.15
			var r := 0.225 if i == 1 else 0.19
			_strap(kit, body, c + Vector3(-sd * 0.14, 0.24, z), c + Vector3(sd * r * 0.75, r * 0.75, z), Vector3(sd * 0.5, 1, 0), 0.028, "body#pack")
			_strap(kit, body, c + Vector3(sd * r * 0.75, r * 0.78, z), c + Vector3(sd * r * 0.92, -r * 0.3, z), Vector3(sd, 0.2, 0), 0.028, "body#pack")
			_strap(kit, body, c + Vector3(sd * r * 0.92, -r * 0.3, z), c + Vector3(sd * r * 0.3, -r * 1.05, z), Vector3(sd, -0.5, 0), 0.028, "body#pack")
		_strap(kit, body, c + Vector3(sd * 0.2, 0.05, -0.2), c + Vector3(sd * 0.2, 0.05, 0.2), Vector3(sd, 0, 0), 0.026, "body#pack")
		for z: float in [-0.2, 0.42]:   # (the girths: down its flank, under its belly)
			_strap(kit, body, Vector3(sd * b.x * 0.36, y - 0.02, z), Vector3(sd * b.x * 0.49, -b.y * 0.16, z), Vector3(sd, 0.2, 0), 0.075, "body#pack", DARK)
			_strap(kit, body, Vector3(sd * b.x * 0.49, -b.y * 0.12, z), Vector3(0, -b.y * 0.47, z), Vector3(sd * 0.6, -0.8, 0), 0.075, "body#pack")
	for i in 7:   # (blossoms and leaves standing out of the moss)
		var a := i * 2.4
		var at := Vector3(sin(a) * b.x * 0.26, y + 0.2, 0.12 + cos(a * 1.3) * 0.2)
		_feather(kit, body, at, Vector3(sin(a) * 0.7, 1.0, cos(a) * 0.5), Vector3(cos(a), 0, sin(a)), 0.2 + 0.05 * (i % 3), 0.1, "body#pack", MOSS if i % 2 else C3, C3 if i % 2 else C2, 0.25)
	# Its tail: feathers hanging from its rump, dark, tipped blue and orange.
	var tail: Node3D = parts["tail"]
	if tail != null:
		for i in 7:
			var a := (i - 3) * 0.13
			_feather(kit, tail, Vector3(a * 0.15, 0.06 - 0.02 * absi(i - 3), -0.03), Vector3(a, -1.0, 0.62 - 0.12 * absi(i - 3)), Vector3(0, 0.4, 1), 0.72 - 0.07 * absi(i - 3), 0.14, "tail", DARK if i % 2 else C4, C4 if i % 2 else C3, 0.2)
	# Its elbows' tufts, its knees.
	for l: Array in parts["legs"]:
		var hip: Node3D = l[0]
		var fore := hip.position.z < 0.0
		var id := "legs#%s%s" % ["F" if fore else "H", "L" if hip.position.x < 0.0 else "R"]
		if fore:
			for i in 2:
				_feather(kit, hip, Vector3(0.02 * (i * 2 - 1), -0.16 - 0.08 * i, 0.1), Vector3(0, -0.9, 0.5), Vector3.RIGHT, 0.24, 0.1, id, C2, C3, 0.3)
		if l[2] != null:
			var kn = L._part(kit, "ball:8", l[2], Vector3(0, 0.0, -0.03 if fore else 0.02), Vector3(0.125, 0.15, 0.125), id)
			kn.tone = 1.0


# ------------------------------------------------------------------ the hooded snake

## Reared from its coils, a broad hood behind a long wedge of a head; cream plates under it, its back indigo with an
## orange edge; leaves and blossoms grown along it, a leaf at its tail's end; lit eyes.
static func _hooded_snake(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var L := CreatureLook
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["body", "head", "head#eye*"])
	L._part(kit, "form:snake_body:12", body, Vector3.ZERO, Vector3.ONE, "body")
	L._part(kit, "form:snake_hood:14", body, Vector3.ZERO, Vector3.ONE, "body#hood")
	L._part(kit, "form:snake_head:12", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		var f := Vector3(sd * 0.8, 0.3, -0.52).normalized()
		var eye = L._part(kit, "eye:8", head, Vector3(sd * 0.3, 0.15, -0.3) * hs, Vector3.ONE * hs * 0.2, "head#eye" + s, L.EYE)
		eye.rotation = L._aim(f, Vector3.UP)
		_feather(kit, head, Vector3(sd * 0.16, 0.24, -0.62) * hs, Vector3(sd * 0.32, 0.16, 1.0), Vector3(sd * 0.3, 1, 0), hs * 0.95, hs * 0.2, "head#brow" + s, C4, C3, 0.4)
		_strap(kit, head, Vector3(sd * 0.12, -0.12, -0.9) * hs, Vector3(sd * 0.4, -0.12, -0.1) * hs, Vector3(sd, 0, 0), hs * 0.03, "head")
		_strap(kit, head, Vector3(sd * 0.1, -0.02, -0.92) * hs, Vector3(sd * 0.13, 0.0, -0.84) * hs, Vector3(sd, 1, 0), hs * 0.045, "head")
		var fang = L._part(kit, "blade:4|j", head, Vector3(sd * 0.12, -0.17, -0.9) * hs, Vector3(0.055, 0.2, 0.05) * hs, "head#fang" + s, L.HORN)   # (|j: held above - its shader drops the jaw)
		fang.rotation = L._aim(Vector3(0, -1, 0.18).normalized(), Vector3.FORWARD)
		for i in 3:   # (its cheeks' scales, swept back)
			_feather(kit, head, Vector3(sd * 0.42, 0.1 - 0.12 * i, 0.1) * hs, Vector3(sd * (0.55 - 0.1 * i), 0.3 - 0.35 * i, 0.9), Vector3(sd, 0.3, 0), hs * 0.6, hs * 0.22, "head#cheek" + s, C2, C3, 0.35)
		for i in 5:   # (the hood's ribs: its edge in points)
			var t := i / 4.0
			_feather(kit, body, Vector3(sd * (0.13 + 0.12 * sin(PI * (0.25 + 0.7 * t))), 0.46 - 0.36 * t, -1.2 + 0.07 * sin(PI * t)), Vector3(sd * 0.9, 0.35 - 0.9 * t, 0.3), Vector3(0, 0, -1), 0.17, 0.1, "body#hood", C3, C2, 0.25)
		var fk := Vector3(sd * 0.25, -0.12, -1.0).normalized()   # (its tongue, forked)
		_strap(kit, head, Vector3(0, -0.12, -1.15) * hs, Vector3(0, -0.12, -1.15) * hs + fk * hs * 0.25, Vector3.UP, hs * 0.035, "head#tongue", C3)
	_strap(kit, head, Vector3(0, -0.11, -0.9) * hs, Vector3(0, -0.12, -1.17) * hs, Vector3.UP, hs * 0.045, "head#tongue", C3)
	# What grows on it: leaves up from its back, small to its middle, a clump there; blossoms between.
	var path := _snake_path()
	for i in 13:
		var j := 7 + i
		var e: Array = path[j]
		var at := (e[0] as Vector3) + Vector3(0, float(e[2]) * 0.7, 0)
		var big := 1.0 + 1.1 * exp(-pow((i - 6.0) / 1.8, 2.0))
		var a := i * 2.1
		_feather(kit, body, at, Vector3(sin(a) * 0.45, 1.0, 0.75), Vector3(cos(a), 0, 0.3), 0.17 * big, 0.075 * big, "body#leaf", MOSS if i % 3 == 0 else C3, C3 if i % 3 == 0 else C2, 0.2)
	var tail: Node3D = parts["tail"]
	if tail != null:
		var end := Vector3(0, 0.02, float(k["tail"]) * 0.9)
		for i in 3:
			_feather(kit, tail, end, Vector3((i - 1) * 0.5, 0.45, 1.0), Vector3(0, 1, -0.3), 0.36, 0.13, "tail", C3, C2, 0.2)


# ------------------------------------------------------------------ the drakaina

## What its picture has over the dragon's head and the coils CreatureLook makes: a crest of gold and orange plumes behind
## its horns and at its cheeks, a crest down its neck, a pair of feathered fins folded back behind its neck, a fan at
## its tail's tip.
static func _drakaina(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var hs: float = k["head"]
	var b: Vector3 = k["body"]
	var head: Node3D = parts["head"]
	_drop(kit, ["body#ridge"])
	for i in 5:
		var u := (i - 2) / 2.0
		_feather(kit, head, Vector3(u * 0.16, 0.24 - 0.04 * absf(u), 0.22) * hs, Vector3(u * 0.55, 0.62 - 0.2 * absf(u), 1.0), Vector3(u * 0.4, 1, -0.4), hs * (1.05 - 0.2 * absf(u)), hs * 0.28, "head#crest", C3, C2 if i % 2 else C4, 0.15)
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		for i in 4:
			_feather(kit, head, Vector3(sd * 0.3, 0.12 - 0.09 * i, 0.26) * hs, Vector3(sd * (0.75 - 0.06 * i), 0.42 - 0.34 * i, 0.9), Vector3(sd, 0.2, -0.6), hs * (0.85 - 0.1 * i), hs * 0.24, "head#frill" + s, C3 if i % 2 else MOSS, C2 if i % 2 else C3, 0.15)
		# (the fins: long feathers in two rows, from low on its flank behind the neck)
		for row in 2:
			for i in 6 - row:
				var t := i / 5.0
				var tb := 0.2 + 0.055 * i
				var e := CreatureMesh.serpent_at(tb, b.x, b.y)
				var at := Vector3(sd * e.x * 0.72, e.y + e.z * (0.5 + 0.2 * row), (tb - 0.5) * b.z)
				var ln := b.y * (2.3 - 0.9 * t) * (1.0 - 0.38 * row)
				_feather(kit, body, at, Vector3(sd * (0.5 + 0.12 * row), 0.95 - 0.5 * t, 1.0), Vector3(sd, 0.2, -0.5), ln, ln * 0.24, "body#fin" + s, [C4, MOSS][row], [C3, C2][row], 0.12)
	for i in 22:   # (its crest: leaning back, high on its neck)
		var tb := lerpf(0.05, 0.97, i / 21.0)
		var e := CreatureMesh.serpent_at(tb, b.x, b.y)
		var h := b.y * (0.34 + 0.5 * exp(-pow((tb - 0.1) / 0.12, 2.0)))
		_feather(kit, body, Vector3(0, e.y + e.z * 0.85, (tb - 0.5) * b.z), Vector3(0, 0.75, 1.0), Vector3.RIGHT, h, h * 0.42, "body#ridge", C3, C2 if i % 2 else C4, 0.15)
	var tail: Node3D = parts["tail"]
	if tail != null:
		for i in 5:
			var u := (i - 2) / 2.0
			_feather(kit, tail, Vector3(0, 0.02, float(k["tail"]) * 0.86), Vector3(u * 0.6, 0.35 - 0.2 * absf(u), 1.0), Vector3(0, 1, -0.3), b.y * (1.1 - 0.25 * absf(u)), b.y * 0.26, "tail", C3, C2, 0.15)
