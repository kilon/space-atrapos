extends RefCounted
## The Minotaur's labrys - a weapon of its own (gear "minotaur_labrys"; Morpheas: Weapons > The Minotaur's labrys): the
## great double axe - a wrapped haft (gold bands, a gold pommel and finial), a gold socket, two crescent bronze bits
## with gold spirals on both faces. Made with the Minotaur's palette (its MNT_Axe* materials) and the Minoan makers
## (its skin's `mn`: lathe, slab, m_spiral, flat), on its own skeleton: "grip" (its root - the Minotaur's "labrys" bone,
## in its right fist, at run time) and "labrys.head" (the socket and the bits: the axe's head on its haft).
## A weapon's maker (build.gd build_gear; weapons/rifle.gd's header). No class_name (loaded by path).

const SOCKET := "labrys"
const ROOT := "grip"
const CLIPS := {}
const HEAD_AT := 0.72          # the head's middle: how far up the haft from the grip (its share of HAFT's unit)


static func bones(s, r) -> Dictionary:
	var h: Vector3 = s.GRIP + s.HAFT * HEAD_AT
	return {"labrys.head": [ROOT, (r.REST[SOCKET] as Transform3D).affine_inverse() * h]}


static func pose(_clip: String, _t: float, _s, _r) -> Dictionary:
	return {}


## In the armature's space, as the Minotaur holds it: GRIP the fist's middle, HAFT the haft's way, BITS the bits' way
## (its skin's).
static func make(s, k) -> void:
	s._use(k)
	var mn = s.mn
	k.bone(SOCKET)
	var g: Vector3 = s.GRIP
	var a: Vector3 = s.HAFT
	var b: Vector3 = s.BITS
	var side := Vector3(1, 0, 0)
	k.tube("AxeHaft", g - a * 0.22, g + a * 0.86, 0.017, 0.016, {"mat": "axe_haft", "seg": 10, "outline": 0})
	for tr in [[-0.15, 0.021], [0.1, 0.021], [0.55, 0.02]]:
		var t: float = tr[0]
		k.tube("AxeBand", g + a * (t - 0.012), g + a * (t + 0.012), tr[1], {"mat": "axe_gold", "seg": 10, "outline": 0})
	k.ball("AxePommel", g - a * 0.235, 0.027, "axe_gold", {"seg": 12, "outline": 0})
	k.ball("AxeFinial", g + a * 0.875, 0.022, "axe_gold", {"seg": 10, "outline": 0})
	k.bone("labrys.head")
	var h := g + a * HEAD_AT
	mn.lathe("AxeSocket", h - a * 0.08, a, [[0.026, 0.0], [0.03, 0.01], [0.027, 0.08], [0.03, 0.15], [0.026, 0.16]], ["axe_gold"], {"seg": 14})
	var bit := [[0.02, -0.045], [0.08, -0.05], [0.15, -0.09], [0.2, -0.142], [0.232, -0.105], [0.248, -0.055], [0.253, 0.0], [0.248, 0.055],
		[0.232, 0.105], [0.2, 0.142], [0.15, 0.09], [0.08, 0.05], [0.02, 0.045]]
	for sg in [1.0, -1.0]:
		var pts: Array = []
		for uv in bit:
			pts.append([uv[0] * sg, uv[1]])
		if sg < 0:
			pts.reverse()
		mn.slab("AxeBit", pts, h, side, {"uhint": b, "vhint": a, "thick": 0.016, "mat": "axe", "bevel": 0.006})
		for f in [1.0, -1.0]:
			var at: Vector3 = h + b * (0.165 * sg) + side * (0.008 * f)
			mn.m_spiral(mn.flat(at, side * f, a), 0.05, "axe_gold", {"hand": sg * f, "lift": 0.0025})
