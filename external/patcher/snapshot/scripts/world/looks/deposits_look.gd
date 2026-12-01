class_name DepositsLook
extends RefCounted
## The mineral deposits' look (CosmosDeposits stands them on the ground): two
## shared meshes, unit sized - a crystal cluster (ice, salt, sulphur, obsidian,
## orichalcum) and an ore boulder (the metals) - in one material, deposit.gdshader,
## each deposit its mineral's tint, metal and glow (instance uniforms - CosmosDeposits.LOOK).
## Edited live in Morpheas (Talos): this file is the "Mineral deposits" entry's source.

const SHADER := preload("res://shaders/world/deposit.gdshader")
const SEED := 4242              # the cluster's crystals
const CRYSTALS := 9


## {crystal, ore} (SurfaceTools, any thread): a crystal cluster (hexagonal prisms with pointed tips,
## leaning out of a stub of rock) and an ore boulder (a lumpy sphere), unit
## sized, the crystal parts marked in the vertex colour (red = 1).
static func build(_seed := 0, _params := {}) -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	_lump(st, Vector3(0, 0.1, 0), Vector3(0.75, 0.35, 0.7), 11, 0.0)
	for k in CRYSTALS:
		var lean := Vector3(rng.randf_range(-0.55, 0.55), 1.0, rng.randf_range(-0.55, 0.55)).normalized()
		if k == 0:
			lean = Vector3(0.05, 1, 0.08).normalized()
		var base := Vector3(rng.randf_range(-0.4, 0.4), 0.15, rng.randf_range(-0.4, 0.4)) * (0.3 if k == 0 else 1.0)
		var len := rng.randf_range(0.5, 0.95) * (1.6 if k == 0 else 1.0)
		_prism(st, base, lean, len, rng.randf_range(0.09, 0.16) * (1.5 if k == 0 else 1.0), rng.randf() * TAU)
	st.generate_normals()
	var crystal := st
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lump(st, Vector3(0, 0.38, 0), Vector3(0.75, 0.5, 0.65), 77, 0.0)
	_lump(st, Vector3(0.45, 0.2, 0.25), Vector3(0.35, 0.28, 0.32), 78, 0.0)
	st.generate_normals()
	return {"crystal": crystal, "ore": st}


## A hexagonal crystal: six sides from `base` along `dir`, `len` long, a point on top.
static func _prism(st: SurfaceTool, base: Vector3, dir: Vector3, len: float, r: float, turn: float) -> void:
	var x := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized().rotated(dir, turn)
	var z := dir.cross(x)
	var top := base + dir * len
	var tip := top + dir * r * 2.2
	st.set_color(Color(1, 0, 0))
	for k in 6:
		var a0 := TAU * k / 6.0
		var a1 := TAU * (k + 1) / 6.0
		var o0 := (x * cos(a0) + z * sin(a0)) * r
		var o1 := (x * cos(a1) + z * sin(a1)) * r
		for v in [base + o0, top + o0, top + o1, base + o0, top + o1, base + o1, top + o0, tip, top + o1]:
			st.add_vertex(v)


## A lump of rock: a sphere pushed about by noise, at `c` with radii `s`.
static func _lump(st: SurfaceTool, c: Vector3, s: Vector3, seed: int, crystal: float) -> void:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 1.1
	var segs := 14
	var rings := 8
	st.set_color(Color(crystal, 0, 0))
	var pt := func(r: int, g: int) -> Vector3:
		var th := PI * r / rings
		var ph := TAU * g / segs
		var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
		return c + d * (1.0 + n.get_noise_3dv(d * 1.4) * 0.35) * s
	for r in rings:
		for g in segs:
			var a: Vector3 = pt.call(r, g)
			var b: Vector3 = pt.call(r, g + 1)
			var cc: Vector3 = pt.call(r + 1, g)
			var d: Vector3 = pt.call(r + 1, g + 1)
			for v in [a, cc, b, b, cc, d]:   # (clockwise seen from outside: Godot's front faces - not the lump's insides)
				st.add_vertex(v)
