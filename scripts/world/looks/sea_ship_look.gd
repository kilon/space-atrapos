class_name SeaShipLook
extends RefCounted
## The sea ships' look (CosmosSea sails them: SeaTraffic's timetable, SeaShip the node):
## a merchantman (broad and deep, one great square sail, its hold's goods stacked on deck,
## a cabin aft, the goose-neck sternpost), a ferry (a galley: long and low, a bronze ram at
## its waterline, a bank of oars a side, an awning over its passengers' benches, the fan of
## the stern ornament), a fishing boat (small, a lug of sail, its nets and baskets) and a
## river barge (river_boats.gd: low enough for the canals' vaults - no mast, four oars a side,
## its jars and bales of the city's goods on deck, a helmsman's bench aft).
## The hull lofted through sections (a round bilge below the waterline, the topsides
## flaring a little to the sheer, rising to the stem and the stern), smooth-skinned; pitch
## black under the water with the empire's glowing keel line (their ships' drive), its
## paint above with the accent's wale, the eye of the empire's roundel at the bow, a
## wooden deck inside a bulwark and its rail; the mast, the yard and the sail (its emblem
## on it) - in EmpireKit's zones, the empire's material. Ship-local: x to starboard, y up
## (0 the waterline), -z the bow. Plain data: a worker builds it.
## Edited live in Morpheas (Talos): this file is the "Sea ships" entry's source.
##   SeaShipLook.build(seed, {kind, empire})   # {hull, sail, furled, lamps, oars [port, starboard], deck}

## Each kind's numbers: length, beam, draft, the deck over the waterline, the bulwark over
## the deck, the sheer's rise at the bow and the stern, how full its lines are (the
## half-breadth's power: lower is fuller), the mast's place (z) and height over the deck,
## the sail's width and drop, the gangway's place (z), oars a side.
const KINDS := {
	"merchant": {"len": 26.0, "beam": 7.6, "draft": 1.9, "deck": 1.45, "rail": 0.95, "rise_bow": 1.7, "rise_stern": 1.5, "full": 0.55,
		"mast_z": -2.0, "mast_h": 15.0, "sail_w": 13.0, "sail_h": 9.0, "gang_z": 4.6, "oars": 0},
	"ferry": {"len": 30.0, "beam": 6.0, "draft": 1.3, "deck": 1.25, "rail": 0.85, "rise_bow": 0.9, "rise_stern": 1.6, "full": 0.62,
		"mast_z": -3.5, "mast_h": 11.0, "sail_w": 10.0, "sail_h": 6.5, "gang_z": 2.2, "oars": 12},
	"fisher": {"len": 9.0, "beam": 3.0, "draft": 0.75, "deck": 0.7, "rail": 0.55, "rise_bow": 0.7, "rise_stern": 0.45, "full": 0.5,
		"mast_z": -1.2, "mast_h": 6.0, "sail_w": 4.2, "sail_h": 3.6, "gang_z": 0.6, "oars": 0},
	"barge": {"len": 10.5, "beam": 2.6, "draft": 0.45, "deck": 0.3, "rail": 0.28, "rise_bow": 0.3, "rise_stern": 0.25, "full": 0.42,
		"mast_z": 0.0, "mast_h": 0.0, "sail_w": 0.0, "sail_h": 0.0, "gang_z": 0.0, "oars": 4},
}
const SECTIONS := 14             # along the hull - few: the cage's edges are curves through them (2026-12-11, was 28)
const ROUND := 4                 # round the bilge (a side), keel to the waterline - few: the cage's edges curve (2026-12-11, was 9)
const UPPER_T := [0.68, 1.0]     # up the topsides, the waterline to the sheer: each ring's share of the way (the last row the wale)
const RAIL_W := 0.14             # m: the bulwark's thickness


static func build(seed: int, params: Dictionary) -> Dictionary:
	return make(str(params.get("kind", "merchant")), str(params.get("empire", "minoa")), seed)


## A ship of `kind` (KINDS) in `empire`'s look: {hull, sail (set), furled (the sail brailed up to
## its yard), lamps (its lanterns: EmpireKit's lamp zone), oars ([port, starboard]: a side's oars
## each, pivoting on their tholes - empty for a ship without), deck {y, rail, z0, z1, half
## [[z, half width]...] (the deck's own, inside the bulwark), gang_z, seats [[at, face]...],
## crew [ship-local spots], cargo [spots on deck], cabin [mn, mx] (Vector3s: a block on deck)}}.
## Its lines a little its own by `seed`.
static func make(kind: String, empire: String, seed: int) -> Dictionary:
	var K: Dictionary = KINDS.get(kind, KINDS["merchant"]).duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	K["len"] = float(K["len"]) * rng.randf_range(0.96, 1.04)
	K["beam"] = float(K["beam"]) * rng.randf_range(0.96, 1.04)
	var m := _mesher()
	var lamps := _mesher()
	var deck := _hull(m, K, kind)
	_stem_and_stern(m, K, kind, empire)
	var sail := _mesher()
	var furled := _mesher()
	if float(K["mast_h"]) > 0.0:   # (a barge: none - under the canals' vaults)
		_rig(m, K, kind)
		_sail(sail, furled, K, kind)
	_fittings(m, lamps, K, kind, deck, rng)
	var oars: Array = []
	var oar_recs: Array = []
	if int(K["oars"]) > 0:
		for side: float in [-1.0, 1.0]:
			var om := _mesher()
			_oars(om, K, side)
			oars.append(om.arrays())
			oar_recs.append(om)
	deck["kind"] = kind
	deck["len"] = K["len"]
	deck["beam"] = K["beam"]
	deck["draft"] = K["draft"]
	deck["mast"] = Vector3(0, float(K["deck"]) + float(K["mast_h"]), float(K["mast_z"]))
	return {"hull": m.arrays(), "sail": sail.arrays(), "furled": furled.arrays(), "lamps": lamps.arrays(), "oars": oars, "deck": deck,
		"recs": {"hull": m, "sail": sail, "furled": furled, "lamps": lamps, "oars": oar_recs}}   # (the quad cages as laid - Morpheas's model)


## A mesher: a spline-cage recorder (ShipKit.ec_rec) - the same arrays out, made of quad cages.
static func _mesher() -> EmpireKit.Mesher:
	var r := ShipKit.ec_rec()
	r.set_meta("ring", 4)   # (round things in 4 arcs: the fewest edges a circle needs - 2026-12-11)
	return r


# --- The hull ------------------------------------------------------------------------------

## The hull's half-breadth at the waterline `u` of the way aft (0 the stem, 1 the sternpost).
static func half(K: Dictionary, u: float) -> float:
	return float(K["beam"]) * 0.5 * pow(sin(PI * clampf(u, 0.0, 1.0)), float(K["full"]))


## The sheer (the bulwark's top over the waterline) at `u`.
static func sheer(K: Dictionary, u: float) -> float:
	var top := float(K["deck"]) + float(K["rail"])
	return top + float(K["rise_bow"]) * pow(1.0 - u, 4.0) + float(K["rise_stern"]) * pow(u, 4.0)


static func draft_at(K: Dictionary, u: float) -> float:
	return float(K["draft"]) * pow(sin(PI * clampf(u * 0.92 + 0.04, 0.0, 1.0)), 0.35)


static func z_of(K: Dictionary, u: float) -> float:
	return -float(K["len"]) * 0.5 + u * float(K["len"])


## The hull's skin (both sides, smooth), the bulwark's inside and its rail, the deck: the deck's numbers.
static func _hull(m: EmpireKit.Mesher, K: Dictionary, kind: String) -> Dictionary:
	var rings: Array = []   # [i] -> [j] Vector3 (starboard: x >= 0), keel (j 0) to the sheer
	for i in SECTIONS + 1:
		var u := float(i) / SECTIONS
		var z := z_of(K, u)
		var w := maxf(half(K, u), 0.04)
		var d := draft_at(K, u)
		var top := sheer(K, u)
		var ring: Array = []
		for j in ROUND + 1:
			var a := float(j) / ROUND * PI * 0.5
			ring.append(Vector3(maxf(w * pow(sin(a), 0.75), 0.02 if j > 0 else 0.0), -d * pow(cos(a), 1.25), z))
		for t: float in UPPER_T:
			ring.append(Vector3(w * (1.0 + 0.07 * t), top * t, z))
		rings.append(ring)
	var J: int = (rings[0] as Array).size()
	var wl_j := ROUND   # (the waterline's ring point)
	for side: float in [1.0, -1.0]:
		var P := func(i: int, j: int) -> Vector3:
			var p: Vector3 = rings[clampi(i, 0, SECTIONS)][clampi(j, 0, J - 1)]
			return Vector3(p.x * side, p.y, p.z)
		var N := func(i: int, j: int) -> Vector3:
			if j == 0:
				return Vector3.DOWN   # (the keel: both sides' one normal - smooth across, no crease)
			var du: Vector3 = P.call(i + 1, j) - P.call(i - 1, j)
			var dv: Vector3 = P.call(i, j + 1) - P.call(i, j - 1)
			var n := du.cross(dv)
			var p: Vector3 = P.call(i, j)
			if n.dot(Vector3(p.x, p.y + 0.3, 0.0)) < 0.0:
				n = -n
			if n.length_squared() < 1e-10:
				return Vector3(side, 0, 0)
			return n.normalized()
		for i in SECTIONS:
			for j in J - 1:
				var y1: float = (P.call(i, j + 1) as Vector3).y
				var zone := EmpireKit.IRON if y1 <= 0.05 else EmpireKit.MAIN
				if j >= J - 2:
					zone = EmpireKit.ACCENT   # (the wale: the accent's band under the rail)
				if j == wl_j - 1 and absf(float(i) / SECTIONS - 0.5) < 0.36:
					zone = EmpireKit.IRON
				m.quad_n(P.call(i, j), P.call(i + 1, j), P.call(i + 1, j + 1), P.call(i, j + 1), N.call(i, j), N.call(i + 1, j), N.call(i + 1, j + 1), N.call(i, j + 1), zone)
		if m.has_method("_curve"):   # (a cage: its skin's edges curves through the grid - Catmull-Rom along and round - not
			var o: Dictionary = m.call("_obj")   # straight lines between the points; no creases - 2026-12-12)
			o["smooth"] = true
			var Q := func(i: int, j: int) -> Vector3:
				return P.call(i, j) if i >= 0 and i <= SECTIONS and j >= 0 and j < J else Vector3.INF
			for i in SECTIONS + 1:
				for j in J:
					if i < SECTIONS:
						m.call("_curve", o, P.call(i, j), P.call(i + 1, j), Q.call(i - 1, j), Q.call(i + 2, j))
					if j < J - 1:
						m.call("_curve", o, P.call(i, j), P.call(i, j + 1), Q.call(i, j - 1), Q.call(i, j + 2))
	# The deck: flat at its height, from where the hull's that wide to where it narrows away.
	var dy := float(K["deck"])
	var half_tab: Array = []
	for i in SECTIONS + 1:
		var u := float(i) / SECTIONS
		var w := _beam_at(rings[i], dy) - RAIL_W
		half_tab.append([z_of(K, u), maxf(w, 0.0)])
	var i0 := 1
	var i1 := SECTIONS - 1
	while i0 < SECTIONS and float(half_tab[i0][1]) < 0.35:
		i0 += 1
	while i1 > 0 and float(half_tab[i1][1]) < 0.35:
		i1 -= 1
	for i in range(i0, i1):
		var za := float(half_tab[i][0])
		var zb := float(half_tab[i + 1][0])
		var wa := float(half_tab[i][1])
		var wb := float(half_tab[i + 1][1])
		m.quad(Vector3(-wa, dy, za), Vector3(wa, dy, za), Vector3(wb, dy, zb), Vector3(-wb, dy, zb), EmpireKit.WOOD, Vector3(0, dy - 1.0, (za + zb) * 0.5))
	# (the deck's ends closed down to the hull: a bulkhead at each)
	for e: int in [i0, i1]:
		var z := float(half_tab[e][0])
		var w := float(half_tab[e][1])
		var out := -1.0 if e == i0 else 1.0
		m.quad(Vector3(-w, dy, z), Vector3(w, dy, z), Vector3(w, sheer(K, float(e) / SECTIONS) - 0.05, z), Vector3(-w, sheer(K, float(e) / SECTIONS) - 0.05, z), EmpireKit.WOOD, Vector3(0, dy + 0.5, z + out))   # (facing the deck: behind it the hull's end)
	# The bulwark's inside (wood, its own skin a rail's thickness in) and the cap rail over both.
	for side: float in [1.0, -1.0]:
		for i in range(i0, i1):
			var ua := float(i) / SECTIONS
			var ub := float(i + 1) / SECTIONS
			var za := float(half_tab[i][0])
			var zb := float(half_tab[i + 1][0])
			var wa := float(half_tab[i][1]) * side
			var wb := float(half_tab[i + 1][1]) * side
			var ta := sheer(K, ua)
			var tb := sheer(K, ub)
			m.quad(Vector3(wa, dy, za), Vector3(wb, dy, zb), Vector3(wb, tb, zb), Vector3(wa, ta, za), EmpireKit.WOOD, Vector3(side * 100.0, dy + 0.5, (za + zb) * 0.5))   # (facing the deck: behind it the planking)
			var oa := _beam_at(rings[i], ta) * side
			var ob := _beam_at(rings[i + 1], tb) * side
			m.quad(Vector3(wa, ta, za), Vector3(wb, tb, zb), Vector3(ob, tb, zb), Vector3(oa, ta, za), EmpireKit.WOOD, Vector3(0, ta - 1.0, (za + zb) * 0.5))
	# (the hull's own top beyond the deck's ends: closed over - the foredeck and the poop's planking)
	for rng2: Array in [[0, i0], [i1, SECTIONS]]:
		for i in range(int(rng2[0]), int(rng2[1])):
			var ua := float(i) / SECTIONS
			var ub := float(i + 1) / SECTIONS
			var ta := sheer(K, ua)
			var tb := sheer(K, ub)
			var wa := _beam_at(rings[i], ta)
			var wb := _beam_at(rings[i + 1], tb)
			m.quad(Vector3(-wa, ta, z_of(K, ua)), Vector3(wa, ta, z_of(K, ua)), Vector3(wb, tb, z_of(K, ub)), Vector3(-wb, tb, z_of(K, ub)), EmpireKit.WOOD, Vector3(0, minf(ta, tb) - 1.0, (z_of(K, ua) + z_of(K, ub)) * 0.5))
	return {"y": dy, "rail": float(K["rail"]), "z0": float(half_tab[i0][0]) + 0.3, "z1": float(half_tab[i1][0]) - 0.3, "half": half_tab.slice(i0, i1 + 1),
		"gang_z": float(K["gang_z"]), "seats": [], "crew": [], "cargo": [], "cabin": []}


## A ring's half-breadth at height `y`.
static func _beam_at(ring: Array, y: float) -> float:
	for j in ring.size() - 1:
		var a: Vector3 = ring[j]
		var b: Vector3 = ring[j + 1]
		if y >= a.y and y <= b.y:
			return lerpf(a.x, b.x, (y - a.y) / maxf(b.y - a.y, 1e-4))
	return (ring[ring.size() - 1] as Vector3).x


## The deck's half width at ship-local `z` (inside the bulwark), 0 off its ends.
static func deck_half(deck: Dictionary, z: float) -> float:
	var tab: Array = deck["half"]
	if tab.is_empty() or z < float(tab[0][0]) or z > float(tab[tab.size() - 1][0]):
		return 0.0
	for k in tab.size() - 1:
		if z <= float(tab[k + 1][0]):
			var t := (z - float(tab[k][0])) / maxf(float(tab[k + 1][0]) - float(tab[k][0]), 1e-4)
			return lerpf(float(tab[k][1]), float(tab[k + 1][1]), t)
	return float(tab[tab.size() - 1][1])


# --- Stem, stern, ornaments ----------------------------------------------------------------

static func _curve(m: EmpireKit.Mesher, pts: Array, r0: float, r1: float, zone: int) -> void:
	if m.has_method("_arcs"):
		var rs: Array = []
		for k in pts.size():
			rs.append(lerpf(r0, r1, float(k) / (pts.size() - 1)))
		_tube(m, pts, rs, [zone])
		return
	for k in pts.size() - 1:
		var t0 := float(k) / (pts.size() - 1)
		var t1 := float(k + 1) / (pts.size() - 1)
		m.cyl(pts[k], pts[k + 1], lerpf(r0, r1, t0), lerpf(r0, r1, t1), zone, 8, k == 0 or k == pts.size() - 2)


## (A cage) One smooth tube through `pts` (radius `rs[k]` at each): rings of the recorder's count, their edges arcs, the
## edges along curves through the rings (Catmull-Rom), its ends capped - one welded piece, no creases at its joints.
## `zones`: each band's (the last repeats).
static func _tube(m: EmpireKit.Mesher, pts: Array, rs: Array, zones: Array) -> void:
	var n := int(m.get_meta("ring", 8))
	var cnt := pts.size()
	if cnt < 2:
		return
	m.call("ec_group")
	var tans: Array = []
	for k in cnt:
		tans.append(((pts[mini(k + 1, cnt - 1)] as Vector3) - pts[maxi(k - 1, 0)]).normalized())
	var t0: Vector3 = tans[0]
	var side := t0.cross(Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT).normalized()
	var rings: Array = []
	var norms: Array = []
	var frames: Array = []
	for k in cnt:
		var t: Vector3 = tans[k]
		side = (side - t * side.dot(t)).normalized()   # (carried along: no twist)
		var up := t.cross(side)
		var ds: float = ((pts[mini(k + 1, cnt - 1)] as Vector3) - pts[maxi(k - 1, 0)]).length()
		var dr := float(rs[mini(k + 1, cnt - 1)]) - float(rs[maxi(k - 1, 0)])
		var ring: Array = []
		var nr: Array = []
		for i in n:
			var a := TAU * i / n
			var dd := side * cos(a) + up * sin(a)
			ring.append((pts[k] as Vector3) + dd * float(rs[k]))
			nr.append((dd * ds - t * dr).normalized())
		rings.append(ring)
		norms.append(nr)
		frames.append([side, up])
	for k in cnt - 1:
		var zone: int = zones[mini(k, zones.size() - 1)]
		for i in n:
			var j := (i + 1) % n
			m.quad_n(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], norms[k][i], norms[k][j], norms[k + 1][j], norms[k + 1][i], zone)
	if float(rs[0]) > 1e-5:
		m.call("ec_cap", rings[0], zones[0], -(tans[0] as Vector3))
	if float(rs[cnt - 1]) > 1e-5:
		m.call("ec_cap", rings[cnt - 1], zones[zones.size() - 1], tans[cnt - 1])
	var o: Dictionary = m.call("_obj")
	o["smooth"] = true
	for k in cnt:
		m.call("_arcs", rings[k], pts[k], float(rs[k]), frames[k][0], frames[k][1], 0.0)
		for i in n:
			if k < cnt - 1:
				m.call("_curve", o, rings[k][i], rings[k + 1][i], rings[k - 1][i] if k > 0 else Vector3.INF, rings[k + 2][i] if k + 2 < cnt else Vector3.INF)
	m.call("ec_group")


static func _stem_and_stern(m: EmpireKit.Mesher, K: Dictionary, kind: String, empire: String) -> void:
	var L := float(K["len"])
	var zb := -L * 0.5
	var zs := L * 0.5
	var tb := sheer(K, 0.0)
	var ts := sheer(K, 1.0)
	var s := L / 26.0
	# The stem: up from the forefoot and curving forward; a merchantman's ends in a scroll, a galley's
	# stands over its ram, a boat's is a plain post.
	# (since 2026-12-22 one with the hull: up its end from the keel to the sheer, sunk into the planking, then out of it)
	var stem: Array = [Vector3(0, -draft_at(K, 0.05) * 0.92, zb + L * 0.05), Vector3(0, -draft_at(K, 0.0) * 0.45, zb + 0.1 * s), Vector3(0, tb * 0.45, zb - 0.02), Vector3(0, tb, zb - 0.06 * s)]
	if kind == "merchant":
		stem.append_array([Vector3(0, tb + 0.8 * s, zb - 0.4 * s), Vector3(0, tb + 1.7 * s, zb - 0.95 * s), Vector3(0, tb + 2.3 * s, zb - 0.9 * s)])
	elif kind == "ferry":
		stem.append_array([Vector3(0, tb + 0.7 * s, zb - 0.3 * s), Vector3(0, tb + 1.5 * s, zb - 0.95 * s)])
	else:
		stem.append(Vector3(0, tb + 0.35 * s, zb - 0.12 * s))
	_curve(m, stem, 0.24 * s, 0.13 * s, EmpireKit.WOOD)
	if kind == "merchant":
		var c: Vector3 = stem[stem.size() - 1]
		for k in (4 if not m.has_method("_arcs") else 0):   # (the scroll at its head: a spiral turned back in - 4 pieces, was 7)
			var a0 := float(k) / 4.0 * PI * 1.6 * 7.0 / 6.0
			var a1 := float(k + 1) / 4.0 * PI * 1.6 * 7.0 / 6.0
			var r0 := 0.55 * s * (1.0 - float(k) / 4.0 * 7.0 / 9.0)
			var r1 := 0.55 * s * (1.0 - float(k + 1) / 4.0 * 7.0 / 9.0)
			m.cyl(c + Vector3(0, r0 * sin(a0), -r0 * (1.0 - cos(a0))), c + Vector3(0, r1 * sin(a1), -r1 * (1.0 - cos(a1))), 0.12 * s, 0.1 * s, EmpireKit.GOLD, 8)
		if m.has_method("_arcs"):   # (a cage: the scroll one tube along its spiral)
			var sp: Array = []
			var sr: Array = []
			for k in 5:
				var a := float(k) / 4.0 * PI * 1.6 * 7.0 / 6.0
				var r := 0.55 * s * (1.0 - float(k) / 4.0 * 7.0 / 9.0)
				sp.append(c + Vector3(0, r * sin(a), -r * (1.0 - cos(a))))
				sr.append(lerpf(0.12 * s, 0.1 * s, float(k) / 4.0))
			_tube(m, sp, sr, [EmpireKit.GOLD])
	if kind == "ferry":
		# The ram: a bronze beak at the waterline, three fins.
		var tip := Vector3(0, -0.15, zb - 2.6 * s)
		var root := Vector3(0, -0.25, zb + 0.6 * s)
		m.cyl(root, tip, 0.42 * s, 0.08 * s, EmpireKit.GOLD, 10)
		for fy: float in [-0.12, 0.12]:
			m.box(Vector3(0.9 * s, 0.07, 2.2 * s), Transform3D(Basis.IDENTITY, Vector3(0, -0.2 + fy, zb - 1.4 * s)), EmpireKit.GOLD)
	# The sternpost: up and over the deck - a merchantman's a goose's neck turned forward, a galley's
	# the fan of the stern ornament (its blades), a boat's a short post.
	var post: Array = [Vector3(0, -draft_at(K, 0.95) * 0.92, zs - L * 0.05), Vector3(0, -draft_at(K, 1.0) * 0.45, zs - 0.1 * s), Vector3(0, ts * 0.45, zs + 0.02), Vector3(0, ts, zs + 0.06 * s)]
	if kind == "merchant":
		post.append_array([Vector3(0, ts + 1.1 * s, zs + 0.5 * s), Vector3(0, ts + 2.3 * s, zs + 0.62 * s), Vector3(0, ts + 3.2 * s, zs + 0.15 * s), Vector3(0, ts + 3.45 * s, zs - 0.55 * s)])
	elif kind == "ferry":
		post.append_array([Vector3(0, ts + 0.9 * s, zs + 0.45 * s), Vector3(0, ts + 1.9 * s, zs + 0.4 * s), Vector3(0, ts + 2.6 * s, zs - 0.2 * s)])
	else:
		post.append(Vector3(0, ts + 0.3 * s, zs + 0.1 * s))
	_curve(m, post, 0.26 * s, 0.12 * s, EmpireKit.WOOD)
	var head: Vector3 = post[post.size() - 1]
	if kind == "merchant":
		m.cyl(head, head + Vector3(0, -0.2, -0.75) * s, 0.2 * s, 0.07 * s, EmpireKit.GOLD, 8)   # (the goose's head)
	elif kind == "ferry":
		var base: Vector3 = post[roundi((post.size() - 1) * 0.6)]
		for f in 5:   # (the fan: its blades spread from the post's head)
			var a := -0.55 + f * 0.275
			m.cyl(base, base + Vector3(0, cos(a), sin(a) + 0.15) * 2.0 * s, 0.09 * s, 0.05 * s, EmpireKit.GOLD, 6)
	_planking(m, K, kind)
	# The eye at the bow: the empire's roundel each side, on the planking.
	var ez := zb + L * 0.075
	var ey := float(K["deck"]) * 0.62
	var eu := clampf((ez - zb) / L, 0.0, 1.0)
	var ew := half(K, eu) * 1.035 + 0.02
	var er := 0.42 * s if kind != "fisher" else 0.2
	for side: float in [-1.0, 1.0]:
		var n := Vector3(side, 0, -0.35).normalized()
		m.disc(Vector3(ew * side, ey, ez), n, Vector3.UP, er, EmpireKit.ROUNDEL, 24)
	# The steering oars: one each quarter, down into the water.
	var qz := zs - L * 0.14
	var qw := half(K, (qz - zb) / L) + 0.25
	for side: float in [-1.0, 1.0]:
		var top := Vector3(qw * side, sheer(K, (qz - zb) / L) + 0.4, qz)
		var low := Vector3((qw + 0.5 * s) * side, -float(K["draft"]) * 0.9, qz + 1.6 * s)
		m.cyl(top, low, 0.1 * s, 0.09 * s, EmpireKit.WOOD, 8)
		m.box(Vector3(0.08, 1.2 * s, 0.55 * s), Transform3D(Basis.looking_at((low - top).normalized(), Vector3(side, 0, 0)), low - (low - top).normalized() * 0.6 * s), EmpireKit.WOOD)
	# The keel line: the empire's drive, a glowing seam along the keel.
	m.tone = EmpireKit.LAMP_BLUE
	var kd := float(K["draft"]) - 0.02
	m.box(Vector3(0.12, 0.06, L * 0.5), Transform3D(Basis.IDENTITY, Vector3(0, -kd, 0)), EmpireKit.LAMP)
	m.tone = 0.0


## What dresses the hull: its strakes (the planks' lands, proud of the skin), a heavier wale over the waterline, the frames'
## heads inside the bulwark, thwarts across a small boat, oar ports with their leather sleeves down a galley's side.
static func _planking(m: EmpireKit.Mesher, K: Dictionary, kind: String) -> void:
	var L := float(K["len"])
	var s := L / 26.0
	var N := SECTIONS
	for side: float in [-1.0, 1.0]:
		for row: Array in [[0.10, 0.10, EmpireKit.WOOD], [0.36, 0.05, EmpireKit.MAIN], [0.52, 0.05, EmpireKit.MAIN], [0.66, 0.09, EmpireKit.WOOD]]:
			var pts: Array = []
			for i in range(0, N + 1):
				var u := float(i) / N
				var y := sheer(K, u) * float(row[0])
				var w := maxf(half(K, u), 0.04) * (1.0 + 0.07 * (0.68 * float(row[0]) / 0.68 if float(row[0]) < 0.68 else float(row[0])))
				pts.append(Vector3((w + 0.01) * side, y, z_of(K, u)))
			for k in pts.size() - 1:
				var a: Vector3 = pts[k]
				var b: Vector3 = pts[k + 1]
				var h := float(row[1]) * maxf(s, 0.5)
				var t := h * 0.6
				var o := Vector3(side, 0, 0) * t
				var u3 := Vector3(0, h, 0)
				m.quad(a + o - u3, b + o - u3, b + o + u3, a + o + u3, int(row[2]), (a + b) * 0.5 - o * 40.0)
				m.quad(a + o + u3, b + o + u3, b - o + u3, a - o + u3, int(row[2]), (a + b) * 0.5 - Vector3.UP * 5.0)
				m.quad(a + o - u3, b + o - u3, b - o - u3, a - o - u3, int(row[2]), (a + b) * 0.5 + Vector3.UP * 5.0)
		# (the frames' heads: up the bulwark's inside, over its rail as belaying posts)
		var nf := 9 if kind != "fisher" else 5
		for k in nf:
			var u := lerpf(0.2, 0.8, float(k) / (nf - 1))
			var z := z_of(K, u)
			var w := half(K, u) * 1.04 - RAIL_W - 0.05
			var dy := float(K["deck"])
			var top := sheer(K, u) + 0.12
			if absf(z - float(K["gang_z"])) < 1.2:
				top = sheer(K, u) - 0.05   # (low by the gangway: stepped over)
			m.boxat(Vector3(0.1, top - dy, 0.16) * Vector3(maxf(s, 0.6), 1.0, maxf(s, 0.6)), Vector3(w * side, (dy + top) * 0.5, z), EmpireKit.WOOD)
		if int(K["oars"]) > 0:
			for k in int(K["oars"]):
				var tl := thole_line(K, side)
				var p: Vector3 = (tl[0] as Vector3).lerp(tl[1], (float(k) + 0.5) / int(K["oars"]))
				m.disc(Vector3((half(K, (p.z + L * 0.5) / L) * 1.05 + 0.03) * side, float(K["deck"]) + 0.12, p.z), Vector3(side, 0, 0), Vector3.UP, 0.17 * maxf(s, 0.7), EmpireKit.LEATHER, 10)
	if kind == "fisher":
		for z: float in [-1.9, 1.7]:
			m.boxat(Vector3(half(K, (z + L * 0.5) / L) * 2.0 - 0.2, 0.07, 0.34), Vector3(0, float(K["deck"]) + 0.36, z), EmpireKit.WOOD)


# --- The rig -------------------------------------------------------------------------------

static func _rig(m: EmpireKit.Mesher, K: Dictionary, kind: String) -> void:
	var dy := float(K["deck"])
	var mz := float(K["mast_z"])
	var mh := float(K["mast_h"])
	var s := float(K["len"]) / 26.0
	var r := 0.22 * s if kind != "fisher" else 0.09
	m.cyl(Vector3(0, dy - 0.5, mz), Vector3(0, dy + mh, mz), r, r * 0.6, EmpireKit.WOOD, 10)
	m.cyl(Vector3(0, dy + mh - 0.2, mz), Vector3(0, dy + mh + 0.35, mz), r * 1.1, r * 0.9, EmpireKit.GOLD, 10)   # (the masthead's bronze cap)
	var yw := float(K["sail_w"]) * 0.5 + 0.4
	var yy := dy + mh - 0.6
	m.cyl(Vector3(-yw, yy, mz - 0.25), Vector3(yw, yy, mz - 0.25), r * 0.45, r * 0.45, EmpireKit.WOOD, 8)
	# Stays: the forestay to the stem, the backstay to the stern, shrouds a side.
	var L := float(K["len"])
	var lw := 0.025 if kind != "fisher" else 0.015
	var head := Vector3(0, dy + mh, mz)
	m.cyl(head, Vector3(0, sheer(K, 0.03) + 0.2, -L * 0.5 + L * 0.03), lw, lw, EmpireKit.LEATHER, 4, false)
	m.cyl(head, Vector3(0, sheer(K, 0.95) + 0.2, L * 0.5 - L * 0.06), lw, lw, EmpireKit.LEATHER, 4, false)
	for side: float in [-1.0, 1.0]:
		for dz: float in [-0.6, 0.6]:
			var u := clampf((mz + dz * s + L * 0.5) / L, 0.0, 1.0)
			m.cyl(head - Vector3(0, 0.6, 0), Vector3(half(K, u) * side, sheer(K, u), mz + dz * s * 2.0), lw, lw, EmpireKit.LEATHER, 4, false)
		# (the yard's braces down to the stern quarters)
		m.cyl(Vector3(yw * side, yy, mz - 0.25), Vector3(half(K, 0.85) * side, sheer(K, 0.85), L * 0.35), lw, lw, EmpireKit.LEATHER, 4, false)


## The sail set (bellied forward under the yard, its foot sheeted aft; the emblem on its face,
## both faces) and brailed up (a roll under the yard).
static func _sail(m: EmpireKit.Mesher, furled: EmpireKit.Mesher, K: Dictionary, kind: String) -> void:
	var dy := float(K["deck"])
	var mz := float(K["mast_z"]) - 0.45
	var mh := float(K["mast_h"])
	var w := float(K["sail_w"])
	var h := float(K["sail_h"])
	var top := dy + mh - 0.7
	var zone := EmpireKit.CLOTH if kind == "ferry" else EmpireKit.LEATHER
	var NX := 4   # (a curved cage: the corners' normals bend its edges - 2026-12-11, was a 10 x 8 grid of flat faces)
	var NY := 3
	var S := func(u: float, v: float) -> Vector3:
		var x := (u - 0.5) * w * (1.0 + 0.06 * v)
		var belly := sin(PI * u) * sin(PI * minf(v * 1.1, 1.0)) * h * 0.12 + v * v * h * 0.05
		return Vector3(x, top - v * h, mz - belly)
	var Nf := func(u: float, v: float) -> Vector3:   # (the sail's normal there - facing aft, +z)
		var e := 1e-3
		var n: Vector3 = ((S.call(u + e, v) as Vector3) - S.call(u - e, v)).cross((S.call(u, v + e) as Vector3) - S.call(u, v - e))
		return (-n if n.z < 0.0 else n).normalized()
	var pts: Array = []
	for j in NY + 1:
		var row: Array = []
		for i in NX + 1:
			row.append(S.call(float(i) / NX, float(j) / NY))
		pts.append(row)
	for j in NY:
		for i in NX:
			var uv := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			var q: Array = []
			var nq: Array = []
			for c: Array in uv:
				q.append(S.call(float(c[0]) / NX, float(c[1]) / NY))
				nq.append(Nf.call(float(c[0]) / NX, float(c[1]) / NY))
			for sd: float in [1.0, -1.0]:   # (both faces, a hair apart: the sail seen from either side - each its own face's way)
				var o: Array = nq.map(func(n): return n * 0.025 * sd)
				m.quad_n(q[0] + o[0], q[1] + o[1], q[2] + o[2], q[3] + o[3], nq[0] * sd, nq[1] * sd, nq[2] * sd, nq[3] * sd, zone, 0.6 if kind == "ferry" else 0.0)
	# The emblem: on its face, where the belly's deepest.
	var em: Vector3 = S.call(0.5, 0.5)
	var er := minf(w, h) * 0.26
	m.disc(em + Vector3(0, 0, -0.08), Vector3(0, 0, -1), Vector3.UP, er, EmpireKit.ROUNDEL, 28)
	m.disc(em + Vector3(0, 0, 0.08), Vector3(0, 0, 1), Vector3.UP, er, EmpireKit.ROUNDEL, 28)
	# Brailed up: a roll along the yard.
	furled.cyl(Vector3(-w * 0.5, top - 0.15, mz + 0.1), Vector3(w * 0.5, top - 0.15, mz + 0.1), 0.32 * h / 9.0 + 0.08, 0.32 * h / 9.0 + 0.08, zone, 10)


# --- On deck -------------------------------------------------------------------------------

static func _fittings(m: EmpireKit.Mesher, lamps: EmpireKit.Mesher, K: Dictionary, kind: String, deck: Dictionary, rng: RandomNumberGenerator) -> void:
	var dy := float(K["deck"])
	var L := float(K["len"])
	var z0 := float(deck["z0"])
	var z1 := float(deck["z1"])
	var gz := float(deck["gang_z"])
	var crew: Array = deck["crew"]
	var cargo: Array = deck["cargo"]
	var seats: Array = deck["seats"]
	# The lanterns: one at the stern ornament's foot, one on the masthead, one at the bow.
	lamps.tone = EmpireKit.LAMP_OWN
	var lz := [z1 - 0.3, float(K["mast_z"]), z0 + 0.2]
	var ly := [sheer(K, 0.97) + 0.5, dy + float(K["mast_h"]) - 1.4, sheer(K, 0.05) + 0.2]
	if kind == "barge":   # (low: on its gunwales fore and aft)
		ly = [sheer(K, 0.93) - 0.05, 0.0, sheer(K, 0.08) - 0.1]
	for k in 3:
		if kind == "barge" and k == 1:
			continue
		var at := Vector3(0, float(ly[k]), float(lz[k]) + (0.0 if k != 1 else -0.35))
		m.cyl(at + Vector3(0, -0.05, 0), at + Vector3(0, 0.42, 0), 0.16, 0.12, EmpireKit.GOLD, 8)
		lamps.box(Vector3(0.2, 0.3, 0.2), Transform3D(Basis.IDENTITY, at + Vector3(0, 0.2, 0)), EmpireKit.LAMP)
	match kind:
		"merchant":
			# The cabin aft (its door forward), the hatch over the hold, cargo on deck forward of it.
			var cw := minf(deck_half(deck, z1 - 4.0), deck_half(deck, z1 - 1.6)) - 0.5
			var c0 := Vector3(-cw, dy, z1 - 4.2)
			var c1 := Vector3(cw, dy + 2.1, z1 - 1.2)
			m.box(c1 - c0, Transform3D(Basis.IDENTITY, (c0 + c1) * 0.5), EmpireKit.MAIN)
			m.box(Vector3(cw * 2.0 + 0.3, 0.14, 3.4), Transform3D(Basis.IDENTITY, Vector3(0, dy + 2.17, z1 - 2.7)), EmpireKit.WOOD)
			m.panel(Vector3(0, dy + 0.95, c0.z - 0.02), Vector3(0.45, 0, 0), Vector3(0, 0.9, 0), EmpireKit.IRON, Vector3(0, 0, -1))   # (its door)
			m.box(Vector3(cw * 2.0 + 0.02, 0.35, 0.06), Transform3D(Basis.IDENTITY, Vector3(0, dy + 1.85, c0.z - 0.01)), EmpireKit.FRIEZE)
			deck["cabin"] = [c0, c1]
			m.box(Vector3(2.6, 0.35, 3.6), Transform3D(Basis.IDENTITY, Vector3(0, dy + 0.17, -0.4)), EmpireKit.WOOD)   # (the hatch)
			for row in 3:   # (amphorae racked forward of the mast, crates by the hatch)
				for col in 4:
					var at := Vector3((col - 1.5) * 0.62, dy, float(K["mast_z"]) - 1.6 - row * 0.62)
					if absf(at.x) < deck_half(deck, at.z) - 0.5:
						_amphora(m, at, 0.85)
			for k in 6:
				var at := Vector3(-1.9 + (k % 2) * 3.8, dy, -1.6 + (k / 2) * 1.35)
				if absf(at.x) < deck_half(deck, at.z) - 0.6:
					EmpireKit.crate(m, at, Vector3(1.1, 0.8, 1.1), k % 3 == 0, rng.randf_range(-0.2, 0.2), 0.0)   # (plain: no corner posts - 2026-12-11)
					cargo.append(at + Vector3(0, 0.8, 0))
			seats.append([Vector3(-cw + 0.45, dy, z1 - 4.9), Vector3(1, 0, 0)])   # (a bench by the cabin's door: to rest)
			seats.append([Vector3(cw - 0.45, dy, z1 - 4.9), Vector3(-1, 0, 0)])
			crew.append_array([Vector3(0, dy, z1 - 0.6), Vector3(1.2, dy, float(K["mast_z"]) + 1.2), Vector3(-1.6, dy, z0 + 2.5)])
		"ferry":
			# The awning aft over the passengers' benches, a side each; the helmsman's deck behind it.
			var a0 := z1 - 11.0
			var a1 := z1 - 1.8
			var wa := deck_half(deck, (a0 + a1) * 0.5) - 0.1
			for z: float in [a0, (a0 + a1) * 0.5, a1]:
				for side: float in [-1.0, 1.0]:
					var x := minf(wa, deck_half(deck, z) - 0.05) * side
					m.cyl(Vector3(x, dy, z), Vector3(x, dy + 2.5, z), 0.07, 0.06, EmpireKit.GOLD, 6)
			for k in 8:   # (the awning's cloth: a shallow arch)
				var x0 := (float(k) / 8.0 - 0.5) * 2.0 * wa
				var x1 := (float(k + 1) / 8.0 - 0.5) * 2.0 * wa
				var y0 := dy + 2.5 + 0.45 * cos(x0 / wa * PI * 0.5)
				var y1 := dy + 2.5 + 0.45 * cos(x1 / wa * PI * 0.5)
				var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (a0 + a1) * 0.5)
				m.quad(Vector3(x0, y0, a0), Vector3(x1, y1, a0), Vector3(x1, y1, a1), Vector3(x0, y0, a1), EmpireKit.CLOTH, mid - Vector3(0, 1, 0), 0.6 if k == 0 or k == 7 else 0.0)
				m.quad(Vector3(x0, y0, a0), Vector3(x1, y1, a0), Vector3(x1, y1, a1), Vector3(x0, y0, a1), EmpireKit.CLOTH, mid + Vector3(0, 1, 0))
			var z := a0 + 0.8
			while z < a1 - 0.8:
				for side: float in [-1.0, 1.0]:
					var x := (deck_half(deck, z) - 0.42) * side
					m.box(Vector3(0.5, 0.45, 1.6), Transform3D(Basis.IDENTITY, Vector3(x, dy + 0.225, z)), EmpireKit.WOOD)
					seats.append([Vector3(x - side * 0.05, dy, z), Vector3(-side, 0, 0)])
				z += 2.2
			# The rowers' benches forward (thwarts across the waist) - its oars' crew below the deck's edge.
			var zz := z0 + 2.0
			while zz < a0 - 1.0:
				if absf(zz - gz) < 1.1:
					zz += 1.9
					continue   # (clear by the boarding steps)
				var hw := deck_half(deck, zz) - 0.05
				m.box(Vector3(hw * 2.0, 0.08, 0.35), Transform3D(Basis.IDENTITY, Vector3(0, dy + 0.42, zz)), EmpireKit.WOOD)
				for side: float in [-1.0, 1.0]:
					m.box(Vector3(0.08, 0.42, 0.08), Transform3D(Basis.IDENTITY, Vector3((hw - 0.3) * side, dy + 0.21, zz)), EmpireKit.WOOD)
				zz += 1.9
			for k in 4:   # (baggage forward of the boarding steps)
				var at := Vector3(-1.2 + (k % 2) * 2.4, dy, gz - 2.2 - (k / 2) * 1.0)
				if absf(at.x) < deck_half(deck, at.z) - 0.55:
					EmpireKit.crate(m, at, Vector3(0.8, 0.6, 0.8), k == 1, rng.randf_range(-0.3, 0.3), 0.0)
					cargo.append(at + Vector3(0, 0.6, 0))
			crew.append_array([Vector3(0, dy, z1 - 0.7), Vector3(0.9, dy, float(K["mast_z"]) + 1.0), Vector3(-0.9, dy, z0 + 3.0)])
		"fisher":
			# Nets heaped amidships, baskets of the catch, a thwart.
			for k in 5:
				var at := Vector3(rng.randf_range(-0.35, 0.35), dy + 0.15, 1.4 + rng.randf_range(-0.4, 0.4))
				m.cyl(at, at + Vector3(0, 0.25, 0), 0.6 - k * 0.07, 0.45 - k * 0.06, EmpireKit.LEATHER, 9)
			for side: float in [-1.0, 1.0]:
				var at := Vector3(0.6 * side, dy, -0.6)
				m.cyl(at, at + Vector3(0, 0.45, 0), 0.26, 0.32, EmpireKit.WOOD, 10)
			m.box(Vector3(deck_half(deck, 2.6) * 2.0, 0.08, 0.3), Transform3D(Basis.IDENTITY, Vector3(0, dy + 0.4, 2.6)), EmpireKit.WOOD)
			crew.append_array([Vector3(0, dy, 3.0), Vector3(0.3, dy, -2.2)])
		"barge":
			# The city's goods amidships: jars racked between the rowers' thwarts, bales and crates; the helmsman's bench aft.
			for zz: float in [-2.6, -0.9, 0.8, 2.5]:
				var hw := deck_half(deck, zz) - 0.05
				m.box(Vector3(hw * 2.0, 0.07, 0.3), Transform3D(Basis.IDENTITY, Vector3(0, dy + 0.36, zz)), EmpireKit.WOOD)
			for row in 2:
				for col in 3:
					var at := Vector3((col - 1.0) * 0.55, dy, -1.75 + row * 0.55)
					if absf(at.x) < deck_half(deck, at.z) - 0.4:
						_amphora(m, at, 0.72)
			for k in 4:
				var at := Vector3(-0.55 + (k % 2) * 1.1, dy, 1.4 + (k / 2) * 0.75)
				if absf(at.x) < deck_half(deck, at.z) - 0.5:
					if k % 3 == 0:
						EmpireKit.crate(m, at, Vector3(0.8, 0.6, 0.7), false, rng.randf_range(-0.2, 0.2), 0.0)
					else:
						m.cyl(at + Vector3(0, 0.3, -0.35), at + Vector3(0, 0.3, 0.35), 0.32, 0.32, EmpireKit.LEATHER, 9)   # (a bale)
					cargo.append(at + Vector3(0, 0.6, 0))
			m.box(Vector3(deck_half(deck, z1 - 1.2) * 1.6, 0.3, 0.45), Transform3D(Basis.IDENTITY, Vector3(0, dy + 0.15, z1 - 1.2)), EmpireKit.WOOD)
			crew.append_array([Vector3(0, dy, z1 - 0.9), Vector3(0, dy, z0 + 1.2)])
			# (its passengers' seats: on the fore thwart, either side, and the aft one - facing the bow)
			for at: Vector3 in [Vector3(-(deck_half(deck, -2.6) - 0.45), dy, -2.6), Vector3(deck_half(deck, -2.6) - 0.45, dy, -2.6), Vector3(0.0, dy, 2.5)]:
				seats.append([at, Vector3(0, 0, -1)])
	# The boarding steps up to the rail each side (a gangway laid over it to the pier: SeaShip).
	if kind != "fisher" and kind != "barge":
		var hw := deck_half(deck, gz)
		var rail := float(K["rail"])
		for side: float in [-1.0, 1.0]:
			for k in 3:
				var top := dy + rail * (k + 1) / 3.2
				var x0 := hw - 1.05 + k * 0.35
				m.box(Vector3(0.35, top - dy, 0.9), Transform3D(Basis.IDENTITY, Vector3((x0 + 0.175) * side, (dy + top) * 0.5, gz)), EmpireKit.WOOD)
		deck["steps_x"] = hw - 1.05
	deck["rail_x"] = deck_half(deck, gz) + RAIL_W + 0.06


static func _amphora(m: EmpireKit.Mesher, at: Vector3, h: float) -> void:
	var prof := [[0.0, 0.03], [0.45, 0.24], [0.82, 0.08], [1.0, 0.1]]   # (foot, belly, neck, lip - the curved edges between)
	if m.has_method("_arcs"):   # (a cage: one smooth lathe - its bands share their rings)
		_tube(m, prof.map(func(q): return at + Vector3(0, float(q[0]) * h, 0)), prof.map(func(q): return float(q[1]) * h),
			[EmpireKit.LEATHER, EmpireKit.LEATHER, EmpireKit.ACCENT])
		return
	for k in prof.size() - 1:
		m.cyl(at + Vector3(0, float(prof[k][0]) * h, 0), at + Vector3(0, float(prof[k + 1][0]) * h, 0), float(prof[k][1]) * h, float(prof[k + 1][1]) * h, EmpireKit.LEATHER if k < 2 else EmpireKit.ACCENT, 9, k == prof.size() - 2)   # (stoppered: a cargo's)


## A side's oars (`side` -1 port, 1 starboard): looms out over the gunwale through their tholes,
## their blades down in the water - each pivoting on its thole (SeaShip swings them: the
## whole bank about the line of the tholes).
static func _oars(m: EmpireKit.Mesher, K: Dictionary, side: float) -> void:
	var n := int(K["oars"])
	var L := float(K["len"])
	var s := L / 30.0
	for k in n:
		var z := -L * 0.32 + k * (L * 0.5 / maxf(n - 1, 1))
		var u := (z + L * 0.5) / L
		var thole := Vector3((half(K, u) + 0.05) * side, sheer(K, u) - 0.25, z)
		var blade := thole + Vector3(3.6 * s * side, -sheer(K, u) - 0.5, 0.4)
		var inb := thole - (blade - thole).normalized() * 1.2
		m.cyl(inb, blade, 0.05, 0.045, EmpireKit.WOOD, 6)
		var dir := (blade - thole).normalized()
		m.box(Vector3(0.05, 0.22, 0.95), Transform3D(Basis.looking_at(dir, Vector3(0, 0, 1)), blade - dir * 0.4), EmpireKit.WOOD)


## The line of a side's tholes (the oars' pivot): a point on it and its direction (ship-local).
static func thole_line(K: Dictionary, side: float) -> Array:
	return [Vector3((half(K, 0.5) + 0.05) * side, sheer(K, 0.5) - 0.25, 0.0), Vector3(0, 0, 1)]
