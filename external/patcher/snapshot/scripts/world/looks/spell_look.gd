extends RefCounted
## The spells' looks (spell_caster.gd casts them): a lightning arc - a jagged ribbon of light turned to the eye,
## a branch or two off it, remade every few hundredths of a second so it crawls; a beam (the same ribbon, straight
## and wide); a fireball's glow (glow.gdshader); the Aegis Dome (a hemisphere, spell_dome.gdshader). Light, not
## paint: every one drawn added over the scene (spell_arc.gdshader / spell_dome.gdshader), the spell's real light
## an OmniLight3D the caster keeps. The materials are drawn once at the title (CosmosWarm._spells).
## No class_name (loaded by path: hot-reloaded in the running game).

const ARC_SHADER := preload("res://shaders/world/spell_arc.gdshader")
const DOME_SHADER := preload("res://shaders/world/spell_dome.gdshader")
const GLOW_SHADER := preload("res://shaders/world/glow.gdshader")
const FX := preload("res://scripts/world/fx/fx_ec.gd")   # (ECurve cages - switched off: fx_ec.on())

const ARC_TINT := Color(0.55, 0.72, 1.0)       # chain lightning, keraunos
const BEAM_TINT := Color(1.0, 0.82, 0.45)      # the Helios Lance
const FIRE_TINT := Color(1.0, 0.45, 0.12)      # phlox
const DOME_TINT := Color(0.5, 0.78, 1.0)       # the Aegis Dome
const ARC_STEP := 0.7          # m between an arc's kinks
const ARC_JAG := 0.28          # how far a kink strays, of its step
const BRANCHES := Vector2i(1, 2)

static var _mats := {}


## The look in Morpheas: an arc between two points, a beam beside it, a fireball and the dome.
static func build(seed_n: int, _params := {}) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var arc := MeshInstance3D.new()
	arc.mesh = arc_mesh(Vector3(-3, 1.2, 0), Vector3(3, 1.0, 0), Vector3(0, 1.5, 8), rng, 0.09)
	arc.material_override = arc_mat(ARC_TINT)
	root.add_child(arc)
	var beam := MeshInstance3D.new()
	beam.mesh = beam_mesh(Vector3(-3, 2.2, 0), Vector3(3, 2.2, 0), Vector3(0, 1.5, 8), 0.22)
	beam.material_override = arc_mat(BEAM_TINT)
	root.add_child(beam)
	root.add_child(orb(FIRE_TINT, 0.9))
	var dome := MeshInstance3D.new()
	dome.mesh = dome_mesh()
	dome.material_override = dome_mat()
	dome.scale = Vector3.ONE * 2.4
	root.add_child(dome)
	if FX.on():
		root.set_meta("ec_model", FX.model_of(root, "Spells"))
	return root


## A lightning arc from `a` to `b` (the world's coordinates; the eye at `eye`): kinks every ARC_STEP m, strayed
## ARC_JAG of a step at random, a branch or two off it; `width` m at its start, narrowing. UV.x along, UV.y across.
static func arc_mesh(a: Vector3, b: Vector3, eye: Vector3, rng: RandomNumberGenerator, width := 0.08, jag := ARC_JAG, branches := true) -> ArrayMesh:
	if FX.on():
		return _arc_ec(a, b, eye, rng, width, jag, branches)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := clampi(ceili(a.distance_to(b) / ARC_STEP), 3, 48)
	var pts := _kinks(a, b, n, jag, rng)
	_ribbon(st, pts, eye, width, 0.45)
	if branches:
		for i in rng.randi_range(BRANCHES.x, BRANCHES.y):
			var k := rng.randi_range(1, maxi(1, pts.size() - 3))
			var from: Vector3 = pts[k]
			var along := (b - a).normalized()
			var off := a.distance_to(b) * rng.randf_range(0.12, 0.28)
			var to := from + (along + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.7).normalized() * off
			_ribbon(st, _kinks(from, to, clampi(ceili(off / ARC_STEP), 2, 10), jag * 1.3, rng), eye, width * 0.55, 0.2)
	return st.commit()


## A straight beam from `a` to `b`, `width` m wide, turned to the eye.
static func beam_mesh(a: Vector3, b: Vector3, eye: Vector3, width: float) -> ArrayMesh:
	if FX.on():
		var r := FX.Rec.new("beam", "fx.glow", 0)
		var bp: Array = []
		for i in 9:
			bp.append(a.lerp(b, i / 8.0))
		FX.eye_ribbon(r, bp, eye, func(_i: int) -> float: return width)
		return r.mesh(["uv"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for i in 9:
		pts.append(a.lerp(b, i / 8.0))
	_ribbon(st, pts, eye, width, 1.0)
	return st.commit()


## arc_mesh as an ECurve cage (fx_ec): the same kinks and branches (the same draws of `rng`), each line one ribbon of
## quads - its pieces sharing their points (the old: a loose quad a piece).
static func _arc_ec(a: Vector3, b: Vector3, eye: Vector3, rng: RandomNumberGenerator, width: float, jag: float, branches: bool) -> ArrayMesh:
	var r := FX.Rec.new("arc", "fx.glow", 0)
	var n := clampi(ceili(a.distance_to(b) / ARC_STEP), 3, 48)
	var pts := _kinks(a, b, n, jag, rng)
	_ribbon_ec(r, pts, eye, width, 0.45)
	if branches:
		for i in rng.randi_range(BRANCHES.x, BRANCHES.y):
			var k := rng.randi_range(1, maxi(1, pts.size() - 3))
			var from: Vector3 = pts[k]
			var along := (b - a).normalized()
			var off := a.distance_to(b) * rng.randf_range(0.12, 0.28)
			var to := from + (along + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.7).normalized() * off
			_ribbon_ec(r, _kinks(from, to, clampi(ceili(off / ARC_STEP), 2, 10), jag * 1.3, rng), eye, width * 0.55, 0.2)
	return r.mesh(["uv"])


static func _ribbon_ec(r: RefCounted, pts: Array, eye: Vector3, width: float, end_k: float) -> void:
	var n := pts.size() - 1
	FX.eye_ribbon(r, pts, eye, func(i: int) -> float: return width * lerpf(1.0, end_k, float(i) / n))


static func _kinks(a: Vector3, b: Vector3, n: int, jag: float, rng: RandomNumberGenerator) -> Array:
	var pts: Array = [a]
	var seg := (b - a) / n
	var L := seg.length()
	for i in range(1, n):
		var mid := 1.0 - absf(2.0 * i / n - 1.0)   # (strays most in the middle: the ends stay on their marks)
		pts.append(a + seg * i + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * L * jag * (0.4 + mid))
	pts.append(b)
	return pts


## A ribbon through `pts`, each piece turned to the eye; `end_k` - its width at the end, of the start's.
static func _ribbon(st: SurfaceTool, pts: Array, eye: Vector3, width: float, end_k: float) -> void:
	var n := pts.size() - 1
	for i in n:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var w0 := width * lerpf(1.0, end_k, float(i) / n)
		var w1 := width * lerpf(1.0, end_k, float(i + 1) / n)
		var side := (p1 - p0).cross(eye - p0).normalized()
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		for v in [[p0 - side * w0, Vector2(u0, 0)], [p0 + side * w0, Vector2(u0, 1)], [p1 + side * w1, Vector2(u1, 1)],
				[p0 - side * w0, Vector2(u0, 0)], [p1 + side * w1, Vector2(u1, 1)], [p1 - side * w1, Vector2(u1, 0)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])


## The arc's / the beam's material in `tint` (shared: one a colour).
static func arc_mat(tint: Color) -> ShaderMaterial:
	var key := "arc" + tint.to_html()
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = ARC_SHADER
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("intensity", 3.0)
		m.render_priority = 4
		_mats[key] = m
	return _mats[key]


## A glow (a fireball's core and halo) in `tint`.
static func glow_mat(tint: Color, intensity := 3.0) -> ShaderMaterial:
	var key := "glow%s%.1f" % [tint.to_html(), intensity]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = GLOW_SHADER
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("intensity", intensity)
		m.set_shader_parameter("core", 0.3)
		m.render_priority = 4
		_mats[key] = m
	return _mats[key]


## A ball of fire: a wide halo and a white-hot core (two camera-facing glows), `size` m across.
static func orb(tint: Color, size: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Orb"
	var q: Mesh = FX.card(Vector2.ONE, "fx.glow") if FX.on() else QuadMesh.new()
	for k in [[tint, 2.6, 2.2], [tint.lerp(Color(1.0, 0.95, 0.75), 0.7), 4.0, 0.9]]:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = glow_mat(k[0], k[1])
		mi.scale = Vector3.ONE * size * float(k[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


static func dome_mat() -> ShaderMaterial:
	if not _mats.has("dome"):
		var m := ShaderMaterial.new()
		m.shader = DOME_SHADER
		m.set_shader_parameter("tint", DOME_TINT)
		m.render_priority = 4
		_mats["dome"] = m
	return _mats["dome"]


## A unit hemisphere (shared; ECurve: a cube-sphere's upper half, 64 round).
static func dome_mesh() -> Mesh:
	if FX.on():
		return FX.cached_mesh("spell_dome", func() -> ArrayMesh: return FX.sphere_rec(2, 3, "fx.glow", true).mesh(["normal", "face_uv2"]))
	if not _mats.has("dome_mesh"):
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 1.0
		s.is_hemisphere = true
		s.radial_segments = 40
		s.rings = 14
		_mats["dome_mesh"] = s
	return _mats["dome_mesh"]
