extends RefCounted
## The giant squid's look (sea_kraken.gd raises it under the sea worlds' ships; Morpheas: Fauna > Giant squid): an
## Architeuthis grown to the sailors' tales - a mantle of MANTLE m with its two fins at its tip, the head with its eyes
## the size of plates, its siphon under it, the beak in the ring of its arms; eight arms of ARM m and two tentacles of
## TENT m ending in their clubs - about 13 m to the arms' tips, 18 m with the tentacles. Dark red over a paler
## underside, its suckers pale rings along the arms' inner faces; kraken.gdshader flickers its chromatophores and bends
## the arms (each arm one mesh straight up its +y, its suckers to its +z - the shader curls it towards them: round a
## hull, writhing in the water).
## Head at the origin facing -z, the mantle trailing to +z, its back up (+y). build(seed, params) - plain data (any
## thread): {body, arm, tentacle (arrays), roots [[at, dir, inward, tentacle?]...] (where each limb leaves the head,
## which way it reaches, its suckers' side), made}. material(part) the three materials (one shader - CosmosWarm draws
## it at the title). No class_name (loaded by path - live code).

const FL := preload("res://scripts/world/looks/fish_look.gd")
const SHADER := "res://shaders/world/kraken.gdshader"
const MANTLE := 4.0            # m: the mantle's length
const MANTLE_R := 0.62         # m: its widest
const HEAD := 1.1              # m
const HEAD_R := 0.5
const EYE := 0.2               # m: an eye's radius
const ARM := 8.0               # m: an arm
const ARM_R := Vector2(0.34, 0.05)
const TENT := 13.0             # m: a tentacle
const TENT_R := Vector2(0.13, 0.07)
const CLUB := 1.4              # m: its club
const BACK := Color(0.47, 0.08, 0.06)
const BELLY := Color(0.8, 0.5, 0.44)
const SUCKER := Color(0.93, 0.82, 0.74)
const RINGS := 44
const SIDES := 18

static var _mats := {}


static func build(seed: int, _params := {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var body := _m(rng)
	_body(body)
	var arm := _m(rng)
	_limb(arm, ARM, ARM_R, 0.0)
	var tent := _m(rng)
	_limb(tent, TENT, TENT_R, CLUB)
	var roots: Array = []
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var r := Vector3(cos(a), sin(a), 0.0)
		roots.append([r * 0.3 + Vector3(0, 0, -HEAD - 0.02), (r * 0.42 + Vector3(0, 0, -1)).normalized(), -r, false])
	for sd: float in [-1.0, 1.0]:
		var r := Vector3(sd * 0.22, -0.97, 0.0).normalized()
		roots.append([r * 0.18 + Vector3(0, 0, -HEAD - 0.02), (r * 0.25 + Vector3(0, 0, -1)).normalized(), -r, true])
	var tris := 0
	for m: Dictionary in [body, arm, tent]:
		tris += (m["i"] as PackedInt32Array).size() / 3
	var out := {"body": _arrays(body), "arm": _arrays(arm), "tentacle": _arrays(tent), "roots": roots,
		"made": {"tris": tris, "build_ms": (Time.get_ticks_usec() - t0) / 1000.0}, "ecm": {}}
	if body.has("ec"):   # (its ECurve cages: the body's layer, the arm's and the tentacle's - one each, as the limbs share a mesh)
		var objs: Array = []
		for e: Array in [[body, ""], [arm, "arm"], [tent, "tentacle"]]:
			for o: Dictionary in (e[0] as Dictionary)["ec"]["objects"]:
				var c := o.duplicate()
				c["part"] = e[1]
				objs.append(c)
		out["ecm"] = FL.CEC.model("kraken", objs)
	return out


## A limb's frame at its root: +y along `dir`, +z (its suckers, the way it curls) towards `inward`.
static func limb_basis(dir: Vector3, inward: Vector3) -> Basis:
	var y := dir.normalized()
	var x := y.cross(inward).normalized()
	if x.length_squared() < 0.5:
		x = y.cross(Vector3.UP).normalized()
	return Basis(x, y, x.cross(y).normalized())


## Its materials (one shader): "body" (rigid), "arm", "tentacle" (bent along their lengths).
static func material(part := "body") -> ShaderMaterial:
	if not _mats.has(part):
		var m := ShaderMaterial.new()
		m.shader = load(SHADER)
		m.set_shader_parameter("rigid", part == "body")
		m.set_shader_parameter("arm_len", TENT if part == "tentacle" else ARM)
		_mats[part] = m
	return _mats[part]


## The whole animal as nodes (Morpheas, the game's rise): its body and ten limbs, each a MeshInstance3D named
## "Arm<i>" with its root's frame - their instance uniforms (curl, writhe, phase, reach) the caller's to move.
static func node_of(d: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "GiantSquid"
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = _mesh(d["body"], material("body"))
	n.add_child(body)
	var arm := _mesh(d["arm"], material("arm"))
	var tent := _mesh(d["tentacle"], material("tentacle"))
	var roots: Array = d["roots"]
	for i in roots.size():
		var r: Array = roots[i]
		var mi := MeshInstance3D.new()
		mi.name = "Arm%d" % i
		mi.mesh = tent if r[3] else arm
		mi.transform = Transform3D(limb_basis(r[1], r[2]), r[0])
		mi.set_instance_shader_parameter("phase", i * 1.37)
		mi.set_instance_shader_parameter("curl", 0.5)
		mi.extra_cull_margin = TENT if r[3] else ARM   # (bent in the shader: past its straight box)
		n.add_child(mi)
	return n


static func _mesh(arrays: Array, mat: Material) -> ArrayMesh:
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(0, mat)
	return am


# --- the makers -------------------------------------------------------------------------------------------------

static func _m(rng: RandomNumberGenerator) -> Dictionary:
	return {"v": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "L": {}, "rng": rng}


## The mesh's arrays: smooth normals, the winding turned round for Godot's clockwise fronts (FishLook's helpers).
static func _arrays(m: Dictionary) -> Array:
	var vs: PackedVector3Array = m["v"]
	var ix: PackedInt32Array = m["i"]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = FL._normals(vs, ix)
	for t in range(0, ix.size(), 3):
		var k := ix[t + 1]
		ix[t + 1] = ix[t + 2]
		ix[t + 2] = k
	arrays[Mesh.ARRAY_COLOR] = m["c"]
	arrays[Mesh.ARRAY_INDEX] = ix
	if FL.CEC.on():   # (as ECurve cages: a smooth object a tube or a ball, the fins flat - its meta-free record in m)
		var r := FL.CEC.to_cages(arrays, {"grids": m.get("ec_grids", []), "mat": "creature.kraken", "name": "kraken"})
		m["ec"] = r
		return r["arrays"]
	return arrays


## Back to belly by which way a point faces (up dark, down pale), mottled.
static func _skin(p: Vector3, nrm: Vector3) -> Color:
	var k := smoothstep(-0.6, 0.5, nrm.y)
	var mott := 0.5 + 0.5 * sin(p.x * 7.1 + p.z * 3.3) * sin(p.z * 5.7 - p.y * 4.1)
	return BELLY.lerp(BACK, k).darkened(mott * 0.18)


## The mantle (its fins at its tip), the head, its eyes, the siphon, the beak.
static func _body(m: Dictionary) -> void:
	var spine: Array = []
	var rad: Array = []
	for r in RINGS:
		var t := float(r) / (RINGS - 1)
		var rr := MANTLE_R * (1.0 - pow(t, 2.4) * 0.94) * (0.86 + 0.14 * smoothstep(0.0, 0.18, t))
		spine.append(Vector3(0, 0.04 * sin(PI * t), t * MANTLE))
		rad.append(Vector2(rr, rr * 0.94))
	FL._tube(m, spine, rad, SIDES + 6, func(p, _t, _a, n): return _skin(p, n), Vector3.UP, true)
	# (the fins: two broad lobes round the tip)
	for sd: float in [1.0, -1.0]:
		var z0 := MANTLE * 0.7
		FL._fin(m, [Vector3(sd * 0.1, 0, z0), Vector3(sd * 0.85, 0, MANTLE * 0.86), Vector3(sd * 0.55, 0, MANTLE * 0.98), Vector3(sd * 0.05, 0, MANTLE + 0.05)],
			Vector3(0, 0.025, 0), BACK.lightened(0.05), BACK.darkened(0.25))
	# The head: a short barrel, narrower at its neck.
	spine.clear()
	rad.clear()
	for r in 14:
		var t := float(r) / 13.0
		var rr := HEAD_R * (0.82 + 0.18 * sin(PI * t)) * (1.0 - 0.25 * t)
		spine.append(Vector3(0, 0, 0.1 - t * HEAD))
		rad.append(Vector2(rr * 1.05, rr))
	FL._tube(m, spine, rad, SIDES + 6, func(p, _t, _a, n): return _skin(p, n), Vector3.UP, true)
	for sd: float in [1.0, -1.0]:
		FL._ball(m, Vector3(sd * HEAD_R * 0.86, 0.06, -HEAD * 0.45), Vector3(EYE * 0.55, EYE, EYE), Color(0.62, 0.64, 0.66), 8, 14, Vector3(sd, 0, 0), Color(0.03, 0.03, 0.04))
		FL._ball(m, Vector3(sd * HEAD_R * 0.8, 0.06, -HEAD * 0.45), Vector3(EYE * 0.45, EYE * 1.12, EYE * 1.12), BACK.darkened(0.3), 6, 12)
	FL._limb(m, [Vector3(0, -HEAD_R * 0.7, -0.1), Vector3(0, -HEAD_R * 0.86, -HEAD * 0.5)], 0.16, 0.1, BELLY.darkened(0.2), null, 10)
	FL._ball(m, Vector3(0, 0, -HEAD - 0.08), Vector3(0.16, 0.16, 0.14), Color(0.08, 0.05, 0.04), 6, 10)


## An arm (or a tentacle, its club the last `club` m) straight up +y from 0 to `L`, its suckers along its +z face.
static func _limb(m: Dictionary, L: float, r: Vector2, club: float) -> void:
	var spine: Array = []
	var rad: Array = []
	var n := RINGS + (20 if club > 0.0 else 0)
	for i in n:
		var t := float(i) / (n - 1)
		var y := t * L
		var rr := lerpf(r.x, r.y, pow(t, 0.8))
		if club > 0.0 and y > L - club:   # (the club: wider, flattened, round at its end)
			var c := (y - (L - club)) / club
			rr = r.y * (1.0 + 1.3 * sin(PI * minf(c * 1.1, 1.0)))
		rr *= 1.0 if i < n - 1 else 0.3
		spine.append(Vector3(0, y, 0))
		rad.append(Vector2(rr, rr * (0.8 if club > 0.0 and y > L - club else 1.0)))
	var gap := 0.11 if club <= 0.0 else 0.09
	FL._tube(m, spine, rad, SIDES, func(p: Vector3, _t, _a, nrm: Vector3):
		if nrm.z > 0.42 and (club <= 0.0 or p.y > L - club):
			var f := fposmod(p.y, gap) / gap
			var row := absf(nrm.x) < 0.35
			if (f < 0.55 and row) or (f > 0.5 and not row):
				return SUCKER
			return BELLY.lerp(SUCKER, 0.3)
		return _skin(Vector3(p.x, p.y * 0.4, p.z), Vector3(0, -nrm.z, nrm.y)), Vector3(0, 0, 1), true)
