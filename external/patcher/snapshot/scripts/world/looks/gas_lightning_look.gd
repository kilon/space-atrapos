class_name GasLightningLook
extends RefCounted
## A stroke of lightning in a gas giant's air (CosmosGas strikes them): a jagged main channel with branches
## forking off it, made once a shape (a few of each kind, on a worker) and placed by a transform - a unit
## bolt from its origin to +Y, stretched to its length. Three kinds: "vertical" (from cloud to cloud down
## through the layers), "crawler" (a long one running sideways under the deck, many branches spread out
## flat) and "strike" (a short, straight-ish one that ends on your ship). Drawn by gas_lightning.gdshader:
## each segment a ribbon facing the camera (see the shader for the vertex channels).
## Edited live in Morpheas (Planets > Gas giant lightning).

const SHADER := preload("res://shaders/world/gas_lightning.gdshader")
const FX := preload("res://scripts/world/fx/fx_ec.gd")   # (ECurve cages - switched off: fx_ec.on())
const KINDS := ["vertical", "crawler", "strike"]
# Per kind: [points along the main channel, sideways wander (x length) a step, branches, branch length (x),
# their brightness, sub-branches each]
const SHAPE := {
	"vertical": [56, 0.022, Vector2i(4, 8), Vector2(0.12, 0.35), 0.55, 1],
	"crawler": [72, 0.016, Vector2i(9, 15), Vector2(0.1, 0.3), 0.6, 2],
	"strike": [34, 0.03, Vector2i(2, 4), Vector2(0.08, 0.2), 0.45, 0],
}
const FLATTEN := 0.25           # a crawler's branches: how far out of its plane they stray (x)
const SMOOTH := 0.35            # how much each step keeps of the last one's wander (0: all new)


## A bolt of `params["kind"]` from seed `seed`: {arrays (ArrayMesh arrays: VERTEX, NORMAL, TEX_UV, TEX_UV2,
## INDEX), made: {segments, branches}}. Unit length along +Y.
static func build(seed: int, params: Dictionary) -> Dictionary:
	var kind := str(params.get("kind", "vertical"))
	if not SHAPE.has(kind):
		kind = "vertical"
	var S: Array = SHAPE[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + KINDS.find(kind)
	var out := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "i": PackedInt32Array()}
	if FX.on():   # (ECurve: every channel one ribbon cage in one object - fx_ec; the arrays from the mesher)
		out["rec"] = FX.Rec.new("bolt", "fx.glow", 0)
	var flat := kind == "crawler"
	var main := _channel(rng, Vector3.ZERO, Vector3.UP, 1.0, int(S[0]), float(S[1]), flat, true)
	_ribbon(out, main, 1.0, 0.0, 1.0)
	var nb := rng.randi_range(int(S[2].x), int(S[2].y))
	var branches := 0
	for b in nb:
		var at := rng.randi_range(int(main.size() * 0.1), int(main.size() * 0.85))
		var t0 := float(at) / float(main.size() - 1)
		var dir := _fork(rng, (main[mini(at + 1, main.size() - 1)] - main[at]).normalized(), flat)
		var L := rng.randf_range(S[3].x, S[3].y)
		var pts := _channel(rng, main[at], dir, L, maxi(int(S[0] * L * 1.6), 6), float(S[1]) * 1.4, flat, false)
		_ribbon(out, pts, float(S[4]), t0, t0 + L)
		branches += 1
		for sb in int(S[5]):   # (a fork off the fork)
			if rng.randf() < 0.6:
				var a2 := rng.randi_range(1, pts.size() - 2)
				var t2 := t0 + L * float(a2) / float(pts.size() - 1)
				var d2 := _fork(rng, (pts[a2 + 1] - pts[a2]).normalized(), flat)
				var L2 := L * rng.randf_range(0.3, 0.55)
				var p2 := _channel(rng, pts[a2], d2, L2, maxi(int(S[0] * L2 * 1.6), 4), float(S[1]) * 1.6, flat, false)
				_ribbon(out, p2, float(S[4]) * 0.6, t2, t2 + L2)
				branches += 1
	if out.has("rec"):
		var rec: RefCounted = out["rec"]
		var ea: Array = rec.call("arrays", ["own_normal", "uv", "uv2"])
		return {"arrays": ea, "made": {"segments": int(rec.call("face_count")), "branches": branches},
			"model": FX.model("Gas giant lightning", [["body", "Bolt", rec]])}
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = out["v"]
	a[Mesh.ARRAY_NORMAL] = out["n"]
	a[Mesh.ARRAY_TEX_UV] = out["uv"]
	a[Mesh.ARRAY_TEX_UV2] = out["uv2"]
	a[Mesh.ARRAY_INDEX] = out["i"]
	return {"arrays": a, "made": {"segments": (out["i"] as PackedInt32Array).size() / 6, "branches": branches}}


## The mesh of a build (main thread: ArrayMesh from many workers at once races).
static func mesh_of(arrays: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.custom_aabb = AABB(Vector3(-0.6, -0.1, -0.6), Vector3(1.2, 1.2, 1.2))   # (the ribbons grow sideways in the shader)
	return m


## The material: one for every bolt (each its own age / reach / power as instance parameters).
static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = 3   # (after the air's volume (2): drawn over it, its own mist by the distance)
	return m


## A wandering channel of `n` points from `from` heading `dir`, `L` long: each step goes on mostly the
## same way, wandering sideways (`wander` x L a step, part of the last step's kept); a main channel ends
## where it should (pinned to `from` + dir * L).
static func _channel(rng: RandomNumberGenerator, from: Vector3, dir: Vector3, L: float, n: int, wander: float, flat: bool, pinned: bool) -> PackedVector3Array:
	var pts := PackedVector3Array([from])
	var side_a := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
	var side_b := dir.cross(side_a).normalized()
	var off := Vector3.ZERO
	var last := Vector3.ZERO
	for i in range(1, n):
		var t := float(i) / float(n - 1)
		var kick := side_a * rng.randfn(0.0, 1.0) + side_b * rng.randfn(0.0, 1.0) * (FLATTEN if flat else 1.0)
		last = last * SMOOTH + kick * wander * L * (1.0 - SMOOTH)
		off += last
		if pinned:
			off *= 1.0 - smoothstep(0.75, 1.0, t) * 0.35   # (drawn back to its end)
		pts.append(from + dir * L * t + (off * (1.0 - t * t) if pinned else off))
	return pts


## A branch's heading off channel direction `d`: 20-55 degrees out, onward.
static func _fork(rng: RandomNumberGenerator, d: Vector3, flat: bool) -> Vector3:
	var axis := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	if not flat:
		axis = axis.rotated(d, rng.randf_range(0.0, TAU))
	return d.rotated(axis, rng.randf_range(0.35, 0.95) * (1.0 if rng.randf() < 0.5 else -1.0)).normalized()


## Quads along `pts`: two vertices a point (side -1 / 1), the segment's direction in NORMAL, `bright` in
## UV.y, the leader's time (t0 .. t1 along the bolt) in UV2.x.
static func _ribbon(out: Dictionary, pts: PackedVector3Array, bright: float, t0: float, t1: float) -> void:
	if out.has("rec"):   # (ECurve: the channel's cage - its sides a hair apart; each face's corners the old vertices' data)
		var m := pts.size() - 1
		FX.ribbon_rails(out["rec"], Array(pts), 1.0, func(i: int, side: float, seg: int) -> Array:
			var br := bright * lerpf(1.0, 0.55, float(seg) / float(m)) if t0 > 0.0 else bright
			return [Vector2(side, br), (pts[seg + 1] - pts[seg]).normalized(), Vector2(lerpf(t0, t1, float(i) / float(m)), 0.0), Color.WHITE])
		return
	var v: PackedVector3Array = out["v"]
	var nn: PackedVector3Array = out["n"]
	var uv: PackedVector2Array = out["uv"]
	var uv2: PackedVector2Array = out["uv2"]
	var ix: PackedInt32Array = out["i"]
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var d := (b - a).normalized()
		var base := v.size()
		var ta := lerpf(t0, t1, float(i) / float(pts.size() - 1))
		var tb := lerpf(t0, t1, float(i + 1) / float(pts.size() - 1))
		var br := bright * lerpf(1.0, 0.55, float(i) / float(pts.size() - 1)) if t0 > 0.0 else bright   # (a branch dims to its tip)
		for q in [[a, -1.0, ta], [a, 1.0, ta], [b, -1.0, tb], [b, 1.0, tb]]:
			v.append(q[0])
			nn.append(d)
			uv.append(Vector2(q[1], br))
			uv2.append(Vector2(q[2], 0.0))
		ix.append_array([base, base + 2, base + 1, base + 1, base + 2, base + 3])
	out["v"] = v
	out["n"] = nn
	out["uv"] = uv
	out["uv2"] = uv2
	out["i"] = ix
