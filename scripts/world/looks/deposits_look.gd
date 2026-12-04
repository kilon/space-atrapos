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

## The whole deposit's properties (each part's own: PARTS) - at their defaults the deposit as the game makes it
## (the game passes none). Only the ore boulder (the metals' deposits) has the parts below in full: a crystal
## cluster's stub is its base, its crystals its growth.
const PROPS := [
	["Deposit", [
		["sink", 0.0, -0.3, 0.5, "The whole deposit sunk into the ground (over 0) or raised out of it, as much of its size."],
		["lean", 0.0, -40.0, 40.0, "The whole deposit leaning over (degrees)."],
		["spin", 0.0, -180.0, 180.0, "The whole deposit turned about its upright (degrees)."],
		["squash", 1.0, 0.4, 2.0, "The whole deposit squatter (under 1) or taller (over 1)."],
		["stretch", 1.0, 0.5, 2.0, "The whole deposit drawn out sideways (x its own)."],
		["weathering", 0.0, 0.0, 0.3, "The whole deposit worn smoother and rounder by the weather (the rock pulled towards a ball)."],
	]],
]

## Its parts (AssetParts): the base rock (the ore boulder; a crystal cluster's stub) and what grows off it (the
## ore's side lump; the cluster's crystals).
const PARTS := [
	["base", "Base rock", "Deposit rocks", [
		["Shape", [
			["base_width", 1.0, 0.3, 2.5, "The base rock's width (x its own)."],
			["base_height", 1.0, 0.3, 2.5, "The base rock's height (x its own)."],
			["base_depth", 1.0, 0.3, 2.5, "The base rock's depth, front to back (x its own)."],
			["base_lift", 0.0, -0.4, 0.4, "The base rock raised out of the ground (over 0) or sunk into it (under 0), as much of the deposit."],
			["base_shift", 0.0, -0.5, 0.5, "The base rock moved sideways, as much of the deposit."],
			["base_shift_back", 0.0, -0.5, 0.5, "The base rock moved back (over 0) or forward (under 0), as much of the deposit."],
			["base_tilt", 0.0, -60.0, 60.0, "The base rock tipped over to one side (degrees)."],
			["base_turn", 0.0, -180.0, 180.0, "The base rock turned about its upright (degrees)."],
		]],
		["Surface", [
			["base_rough", 1.0, 0.0, 2.5, "How rough and lumpy the base rock is (x its own)."],
			["base_grain", 1.0, 0.3, 3.0, "How fine its lumps are: many small ones (over 1) or a few broad ones (x their own)."],
			["base_frequency", 1.0, 0.3, 3.0, "How fast its rock's noise changes over it (x its own)."],
			["base_octaves", 5, 1, 8, "How many layers of ever finer bumps its noise has."],
			["base_variant", 0, 0, 40, "Another stone of the same kind (its noise's seed moved on this many)."],
		]],
		["Detail", [
			["base_segments", 14, 5, 32, "The sides round it: smooth, or a few broad faces."],
			["base_rings", 8, 3, 20, "The rings from its top to its bottom."],
			["base_flat", 0.0, 0.0, 0.8, "How much of its underside is cut flat, as if split off the bedrock."],
			["base_glints", 0.0, 0.0, 1.0, "The share of its faces glinting with crystal."],
		]],
	]],
	["growth", "Side lump", "Deposit growths", [
		["Shape", [
			["side_width", 1.0, 0.3, 2.5, "The side lump's width (x its own)."],
			["side_height", 1.0, 0.3, 2.5, "The side lump's height (x its own)."],
			["side_depth", 1.0, 0.3, 2.5, "The side lump's depth, front to back (x its own)."],
			["side_lift", 0.0, -0.4, 0.4, "The side lump raised out of the ground (over 0) or sunk into it (under 0), as much of the deposit."],
			["side_shift", 0.0, -0.5, 0.5, "The side lump moved sideways, as much of the deposit."],
			["side_shift_back", 0.0, -0.5, 0.5, "The side lump moved back (over 0) or forward (under 0), as much of the deposit."],
			["side_tilt", 0.0, -60.0, 60.0, "The side lump tipped over to one side (degrees)."],
			["side_turn", 0.0, -180.0, 180.0, "The side lump turned about its upright (degrees)."],
		]],
		["Surface", [
			["side_rough", 1.0, 0.0, 2.5, "How rough and lumpy the side lump is (x its own)."],
			["side_grain", 1.0, 0.3, 3.0, "How fine its lumps are: many small ones (over 1) or a few broad ones (x their own)."],
			["side_frequency", 1.0, 0.3, 3.0, "How fast its rock's noise changes over it (x its own)."],
			["side_octaves", 5, 1, 8, "How many layers of ever finer bumps its noise has."],
			["side_variant", 0, 0, 40, "Another stone of the same kind (its noise's seed moved on this many)."],
		]],
		["Detail", [
			["side_segments", 14, 5, 32, "The sides round it: smooth, or a few broad faces."],
			["side_rings", 8, 3, 20, "The rings from its top to its bottom."],
			["side_flat", 0.0, 0.0, 0.8, "How much of its underside is cut flat, as if split off the bedrock."],
			["side_glints", 0.0, 0.0, 1.0, "The share of its faces glinting with crystal."],
		]],
	]],
]


## {crystal, ore} (SurfaceTools, any thread): a crystal cluster (hexagonal prisms with pointed tips,
## leaning out of a stub of rock) and an ore boulder (a lumpy sphere), unit
## sized, the crystal parts marked in the vertex colour (red = 1). `p` its properties (AssetProps.values - none:
## as the game makes it); `split`: also each part's own arrays (Morpheas's parts) - "ore_parts" [base, side lump],
## "crystal_parts" [stub, [each crystal...]], and "joints" for each ([parent, child, at, dir, up], AssetParts).
static func build(_seed := 0, p := {}, split := false) -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var stub := [Vector3(0, 0.1, 0), Vector3(0.75, 0.35, 0.7), 11]
	_lump(st, stub[0], stub[1], stub[2], 0.0, p, "base")
	var prisms: Array = []
	for k in CRYSTALS:
		var lean := Vector3(rng.randf_range(-0.55, 0.55), 1.0, rng.randf_range(-0.55, 0.55)).normalized()
		if k == 0:
			lean = Vector3(0.05, 1, 0.08).normalized()
		var base := Vector3(rng.randf_range(-0.4, 0.4), 0.15, rng.randf_range(-0.4, 0.4)) * (0.3 if k == 0 else 1.0)
		var len := rng.randf_range(0.5, 0.95) * (1.6 if k == 0 else 1.0)
		var pr := [base, lean, len, rng.randf_range(0.09, 0.16) * (1.5 if k == 0 else 1.0), rng.randf() * TAU]
		prisms.append(pr)
		_prism(st, pr[0], pr[1], pr[2], pr[3], pr[4], p)
	st.generate_normals()
	var crystal := st
	var ore_lumps := [[Vector3(0, 0.38, 0), Vector3(0.75, 0.5, 0.65), 77, "base"], [Vector3(0.45, 0.2, 0.25), Vector3(0.35, 0.28, 0.32), 78, "side"]]
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l: Array in ore_lumps:
		_lump(st, l[0], l[1], l[2], 0.0, p, l[3])
	st.generate_normals()
	var out := {"crystal": crystal, "ore": st}
	if split:
		var one := func(add: Callable) -> Array:
			var t := SurfaceTool.new()
			t.begin(Mesh.PRIMITIVE_TRIANGLES)
			add.call(t)
			t.generate_normals()
			return t.commit_to_arrays()
		var lumps: Array = []
		for l: Array in ore_lumps:
			lumps.append(one.call(func(t: SurfaceTool): _lump(t, l[0], l[1], l[2], 0.0, p, l[3])))
		var cs: Array = []
		for pr: Array in prisms:
			cs.append(one.call(func(t: SurfaceTool): _prism(t, pr[0], pr[1], pr[2], pr[3], pr[4], p)))
		out["ore_parts"] = lumps
		out["crystal_parts"] = [one.call(func(t: SurfaceTool): _lump(t, stub[0], stub[1], stub[2], 0.0, p, "base")), cs]
		# (where they meet: the side lump at its centre, out of the boulder; each crystal at its foot, along it)
		var sc: Vector3 = _placed(ore_lumps[1][0], p, "side")
		var bc: Vector3 = _placed(ore_lumps[0][0], p, "base")
		out["ore_joints"] = [["base", "growth", sc, (sc - bc).normalized(), Vector3.UP]]
		var cj: Array = []
		for k in prisms.size():
			var pr: Array = prisms[k]
			var a := _whole(pr[0], p)
			cj.append(["base", "growth#%d" % (k + 1), a, (_whole(pr[0] + pr[1], p) - a).normalized(), Vector3.FORWARD])
		out["crystal_joints"] = cj
	return out


## A lump's centre `c` where its part's properties (`pre`: base / side) and the whole deposit's put it.
static func _placed(c: Vector3, p: Dictionary, pre: String) -> Vector3:
	if p.is_empty():
		return c
	return _whole(c + Vector3(float(p.get(pre + "_shift", 0.0)), float(p.get(pre + "_lift", 0.0)), float(p.get(pre + "_shift_back", 0.0))), p)


## A point of the deposit moved by the whole deposit's properties (the defaults: where it was).
static func _whole(v: Vector3, p: Dictionary) -> Vector3:
	if p.is_empty():
		return v
	var spin := float(p.get("spin", 0.0))
	var lean := float(p.get("lean", 0.0))
	var squash := float(p.get("squash", 1.0))
	var stretch := float(p.get("stretch", 1.0))
	var sink := float(p.get("sink", 0.0))
	if squash != 1.0 or stretch != 1.0:
		v = Vector3(v.x * stretch, v.y * squash, v.z)
	if lean != 0.0:
		v = v.rotated(Vector3.BACK, deg_to_rad(lean))
	if spin != 0.0:
		v = v.rotated(Vector3.UP, deg_to_rad(spin))
	if sink != 0.0:
		v.y -= sink
	return v


## A hexagonal crystal: six sides from `base` along `dir`, `len` long, a point on top.
static func _prism(st: SurfaceTool, base: Vector3, dir: Vector3, len: float, r: float, turn: float, p := {}) -> void:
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
			st.add_vertex(_whole(v, p))


## A lump of rock: a sphere pushed about by noise, at `c` with radii `s` - shaped by its part's properties
## (`p`, the keys "<pre>_...": base / side) and the whole deposit's.
static func _lump(st: SurfaceTool, c: Vector3, s: Vector3, seed: int, crystal: float, p := {}, pre := "base") -> void:
	var q := func(k: String, d: Variant) -> Variant: return p.get(pre + "_" + k, d)
	var n := FastNoiseLite.new()
	n.seed = seed + int(q.call("variant", 0))
	n.frequency = 1.1 * float(q.call("frequency", 1.0))
	var oct := int(q.call("octaves", 5))
	if oct != n.fractal_octaves:
		n.fractal_octaves = oct
	var segs := int(q.call("segments", 14))
	var rings := int(q.call("rings", 8))
	var grain := 1.4 * float(q.call("grain", 1.0))
	var rough := 0.35 * float(q.call("rough", 1.0))
	var k := Vector3(float(q.call("width", 1.0)), float(q.call("height", 1.0)), float(q.call("depth", 1.0)))
	var flat := float(q.call("flat", 0.0))
	var tilt := deg_to_rad(float(q.call("tilt", 0.0)))
	var turn := deg_to_rad(float(q.call("turn", 0.0)))
	var wx := float(p.get("weathering", 0.0))
	var cc := c + Vector3(float(q.call("shift", 0.0)), float(q.call("lift", 0.0)), float(q.call("shift_back", 0.0)))
	var glints := float(q.call("glints", 0.0))
	var gr := RandomNumberGenerator.new()
	gr.seed = seed * 7 + 1
	st.set_color(Color(crystal, 0, 0))
	var pt := func(r: int, g: int) -> Vector3:
		var th := PI * r / rings
		var ph := TAU * g / segs
		var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
		var o := d * (1.0 + n.get_noise_3dv(d * grain) * rough) * (s * k)
		if wx > 0.0:
			o = o.lerp(d * (s * k).dot(Vector3.ONE) / 3.0, wx)
		if flat > 0.0:
			o.y = maxf(o.y, -s.y * k.y * (1.0 - flat))
		if tilt != 0.0:
			o = o.rotated(Vector3.BACK, tilt)
		if turn != 0.0:
			o = o.rotated(Vector3.UP, turn)
		return _whole(cc + o, p)
	for r in rings:
		for g in segs:
			var a: Vector3 = pt.call(r, g)
			var b: Vector3 = pt.call(r, g + 1)
			var cc2: Vector3 = pt.call(r + 1, g)
			var d: Vector3 = pt.call(r + 1, g + 1)
			if glints > 0.0:
				st.set_color(Color(1, 0, 0) if gr.randf() < glints else Color(crystal, 0, 0))
			for v in [a, cc2, b, b, cc2, d]:   # (clockwise seen from outside: Godot's front faces - not the lump's insides)
				st.add_vertex(v)
