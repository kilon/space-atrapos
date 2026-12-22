class_name CreatureMesh
extends RefCounted
## The shapes of the animals' kit (CreatureLook hangs them on its pivots): smooth skins through sections (loft) -
## torsos by body plan (a deep chest and a tucked waist, a barrel, a coiled serpent, a jelly's bell...), necks, skulls
## and muzzles, legs with their joints and feet (hooves, paws, a bird's toes, an insect's), ears, horns that curve
## and spiral, antlers, tails, wings, shells, mushroom caps - each made once (shape(key), any thread: a worker
## makes the game's) and joined into an animal's few meshes (Bin).
## A shape: [vertices, normals, uvs, colours, indices]. UV: round it, along it. COLOR r: a pale or inner side (an
## ear's inside, a wing's underside, a tail's tip), g: what it's made of (CreatureLook's kinds - set as it's joined),
## a: its hard or marked end (a muzzle's nose, a leg's hoof, an eye's pole).
## A key: the shape's name and numbers, "torso:hoof:14", "leg:hoof:hind:lo:8:0.1200:1.1450", "horn:spiral:8:0.80:0.04:1.00".

const CACHE := 900               # shapes kept (a Morpheas slider drags through many)
## The ECurve cages (track D6, on since S4): a shape's lofts made quad cages and
## meshed by the shared mesher - the same five arrays out, and a sixth: its cages ([[ECO, Transform3D]...]).
const CEC := preload("res://scripts/world/life/creature_ec.gd")

## Torsos in a unit box, front (-z) to back: [z, centre y, half width, half height above, x below, squareness].
const TORSO := {
	"hoof": [[-0.5, 0.02, 0.1, 0.12, 1.0], [-0.45, 0.02, 0.28, 0.3, 1.15], [-0.32, 0.03, 0.43, 0.44, 1.22], [-0.12, 0.0, 0.47, 0.4, 1.2], [0.08, 0.0, 0.47, 0.4, 1.02], [0.26, 0.02, 0.45, 0.42, 0.86], [0.4, 0.02, 0.38, 0.4, 0.82], [0.5, 0.0, 0.12, 0.16, 0.9]],
	"canine": [[-0.5, 0.04, 0.1, 0.12, 1.0], [-0.44, 0.04, 0.27, 0.3, 1.2], [-0.3, 0.04, 0.4, 0.43, 1.3], [-0.1, 0.02, 0.42, 0.4, 1.2], [0.1, 0.02, 0.4, 0.38, 0.9], [0.28, 0.04, 0.37, 0.38, 0.7], [0.42, 0.03, 0.33, 0.36, 0.72], [0.5, 0.0, 0.1, 0.14, 0.9]],
	"small": [[-0.5, -0.06, 0.1, 0.1, 1.0], [-0.42, -0.04, 0.3, 0.28, 1.1], [-0.25, 0.0, 0.42, 0.36, 1.15], [-0.02, 0.04, 0.47, 0.44, 1.05], [0.2, 0.05, 0.5, 0.48, 1.0], [0.38, 0.02, 0.44, 0.44, 1.0], [0.5, -0.04, 0.14, 0.16, 1.0]],
	"heavy": [[-0.5, 0.0, 0.16, 0.18, 1.0], [-0.44, 0.02, 0.36, 0.38, 1.1], [-0.28, 0.06, 0.48, 0.5, 1.05], [-0.05, 0.04, 0.5, 0.46, 1.12], [0.15, 0.02, 0.5, 0.44, 1.12], [0.32, 0.02, 0.47, 0.44, 1.0], [0.44, 0.0, 0.38, 0.4, 0.95], [0.5, -0.02, 0.14, 0.18, 1.0]],
	"shell": [[-0.5, -0.05, 0.14, 0.1, 1.0], [-0.4, -0.05, 0.36, 0.26, 0.8], [-0.2, -0.04, 0.46, 0.32, 0.7], [0.0, -0.04, 0.48, 0.34, 0.7], [0.2, -0.04, 0.46, 0.32, 0.7], [0.4, -0.05, 0.36, 0.26, 0.8], [0.5, -0.05, 0.12, 0.1, 1.0]],
	"insect": [[-0.5, 0.0, 0.06, 0.06, 1.0], [-0.42, 0.0, 0.26, 0.28, 1.0], [-0.3, 0.02, 0.33, 0.36, 1.0], [-0.19, 0.0, 0.24, 0.26, 1.0], [-0.12, -0.02, 0.16, 0.17, 1.0], [-0.02, 0.0, 0.36, 0.36, 1.0], [0.16, 0.03, 0.46, 0.44, 1.0], [0.33, 0.02, 0.42, 0.4, 1.0], [0.45, -0.02, 0.24, 0.22, 1.0], [0.5, -0.04, 0.04, 0.04, 1.0]],
	"bird": [[-0.5, -0.02, 0.12, 0.12, 1.0], [-0.42, -0.02, 0.3, 0.3, 1.15], [-0.25, 0.0, 0.43, 0.42, 1.2], [-0.02, 0.02, 0.47, 0.44, 1.1], [0.2, 0.04, 0.4, 0.36, 0.95], [0.38, 0.07, 0.26, 0.22, 0.85], [0.5, 0.09, 0.08, 0.07, 1.0]],
	"spider": [[-0.5, 0.0, 0.05, 0.05, 1.0], [-0.45, 0.0, 0.2, 0.15, 1.0], [-0.34, 0.01, 0.3, 0.21, 1.0], [-0.2, 0.0, 0.3, 0.2, 1.0], [-0.1, -0.01, 0.15, 0.12, 1.0], [-0.04, 0.02, 0.24, 0.24, 1.0], [0.1, 0.07, 0.44, 0.44, 1.0], [0.27, 0.09, 0.5, 0.5, 1.0], [0.42, 0.05, 0.36, 0.36, 1.0], [0.5, 0.0, 0.04, 0.04, 1.0]],
	"toad": [[-0.5, -0.06, 0.2, 0.14, 1.0], [-0.42, -0.04, 0.4, 0.3, 1.0], [-0.22, 0.02, 0.5, 0.44, 1.05], [0.02, 0.04, 0.5, 0.48, 1.1], [0.24, 0.0, 0.46, 0.42, 1.1], [0.42, -0.08, 0.34, 0.28, 1.0], [0.5, -0.12, 0.1, 0.1, 1.0]],
	"disc": [[-0.5, -0.02, 0.04, 0.06, 1.0], [-0.44, 0.0, 0.3, 0.3, 0.8], [-0.25, 0.0, 0.45, 0.46, 0.7], [0.0, 0.0, 0.5, 0.5, 0.7], [0.25, 0.0, 0.45, 0.46, 0.7], [0.44, 0.0, 0.3, 0.3, 0.8], [0.5, -0.02, 0.04, 0.06, 1.0]],
	"flyer": [[-0.5, 0.0, 0.08, 0.08, 1.0], [-0.42, 0.0, 0.34, 0.36, 1.0], [-0.28, 0.02, 0.46, 0.48, 1.0], [-0.14, 0.0, 0.4, 0.42, 1.0], [-0.04, -0.01, 0.24, 0.25, 1.0], [0.1, -0.02, 0.3, 0.3, 1.0], [0.3, -0.03, 0.26, 0.25, 1.0], [0.44, -0.04, 0.15, 0.14, 1.0], [0.5, -0.05, 0.03, 0.03, 1.0]],
}
## Skulls and muzzles in a unit box, front (-z) to back.
const SKULL := {
	"beast": [[-0.5, -0.08, 0.2, 0.2, 1.0], [-0.36, -0.03, 0.36, 0.36, 1.0], [-0.15, 0.02, 0.46, 0.47, 0.95], [0.1, 0.03, 0.48, 0.5, 0.9], [0.32, 0.0, 0.42, 0.44, 0.9], [0.5, -0.05, 0.2, 0.22, 1.0]],
	"round": [[-0.5, 0.0, 0.15, 0.15, 1.0], [-0.35, 0.0, 0.38, 0.38, 1.0], [-0.1, 0.0, 0.49, 0.49, 1.0], [0.15, 0.0, 0.49, 0.49, 1.0], [0.38, 0.0, 0.36, 0.36, 1.0], [0.5, 0.0, 0.12, 0.12, 1.0]],
}
const MUZZLE := {
	"hoof": [[-0.5, -0.1, 0.2, 0.16, 1.0, 0.3], [-0.44, -0.1, 0.34, 0.26, 1.0, 0.35], [-0.25, -0.07, 0.38, 0.3, 1.0, 0.25], [0.05, -0.02, 0.44, 0.4, 1.0, 0.1], [0.35, 0.04, 0.5, 0.5, 1.0], [0.5, 0.04, 0.3, 0.3, 1.0]],
	"canine": [[-0.5, 0.0, 0.14, 0.13, 1.0], [-0.44, 0.0, 0.25, 0.24, 1.0], [-0.2, 0.0, 0.32, 0.33, 1.0], [0.1, 0.02, 0.42, 0.44, 1.0], [0.4, 0.04, 0.5, 0.5, 1.0], [0.5, 0.04, 0.3, 0.3, 1.0]],
	"heavy": [[-0.5, 0.0, 0.3, 0.3, 1.0, 0.2], [-0.46, 0.0, 0.4, 0.4, 1.0, 0.2], [-0.3, 0.0, 0.4, 0.42, 1.0], [0.0, 0.02, 0.46, 0.48, 1.0], [0.35, 0.04, 0.5, 0.5, 1.0], [0.5, 0.04, 0.3, 0.3, 1.0]],
	"bird": [[-0.5, -0.36, 0.0, 0.0, 1.0], [-0.42, -0.22, 0.1, 0.15, 1.0], [-0.25, -0.02, 0.22, 0.27, 1.0], [0.0, 0.05, 0.34, 0.36, 1.0], [0.3, 0.05, 0.42, 0.4, 1.0], [0.5, 0.05, 0.3, 0.3, 1.0]],
	"serpent": [[-0.5, 0.0, 0.2, 0.12, 1.0], [-0.42, 0.0, 0.36, 0.22, 1.0], [-0.15, 0.0, 0.46, 0.3, 1.0], [0.2, 0.02, 0.5, 0.4, 1.0], [0.5, 0.04, 0.34, 0.3, 1.0]],
}
## A drakaina's head (head sizes, the head's pivot at 0; front -z): a long snout flat on top, a ridge where the brows
## sit, a broad cranium; its underside the mouth's line - and its lower jaw under it, the hinge behind the eyes.
const DRAGON_HEAD := [[-1.34, -0.03, 0.035, 0.03, 1.0, 0.4], [-1.28, -0.02, 0.1, 0.08, 0.8, 0.55], [-1.14, 0.0, 0.145, 0.115, 0.7, 0.7],
	[-0.9, 0.02, 0.165, 0.13, 0.66, 0.75], [-0.62, 0.04, 0.2, 0.15, 0.66, 0.75], [-0.38, 0.08, 0.26, 0.2, 0.64, 0.72], [-0.14, 0.11, 0.31, 0.25, 0.64, 0.65],
	[0.1, 0.11, 0.34, 0.26, 0.72, 0.55], [0.34, 0.07, 0.33, 0.24, 0.85, 0.45], [0.52, 0.02, 0.27, 0.2, 1.0, 0.3], [0.62, -0.01, 0.1, 0.08, 1.0, 0.2]]
const DRAGON_JAW := [[-1.24, -0.1, 0.03, 0.02, 1.0, 0.3], [-1.18, -0.105, 0.09, 0.05, 1.0, 0.5], [-0.92, -0.11, 0.135, 0.065, 1.1, 0.6],
	[-0.5, -0.12, 0.19, 0.08, 1.25, 0.6], [-0.1, -0.13, 0.27, 0.105, 1.3, 0.55], [0.2, -0.11, 0.31, 0.12, 1.2, 0.5], [0.38, -0.08, 0.24, 0.1, 1.0, 0.4],
	[0.46, -0.06, 0.06, 0.04, 1.0, 0.2]]
## Legs from the hip (0) down to the ground (1): [how far down, how far back (both x the leg's drop), half width,
## half depth (x the leg's thickness)]; the knee (the hock): the row the lower leg hangs from.
const LEG := {
	"hoof:fore": [[-0.06, 0.0, 0.25, 0.45], [0.0, 0.0, 0.56, 1.0], [0.16, -0.015, 0.72, 1.2], [0.33, 0.02, 0.6, 0.85], [0.47, 0.0, 0.48, 0.58], [0.58, -0.012, 0.47, 0.5], [0.72, 0.0, 0.33, 0.36], [0.87, 0.0, 0.4, 0.42], [0.94, -0.02, 0.38, 0.46], [1.0, -0.035, 0.52, 0.62]],
	"hoof:hind": [[-0.06, 0.0, 0.28, 0.55], [0.0, 0.0, 0.62, 1.25], [0.15, -0.06, 0.8, 1.45], [0.33, -0.08, 0.66, 1.05], [0.47, 0.03, 0.5, 0.72], [0.6, 0.13, 0.4, 0.5], [0.74, 0.105, 0.32, 0.36], [0.87, 0.06, 0.4, 0.42], [0.94, 0.03, 0.38, 0.46], [1.0, 0.01, 0.52, 0.62]],
	"paw:fore": [[-0.06, 0.0, 0.25, 0.45], [0.0, 0.0, 0.56, 1.0], [0.16, -0.015, 0.72, 1.2], [0.33, 0.02, 0.6, 0.85], [0.47, 0.0, 0.5, 0.58], [0.6, -0.012, 0.48, 0.5], [0.76, 0.0, 0.38, 0.4], [0.9, -0.01, 0.42, 0.46], [1.0, -0.02, 0.44, 0.5]],
	"paw:hind": [[-0.06, 0.0, 0.28, 0.55], [0.0, 0.0, 0.62, 1.25], [0.15, -0.06, 0.8, 1.45], [0.33, -0.08, 0.66, 1.05], [0.47, 0.03, 0.52, 0.7], [0.62, 0.13, 0.42, 0.5], [0.78, 0.09, 0.36, 0.4], [0.9, 0.04, 0.42, 0.46], [1.0, 0.02, 0.44, 0.5]],
	"pillar:fore": [[-0.05, 0.0, 0.3, 0.4], [0.0, 0.0, 0.6, 0.8], [0.2, 0.0, 0.66, 0.86], [0.42, 0.0, 0.56, 0.64], [0.56, -0.01, 0.54, 0.58], [0.78, 0.0, 0.46, 0.5], [0.93, 0.0, 0.54, 0.62], [1.0, -0.01, 0.6, 0.7]],
	"pillar:hind": [[-0.05, 0.0, 0.32, 0.45], [0.0, 0.0, 0.64, 0.9], [0.2, -0.03, 0.72, 0.98], [0.42, 0.0, 0.58, 0.68], [0.56, 0.05, 0.52, 0.58], [0.78, 0.03, 0.46, 0.5], [0.93, 0.01, 0.54, 0.62], [1.0, 0.0, 0.6, 0.7]],
	"bird:hind": [[-0.04, 0.0, 0.8, 1.0], [0.0, 0.0, 1.5, 2.0], [0.18, 0.0, 1.8, 2.3], [0.36, 0.04, 1.2, 1.4], [0.5, 0.06, 0.52, 0.52], [0.72, 0.03, 0.4, 0.4], [0.95, 0.0, 0.46, 0.46], [1.0, 0.0, 0.36, 0.36]],
}
const KNEE := {"hoof:fore": 5, "hoof:hind": 5, "paw:fore": 5, "paw:hind": 5, "pillar:fore": 4, "pillar:hind": 4, "bird:hind": 4}

static var _cache := {}
static var _lock := Mutex.new()


## What an animal's pieces are joined into: one mesh's arrays, each vertex with where it rests in the animal
## (CUSTOM0 - its markings run over the whole of it, whatever moves).
class Bin:
	const FAR := 0.02   # (how much the far form differs - units: Godot draws it once that's under a pixel, some 10 m off)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var rest := PackedFloat32Array()

	## Shape `src` placed by `xf`; `rest_xf`: from there into the animal's space; its kind, its a (mask) and r
	## (tone) for the whole of it (under 0: its own).
	func add(src: Array, xf: Transform3D, rest_xf := Transform3D.IDENTITY, kind := -1, mask := -1.0, tone := -1.0) -> void:
		if src.size() > 5 and not (src[5] as Array).is_empty():   # (its cages, placed: a meta - no new member on a live class)
			var cg: Array = get_meta("ec_cages", [])
			for e: Array in src[5]:
				cg.append([e[0], xf * (e[1] as Transform3D)])
			set_meta("ec_cages", cg)
		var v0: PackedVector3Array = src[0]
		var n0: PackedVector3Array = src[1]
		var c0: PackedColorArray = src[3]
		var i0: PackedInt32Array = src[4]
		var base := v.size()
		var cnt := v0.size()
		v.resize(base + cnt)
		n.resize(base + cnt)
		c.resize(base + cnt)
		rest.resize((base + cnt) * 3)
		var nb := xf.basis.inverse().transposed()
		var full := rest_xf * xf
		for i in cnt:
			v[base + i] = xf * v0[i]
			n[base + i] = (nb * n0[i]).normalized()
			var col := c0[i]
			if kind >= 0:
				col.g = kind / 16.0
			if mask >= 0.0:
				col.a = mask
			if tone >= 0.0:
				col.r = tone
			c[base + i] = col
			var r := full * v0[i]
			rest[(base + i) * 3] = r.x
			rest[(base + i) * 3 + 1] = r.y
			rest[(base + i) * 3 + 2] = r.z
		uv.append_array(src[2] as PackedVector2Array)
		if src.size() > 6 or has_meta("far"):   # (a piece made finer at its joins: from afar as it was - the same points, fewer triangles)
			var far: PackedInt32Array = get_meta("far", idx.duplicate())
			var fi: PackedInt32Array = src[6] if src.size() > 6 else i0
			var flip := xf.basis.determinant() < 0.0
			for i in range(0, fi.size(), 3):
				far.append_array(PackedInt32Array([base + fi[i], base + fi[i + 2], base + fi[i + 1]] if flip else [base + fi[i], base + fi[i + 1], base + fi[i + 2]]))
			set_meta("far", far)
		var ib := idx.size()
		var ic := i0.size()
		idx.resize(ib + ic)
		if xf.basis.determinant() < 0.0:   # (mirrored: its faces turned back the right way)
			for i in range(0, ic, 3):
				idx[ib + i] = base + i0[i]
				idx[ib + i + 1] = base + i0[i + 2]
				idx[ib + i + 2] = base + i0[i + 1]
		else:
			for i in ic:
				idx[ib + i] = base + i0[i]

	func arrays() -> Array:
		if has_meta("ec_cages"):
			return [v, n, uv, c, idx, get_meta("ec_cages")]
		return [v, n, uv, c, idx]

	func mesh() -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_CUSTOM0] = rest
		var fmt := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if has_meta("face"):   # (the way its skin faces, smoothed over its whole body: SkinBlend.facing)
			arr[Mesh.ARRAY_CUSTOM1] = get_meta("face")
			fmt |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {FAR: get_meta("far")} if has_meta("far") else {}, fmt)
		return am


## (Any thread) The shape of `key`, made once. A key ending "|j": the shape riding a jaw (COLOR b 0 - the shader
## opens it about its hinge: a drakaina's lower jaw, its teeth, its tongue).
static func shape(key: String) -> Array:
	var ck := key + ("|cages" if CEC.EDITED.cages() else "")   # (made with cages or plain: cached apart - a plain one has none)
	_lock.lock()
	var a: Variant = _cache.get(ck)
	_lock.unlock()
	if a != null:
		return a
	var out := _jawed(shape(key.trim_suffix("|j"))) if key.ends_with("|j") else _make(key.split(":"))
	_lock.lock()
	if _cache.size() > CACHE:
		_cache.clear()
	_cache[ck] = out
	_lock.unlock()
	return out


## A copy of shape `src` marked as riding the jaw (its colours' b 0).
static func _jawed(src: Array) -> Array:
	var c: PackedColorArray = (src[3] as PackedColorArray).duplicate()
	for i in c.size():
		c[i].b = 0.0
	return [src[0], src[1], src[2], c, src[4]] + ([src[5]] if src.size() > 5 else [])


static func _f(p: PackedStringArray, i: int, def := 0.0) -> float:
	return float(p[i]) if p.size() > i else def


static func _make(p: PackedStringArray) -> Array:
	var sides := maxi(3, int(_f(p, 1, 8.0)))
	match p[0]:
		"ball":
			var secs: Array = []
			for i in 9:
				secs.append([Vector3(0, -0.5 * cos(PI * i / 8.0), 0), 0.5 * sin(PI * i / 8.0), 0.5 * sin(PI * i / 8.0)])
			return loft(secs, sides, maxi(4, int(round(sides * 8.0 / 14.0))), {"up": Vector3.BACK})
		"limb":
			return loft(_y([[-1.0, 0.0, 0.0], [-0.93, 0.26, 0.26], [-0.75, 0.46, 0.46], [-0.4, 0.5, 0.5], [0.4, 0.5, 0.5], [0.75, 0.46, 0.46], [0.93, 0.26, 0.26], [1.0, 0.0, 0.0]]), sides, 4 + 2 * maxi(1, int(_f(p, 2, 2.0))), {"up": Vector3.BACK})
		"form":   # (a species' own: creature_forms.gd)
			return (load("res://scripts/world/looks/creature_forms.gd") as GDScript).call("shape", p[1], maxi(3, int(_f(p, 2, 12.0))))
		"cone":
			return loft(_y([[-0.5, 0.5, 0.5], [-0.17, 0.335, 0.335], [0.17, 0.165, 0.165], [0.5, 0.0, 0.0]]), sides, 3, {"up": Vector3.BACK})
		"eye":
			return _eye(sides)
		"torso":
			sides = maxi(3, int(_f(p, 2, 14.0)))
			match p[1]:
				"serpent":
					return _serpent(sides, _f(p, 3, 0.35), _f(p, 4, 0.3), _f(p, 5, 3.0), p.size() > 6 and p[6] == "d")
				"grub":
					return _grub(sides)
				"drift":
					return loft(_y([[0.5, 0.0, 0.0], [0.46, 0.2, 0.2], [0.32, 0.4, 0.4], [0.1, 0.5, 0.5], [-0.12, 0.47, 0.47], [-0.2, 0.42, 0.42], [-0.22, 0.24, 0.24], [-0.22, 0.0, 0.0]]), sides, 12, {"up": Vector3.BACK, "ripple": Vector2.ZERO})
			return loft(_z(TORSO.get(p[1], TORSO["hoof"])), sides, 16)
		"skull":
			if p[1] == "dragon":   # (a drakaina's: a long wedge of a head, its snout and cranium one skin - head sizes)
				return loft(_z(DRAGON_HEAD), maxi(3, int(_f(p, 2, 14.0))), 22)
			return loft(_z(SKULL.get(p[1], SKULL["beast"])), maxi(3, int(_f(p, 2, 14.0))), 9)
		"djaw":     # (... its lower jaw, from the hinge to the chin - head sizes)
			return loft(_z(DRAGON_JAW), maxi(3, int(_f(p, 1, 12.0))), 14)
		"muzzle":
			# (its tip: a nose - bare, dark)
			return loft(_z(MUZZLE.get(p[1], MUZZLE["canine"])), maxi(3, int(_f(p, 2, 10.0))), 7, {})
		"neck":
			var segs := int(_f(p, 3, 1.0))
			return loft(_y([[-1.0, 0.8, 0.95, 0.0], [-0.72, 0.84, 1.0, 0.0], [-0.3, 0.68, 0.8, 0.04], [0.2, 0.5, 0.56, 0.03], [0.7, 0.46, 0.5, 0.0], [1.0, 0.42, 0.46, 0.0]]), sides, 4 + 2 * maxi(1, int(_f(p, 2, 2.0))) + (segs * 2 if segs > 1 else 0),
				{"up": Vector3.BACK, "ripple": Vector2(segs, 0.14) if segs > 1 else Vector2.ZERO})
		"ear":
			sides = maxi(3, int(_f(p, 2, 6.0)))
			var prof: Array = [[-0.5, 0.2, 0.18, 0.0], [-0.3, 0.36, 0.14, -0.02], [0.0, 0.5, 0.1, -0.05], [0.3, 0.34, 0.07, -0.1], [0.5, 0.0, 0.0, -0.16]]
			if p[1] == "long":
				prof = [[-0.5, 0.16, 0.16, 0.0], [-0.25, 0.3, 0.12, -0.02], [0.1, 0.46, 0.08, -0.04], [0.35, 0.34, 0.06, -0.02], [0.5, 0.0, 0.0, 0.02]]
			elif p[1] == "round":
				prof = [[-0.5, 0.25, 0.14, 0.0], [-0.2, 0.45, 0.12, -0.03], [0.15, 0.5, 0.1, -0.06], [0.4, 0.36, 0.07, -0.08], [0.5, 0.0, 0.0, -0.09]]
			return loft(_y(prof), sides, 5, {"up": Vector3.BACK, "under": true})
		"blade":
			return loft(_y([[-0.5, 0.12, 0.3, 0.0], [-0.2, 0.42, 0.22, 0.0], [0.15, 0.5, 0.14, 0.0], [0.4, 0.3, 0.06, 0.0], [0.5, 0.0, 0.0, 0.0]]), sides, 4 if sides < 6 else 5, {"up": Vector3.BACK})
		"crest":
			var bin := Bin.new()
			var blade := shape("blade:%d" % sides)
			for i in 6:
				var t := i / 5.0
				var h := 0.55 + 0.45 * sin(PI * (0.15 + 0.7 * t))
				bin.add(blade, Transform3D(Basis.from_euler(Vector3(0, PI * 0.5, 0.45)) * Basis.from_scale(Vector3(0.24, h, 1.0)), Vector3(0, -0.5 + h * 0.45, lerpf(-0.42, 0.4, t))))
			return bin.arrays()
		"tail":
			sides = maxi(3, int(_f(p, 2, 8.0)))
			match p[1]:
				"whip":
					return loft(_y([[-0.5, 0.3, 0.3], [-0.4, 0.42, 0.42], [-0.1, 0.26, 0.26], [0.15, 0.3, 0.3], [0.3, 0.42, 0.42], [0.42, 0.3, 0.3], [0.5, 0.0, 0.0]]), sides, 8, {"up": Vector3.BACK})
				"brush":
					return loft(_y([[-0.5, 0.22, 0.22], [-0.35, 0.4, 0.4], [-0.05, 0.6, 0.6], [0.2, 0.62, 0.62], [0.38, 0.4, 0.4], [0.5, 0.0, 0.0]]), sides, 9, {"up": Vector3.BACK, "rmask": Vector2(0.68, 0.8)})
				"puff":
					return loft(_y([[-0.5, 0.25, 0.25], [-0.3, 0.5, 0.5], [0.0, 0.6, 0.6], [0.3, 0.5, 0.5], [0.5, 0.0, 0.0]]), sides, 6, {"up": Vector3.BACK, "rmask": Vector2(0.2, 0.5)})
				"fan":
					return loft(_y([[-0.5, 0.3, 0.3], [-0.2, 0.6, 0.22], [0.2, 1.0, 0.12], [0.44, 1.25, 0.06], [0.5, 1.15, 0.02]]), sides, 6, {"up": Vector3.BACK, "under": true})
			return loft(_y([[-0.5, 0.3, 0.3], [-0.42, 0.5, 0.5], [-0.1, 0.38, 0.38], [0.25, 0.2, 0.2], [0.5, 0.0, 0.0]]), sides, 7, {"up": Vector3.BACK})
		"wing":
			sides = maxi(3, int(_f(p, 2, 8.0)))
			match p[1]:
				"moth":
					var bin := Bin.new()
					bin.add(loft(_x([[-0.5, -0.1, 0.1, 0.04], [-0.25, -0.16, 0.3, 0.03], [0.1, -0.2, 0.42, 0.02], [0.38, -0.2, 0.3, 0.015], [0.5, -0.16, 0.0, 0.0]]), sides, 7, {"under": true}), Transform3D.IDENTITY)
					bin.add(loft(_x([[-0.5, 0.12, 0.1, 0.03], [-0.3, 0.2, 0.26, 0.025], [-0.05, 0.26, 0.34, 0.02], [0.15, 0.26, 0.24, 0.015], [0.25, 0.24, 0.0, 0.0]]), sides, 6, {"under": true}), Transform3D.IDENTITY)
					return bin.arrays()
				"ray":
					return loft(_x([[-0.5, 0.0, 0.5, 0.16], [-0.25, 0.03, 0.47, 0.1], [0.05, 0.1, 0.36, 0.06], [0.3, 0.2, 0.2, 0.035], [0.45, 0.28, 0.07, 0.02], [0.5, 0.31, 0.0, 0.0]]), sides, 10, {"under": true})
			# (a bird's: its arm - the coverts and secondaries, one skin - and its hand: the primaries, each a feather, fanned)
			var wb := Bin.new()
			wb.add(loft(_x([[-0.5, 0.0, 0.26, 0.09], [-0.3, -0.03, 0.4, 0.07], [0.0, -0.02, 0.46, 0.05], [0.2, 0.03, 0.4, 0.035], [0.3, 0.07, 0.3, 0.025], [0.36, 0.1, 0.0, 0.0]]), sides, 8, {"under": true}), Transform3D.IDENTITY)
			var feather := shape("blade:4")
			for i in 6:
				var a := lerpf(-0.12, 1.05, i / 5.0)
				var ln := 0.36 - 0.035 * i
				var dir := Vector3(cos(a), 0.0, sin(a))
				wb.add(feather, Transform3D(Basis(Vector3(-sin(a), 0.0, cos(a)) * 0.13, dir * ln, Vector3(0, 0.05, 0)), Vector3(0.2, -0.004 * i, -0.2 + 0.085 * i) + dir * ln * 0.5))
			return wb.arrays()
		"shell":
			return loft(_z([[-0.5, -0.2, 0.0, 0.0, 1.0], [-0.46, -0.15, 0.3, 0.2, 0.5], [-0.3, -0.08, 0.44, 0.4, 0.3], [0.0, -0.05, 0.5, 0.5, 0.25], [0.3, -0.08, 0.44, 0.4, 0.3], [0.46, -0.15, 0.3, 0.2, 0.5], [0.5, -0.2, 0.0, 0.0, 1.0]]), sides, 10)
		"cap":
			# (a stalk, the gills under its rim, the dome: r - its underside)
			return loft(_y([[-0.3, 0.12, 0.12], [-0.1, 0.14, 0.14], [-0.05, 0.48, 0.48], [0.0, 0.5, 0.5], [0.2, 0.42, 0.42], [0.4, 0.24, 0.24], [0.5, 0.0, 0.0]]), sides, 12, {"up": Vector3.BACK, "rmask": Vector2(0.4, 0.3)})
		"shroom":
			var bin := Bin.new()
			bin.add(loft(_y([[0.0, 0.11, 0.11], [0.3, 0.08, 0.08], [0.62, 0.09, 0.09]]), sides, 2, {"up": Vector3.BACK}), Transform3D.IDENTITY, Transform3D.IDENTITY, -1, 0.0, 1.0)
			bin.add(loft(_y([[0.5, 0.1, 0.1], [0.53, 0.46, 0.46], [0.62, 0.5, 0.5], [0.82, 0.36, 0.36], [1.0, 0.0, 0.0]]), sides, 4, {"up": Vector3.BACK, "rmask": Vector2(0.3, 0.2)}), Transform3D.IDENTITY, Transform3D.IDENTITY, -1, 1.0)
			return bin.arrays()
		"ribbon":   # (flat, waving from side to side down its length, thinning)
			return loft(_y([[1.0, 0.3, 0.16, 0.0], [0.72, 0.5, 0.1, 0.55], [0.42, 0.44, 0.08, -0.6], [0.1, 0.36, 0.07, 0.6], [-0.22, 0.28, 0.06, -0.55], [-0.55, 0.2, 0.05, 0.45], [-0.82, 0.12, 0.04, -0.3], [-1.0, 0.0, 0.0, 0.1]]), sides, 16, {"up": Vector3.BACK, "rmask": Vector2(0.55, 1.0)})
		"shard":    # (a crystal: a prism from its foot (-0.5) up, a point - few sides, its faces flat in the shader)
			return loft(_y([[-0.5, 0.34, 0.34], [-0.2, 0.5, 0.5], [0.12, 0.44, 0.44], [0.5, 0.0, 0.0]]), sides, 3, {"up": Vector3.BACK})
		"vent":     # (a chimney: broad at its foot, a lip round its mouth - lit, v 1)
			return loft(_y([[-0.5, 0.5, 0.5], [-0.1, 0.36, 0.36], [0.3, 0.27, 0.27], [0.42, 0.3, 0.3], [0.5, 0.3, 0.3], [0.5, 0.2, 0.2], [0.38, 0.14, 0.14]]), sides, 12, {"up": Vector3.BACK})
		"leaf":     # (a leaf lying over a back: pointed at both ends, a little arched)
			return loft(_z([[-0.5, -0.1, 0.0, 0.0, 1.0], [-0.42, -0.04, 0.2, 0.1, 0.4], [-0.2, 0.0, 0.44, 0.2, 0.3], [0.05, 0.0, 0.5, 0.22, 0.3], [0.3, -0.03, 0.36, 0.18, 0.3], [0.44, -0.08, 0.14, 0.1, 0.4], [0.5, -0.12, 0.0, 0.0, 1.0]]), sides, 10)
		"tentacle":
			return loft(_y([[1.0, 0.5, 0.5, 0.0], [0.6, 0.42, 0.42, 0.5], [0.2, 0.34, 0.34, -0.5], [-0.2, 0.26, 0.26, 0.5], [-0.6, 0.18, 0.18, -0.4], [-1.0, 0.0, 0.0, 0.2]]), sides, 10, {"up": Vector3.BACK})
		"horn":
			return _horn(p[1], maxi(3, int(_f(p, 2, 8.0))), _f(p, 3, 0.3), _f(p, 4, 0.03), _f(p, 5, 1.0))
		"antler":
			return _antler(sides, _f(p, 2, 1.0))
		"leg":
			return _leg(p[1], p[2], p[3] == "lo", maxi(3, int(_f(p, 4, 8.0))), _f(p, 5, 0.1), _f(p, 6, 1.0))
	return loft(_y([[-0.5, 0.0, 0.0], [0.0, 0.5, 0.5], [0.5, 0.0, 0.0]]), sides, 4, {"up": Vector3.BACK})


## Sections along z of [z, centre y, half width, half height, x below, squareness] rows.
static func _z(tab: Array) -> Array:
	var out: Array = []
	for r: Array in tab:
		out.append([Vector3(0, r[1], r[0]), r[2], r[3], r[4] if r.size() > 4 else 1.0, r[5] if r.size() > 5 else 0.0])
	return out


## Sections along y of [y, half width (x), half depth (z), z offset] rows.
static func _y(tab: Array) -> Array:
	var out: Array = []
	for r: Array in tab:
		out.append([Vector3(0, r[0], r[3] if r.size() > 3 else 0.0), r[1], r[2]])
	return out


## Sections along x (a wing, root to tip) of [x, z offset, half chord (z), half thickness (y)] rows.
static func _x(tab: Array) -> Array:
	var out: Array = []
	for r: Array in tab:
		out.append([Vector3(r[0], 0, r[1]), r[2], r[3]])
	return out


## A smooth skin through `secs` ([centre, half width, half height, x below := 1, squareness := 0] - a curve through
## them, `rows` rings of `sides`), its ends closed. Round each ring: 0 at its top (`o.up`, carried along the path),
## the half width to its side. o: "ripple" (bulges along it, how deep), "mask" (a rising between these, along it),
## "rmask" (r, likewise), "under" (r: the ring's lower half).
static func loft(secs: Array, sides: int, rows: int, o := {}) -> Array:
	var n := secs.size()
	var up0: Vector3 = o.get("up", Vector3.UP)
	var ripple: Vector2 = o.get("ripple", Vector2.ZERO)
	var amask: Vector2 = o.get("mask", Vector2(2.0, 3.0))
	var rmask: Vector2 = o.get("rmask", Vector2(2.0, 3.0))
	var under_r: bool = o.get("under", false)
	var w := sides + 1
	var cs := PackedVector3Array()
	var rad: Array = []
	for i in rows + 1:
		var t := float(i) / rows
		var f := t * (n - 1)
		var i1 := mini(int(f), n - 2)
		var u := f - i1
		var a: Array = secs[maxi(i1 - 1, 0)]
		var b: Array = secs[i1]
		var c: Array = secs[i1 + 1]
		var d: Array = secs[mini(i1 + 2, n - 1)]
		cs.append((b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], u))
		var rp := 1.0
		if ripple.x > 0.0:
			rp = 1.0 - ripple.y * pow(absf(cos(PI * ripple.x * t)), 6.0)
		rad.append([maxf(cubic_interpolate(float(b[1]), float(c[1]), float(a[1]), float(d[1]), u), 0.0) * rp,
			maxf(cubic_interpolate(float(b[2]), float(c[2]), float(a[2]), float(d[2]), u), 0.0) * rp,
			lerpf(float(b[3]) if b.size() > 3 else 1.0, float(c[3]) if c.size() > 3 else 1.0, u),
			lerpf(float(b[4]) if b.size() > 4 else 0.0, float(c[4]) if c.size() > 4 else 0.0, u)])
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	vs.resize((rows + 1) * w)
	ns.resize((rows + 1) * w)
	uvs.resize((rows + 1) * w)
	cols.resize((rows + 1) * w)
	var tgs := PackedVector3Array()
	var upv := Vector3.UP
	var prev := Vector3.ZERO
	for i in rows + 1:
		var tg := (cs[mini(i + 1, rows)] - cs[maxi(i - 1, 0)]).normalized()
		if tg == Vector3.ZERO:
			tg = prev if prev != Vector3.ZERO else Vector3.BACK
		if i == 0:
			upv = up0 - tg * up0.dot(tg)
			if upv.length() < 0.01:
				upv = tg.cross(Vector3.RIGHT)
			upv = upv.normalized()
		elif prev.dot(tg) < 0.999999:
			upv = Quaternion(prev, tg) * upv
			upv = (upv - tg * upv.dot(tg)).normalized()
		prev = tg
		tgs.append(tg)
		var side := tg.cross(upv)
		var r: Array = rad[i]
		var e := 1.0 - 0.6 * float(r[3])
		var t := float(i) / rows
		var am := smoothstep(amask.x, amask.y, t)
		var rm := smoothstep(rmask.x, rmask.y, t)
		for j in w:
			var ang := TAU * j / sides
			var ca := cos(ang)
			var sa := sin(ang)
			if e < 1.0:
				ca = signf(ca) * pow(absf(ca), e)
				sa = signf(sa) * pow(absf(sa), e)
			vs[i * w + j] = cs[i] + side * (sa * float(r[0])) + upv * (ca * float(r[1]) * (float(r[2]) if ca < 0.0 else 1.0))
			uvs[i * w + j] = Vector2(float(j) / sides, t)
			cols[i * w + j] = Color(maxf(rm, clampf(-ca * 1.6 + 0.2, 0.0, 1.0) if under_r else 0.0), 0.0, 1.0, am)
	for i in rows + 1:
		for j in w:
			var p := vs[i * w + j]
			var du := vs[i * w + (j + 1) % sides] - vs[i * w + (j - 1 + sides) % sides]
			var dv := vs[mini(i + 1, rows) * w + j] - vs[maxi(i - 1, 0) * w + j]
			var nr := du.cross(dv)
			if nr.length_squared() < 1e-14:
				nr = tgs[i] * (-1.0 if i < rows / 2 else 1.0)
			else:
				nr = nr.normalized()
				if nr.dot(p - cs[i]) < 0.0:
					nr = -nr
			ns[i * w + j] = nr
	for i in rows:
		var z0 := float(rad[i][0]) < 1e-5 and float(rad[i][1]) < 1e-5
		var z1 := float(rad[i + 1][0]) < 1e-5 and float(rad[i + 1][1]) < 1e-5
		for j in sides:
			var a := i * w + j
			var b := a + 1
			var c := a + w
			var d := c + 1
			if not z0:
				idx.append_array([a, b, c])
			if not z1:
				idx.append_array([b, d, c])
	# Its open ends closed (a fan round a middle point).
	for end in 2:
		var i := 0 if end == 0 else rows
		if float(rad[i][0]) < 1e-5 and float(rad[i][1]) < 1e-5:
			continue
		var ci := vs.size()
		vs.append(cs[i])
		ns.append(tgs[i] * (-1.0 if end == 0 else 1.0))
		uvs.append(Vector2(0.5, float(end)))
		cols.append(cols[i * w])
		for j in sides:
			if end == 0:
				idx.append_array([ci, i * w + j + 1, i * w + j])
			else:
				idx.append_array([ci, i * w + j, i * w + j + 1])
	# Faces the right way round (their fronts clockwise): turned if the build made them inside out.
	var s := 0.0
	for i in range(0, idx.size(), 3):
		s += (vs[idx[i + 1]] - vs[idx[i]]).cross(vs[idx[i + 2]] - vs[idx[i]]).dot(ns[idx[i]] + ns[idx[i + 1]] + ns[idx[i + 2]])
	if s > 0.0:
		for i in range(0, idx.size(), 3):
			var t := idx[i + 1]
			idx[i + 1] = idx[i + 2]
			idx[i + 2] = t
	# (a quad cage through its rings - the ends' fans and poles grid caps)
	return CEC.shape([vs, ns, uvs, cols, idx], [[0, rows + 1, w]], {"name": "loft"})


## An eye: the front of a ball (its pole +y - a: 1 there, 0.5 at its equator), u round the pole from its top (+z).
static func _eye(sides: int) -> Array:
	var bin := Bin.new()
	var rows := 5
	var w := sides + 1
	for i in rows + 1:
		var th := 1.95 * i / rows
		for j in w:
			var a := TAU * j / sides
			var d := Vector3(sin(a) * sin(th), cos(th), cos(a) * sin(th))
			bin.v.append(d * 0.5)
			bin.n.append(d)
			bin.uv.append(Vector2(float(j) / sides, float(i) / rows))
			bin.c.append(Color(0, 0, 1, cos(th) * 0.5 + 0.5))
	for i in rows:
		for j in sides:
			var a := i * w + j
			if i > 0:
				bin.idx.append_array([a, a + 1, a + w])
			bin.idx.append_array([a + 1, a + w + 1, a + w])
	return CEC.shape(bin.arrays(), [[0, rows + 1, w]], {"name": "eye"})


## A serpent's body (`bx` wide, `by` deep, `bz` long - at its true size: its coils keep their round), lying on the
## ground in its curves, its front raised to the head - or, `straight` (a drakaina's), lying straight: its shader
## winds it (the wave that carries it, its coils at rest - creature.gdshader's `snake`).
static func _serpent(sides: int, bx: float, by: float, bz: float, straight := false) -> Array:
	var secs: Array = []
	for i in 21:
		var t := i / 20.0
		var at := serpent_at(t, bx, by)
		secs.append([Vector3(0.0 if straight else 1.3 * bx * sin(t * PI * 4.0) * pow(sin(PI * t), 0.8), at.y, (t - 0.5) * bz), at.x, at.z, 0.75])
	return loft(secs, sides, 72 if straight else 48)


## A serpent's body `t` of the way from its front (0) to its end (1): (half width, its middle's height over the
## body's pivot, half depth) - `bx` wide, `by` deep. (The drakaina's ridge of spines sits along its top.)
static func serpent_at(t: float, bx: float, by: float) -> Vector3:
	var prof := lerpf(0.6, 1.0, smoothstep(0.0, 0.3, t)) * lerpf(1.0, 0.45, smoothstep(0.55, 1.0, t))
	var ry := 0.42 * prof * by
	var lift := pow(maxf(0.0, 1.0 - t / 0.14), 2.0)
	return Vector3(0.42 * prof * bx, lerpf(-0.8 * by + ry * 0.75, 0.25 * by, lift), ry)


## A grub's: fat rings, lying on the ground.
static func _grub(sides: int) -> Array:
	var secs: Array = []
	for r: Array in [[-0.5, 0.2], [-0.42, 0.4], [-0.2, 0.47], [0.1, 0.48], [0.32, 0.42], [0.45, 0.28], [0.5, 0.08]]:
		secs.append([Vector3(0, -0.8 + float(r[1]) * 0.85, r[0]), r[1], r[1], 0.85])
	return loft(secs, sides, 30, {"ripple": Vector2(9.0, 0.16)})


## A horn from its root (the origin) up (+y), `length` along its curve, `rad` at its root, flattened front to
## back by `flat`: "cone" (a little curve back), "swept" (a long arc back - an ibex's), "spiral" (a ram's, curling
## round beside the head, out to +x), "tusk" (arcing back to +z), "prong" (straight).
static func _horn(kind: String, sides: int, length: float, rad: float, flat: float) -> Array:
	var secs: Array = []
	var steps := 14 if kind == "spiral" else 8
	var p := Vector3.ZERO
	var arc: float = {"cone": 0.45, "swept": 1.75, "tusk": 1.5, "prong": 0.08, "nose": 0.5}.get(kind, 0.4)
	for i in steps + 1:
		var t := float(i) / steps
		var r := rad * pow(1.0 - t, 0.75 if kind != "nose" else 0.9)
		if kind == "spiral":
			var r0 := length / 6.6
			var ph := -0.5 + t * 7.0
			var rr := r0 * (1.0 - 0.3 * t)
			p = Vector3(t * r0 * 1.5, rr * cos(ph) - r0 * cos(-0.5), rr * sin(ph) - r0 * sin(-0.5))
			secs.append([p, r, r * flat])
		else:
			secs.append([p, r, r * flat])
			var a := arc * (t + 0.5 / steps)
			p += Vector3(0, cos(a), sin(a)) * (length / steps)
	return loft(secs, sides, steps + 2, {"up": Vector3.BACK})


## An antler (the right one: out to +x), `a` tall: its beam and four tines.
static func _antler(sides: int, a: float) -> Array:
	var bin := Bin.new()
	var beam: Array = [Vector3(0, 0, 0), Vector3(0.12, 0.3, 0.1), Vector3(0.3, 0.6, 0.15), Vector3(0.48, 0.85, 0.06), Vector3(0.58, 1.1, -0.1)]
	var secs: Array = []
	for i in beam.size():
		var r := lerpf(0.05, 0.016, i / 4.0) * a
		secs.append([(beam[i] as Vector3) * a, r, r])
	bin.add(loft(secs, sides, 8, {"up": Vector3.BACK}), Transform3D.IDENTITY)
	for tn: Array in [[0.6, Vector3(0.02, 0.16, -0.32)], [1.6, Vector3(0.08, 0.3, -0.2)], [2.5, Vector3(0.0, 0.34, -0.1)], [3.3, Vector3(-0.12, 0.3, 0.02)]]:
		var f: float = tn[0]
		var i0 := int(f)
		var at: Vector3 = (beam[i0] as Vector3).lerp(beam[mini(i0 + 1, 4)], f - i0) * a
		var r := lerpf(0.04, 0.02, f / 4.0) * a
		var d: Vector3 = (tn[1] as Vector3) * a
		bin.add(loft([[at, r, r], [at + d * 0.5 + Vector3(0, 0.02 * a, 0), r * 0.7, r * 0.7], [at + d, 0.0, 0.0]], sides, 3, {"up": Vector3.BACK}), Transform3D.IDENTITY)
	return bin.arrays()


## A leg's upper part (from its hip, the origin, down to its knee) or its lower (from its knee, the origin, to the
## ground): `kind` "hoof" / "paw" / "pillar" / "bird", "fore" or "hind"; `w` thick, dropping `d` in all. An
## insect's ("insect": a thigh or a pointed shin, `d` long).
static func _leg(kind: String, which: String, lower: bool, sides: int, w: float, d: float) -> Array:
	if kind == "insect":
		var tab: Array = [[0.0, 0.7], [0.1, 0.6], [0.7, 0.42], [0.9, 0.3], [1.0, 0.0]] if lower else [[-0.04, 0.0], [0.0, 0.7], [0.14, 0.95], [0.6, 0.78], [0.92, 0.62], [1.0, 0.72], [1.05, 0.0]]
		var secs: Array = []
		for r: Array in tab:
			secs.append([Vector3(0, -float(r[0]) * d, 0), float(r[1]) * w * 0.7, float(r[1]) * w * 0.7])
		return loft(secs, sides, 6, {"up": Vector3.FORWARD})
	var id := kind + ":" + which
	if not LEG.has(id):
		id = kind + ":hind" if LEG.has(kind + ":hind") else "paw:" + which
	var prof: Array = LEG[id]
	var ki: int = KNEE[id]
	var org := knee(kind, which) * d if lower else Vector2.ZERO
	var secs: Array = []
	for i in range(ki if lower else 0, prof.size() if lower else ki + 1):
		var r: Array = prof[i]
		secs.append([Vector3(0, -float(r[0]) * d + org.x, float(r[1]) * d - org.y), float(r[2]) * w, float(r[3]) * w])
	# (the joint rounded where the two parts meet)
	var cut: Array = secs[0] if lower else secs[secs.size() - 1]
	var cap: Array = [(cut[0] as Vector3) + Vector3(0, w * 0.45 * (1.0 if lower else -1.0), 0), float(cut[1]) * 0.6, float(cut[2]) * 0.6]
	if lower:
		secs.push_front(cap)
	else:
		secs.append(cap)
	var o := {"up": Vector3.FORWARD}
	if lower and kind == "hoof":
		o["mask"] = Vector2(0.84, 0.89)     # (the hoof: hard, dark)
	elif lower and kind == "pillar":
		o["mask"] = Vector2(0.88, 0.93)
	elif lower and kind == "bird":
		o["mask"] = Vector2(-1.0, -0.5)     # (a bare shank - over 0.5 everywhere... its toes' claws 1)
	var leg := loft(secs, sides, 7 if lower else 6, o)
	if not lower or kind in ["hoof", "pillar"]:
		return leg
	var bin := Bin.new()
	var last: Array = prof[prof.size() - 1]
	var foot := Vector3(0, -d + org.x, float(last[1]) * d - org.y)
	if kind == "bird":
		bin.add(leg, Transform3D.IDENTITY, Transform3D.IDENTITY, -1, 0.5)
		for tn: Array in [[-0.5, 3.4], [0.0, 3.8], [0.5, 3.4], [PI, 2.2]]:   # (three toes forward, one back - their claws)
			var dir := Vector3(sin(float(tn[0])), 0.0, -cos(float(tn[0])))
			var toe := loft([[foot + Vector3(0, w * 0.45, 0), w * 0.4, w * 0.4], [foot + dir * w * float(tn[1]) * 0.6 + Vector3(0, w * 0.4, 0), w * 0.34, w * 0.3], [foot + dir * w * float(tn[1]) + Vector3(0, w * 0.05, 0), 0.0, 0.0]], 5, 4, {"up": Vector3.UP, "mask": Vector2(0.6, 0.75)})
			var tc: PackedColorArray = toe[3]
			for i in tc.size():
				tc[i].a = maxf(tc[i].a, 0.5)
			toe[3] = tc
			bin.add(toe, Transform3D.IDENTITY)
		return bin.arrays()
	# A paw: the foot reaching forward under the leg.
	bin.add(leg, Transform3D.IDENTITY)
	bin.add(shape("ball:8"), Transform3D(Basis.from_scale(Vector3(w * 1.2, w * 0.62, w * 1.9)), foot + Vector3(0, w * 0.3, -w * 0.42)))
	return bin.arrays()


## Where a leg's knee is: how far down, how far back (x its drop).
static func knee(kind: String, which: String) -> Vector2:
	var id := kind + ":" + which
	if not LEG.has(id):
		id = kind + ":hind" if LEG.has(kind + ":hind") else "paw:" + which
	var r: Array = LEG[id][KNEE[id]]
	return Vector2(float(r[0]), float(r[1]))
