extends RefCounted
## The river barges' look (river_boats.gd sails them, river_barge.gd is the node): a hover barge - no oars, no keel in
## the water: a long, low armoured hull riding HOVER m over the water on six hover pads (their faces lit an engine's
## blue, a soft cone of light down to the water and a ripple ring on it), pushed by two thruster pods at its stern
## quarters (blue throats, a plume of light astern). Its deck: a steel floor with grip bars, a rail along each side
## with a gate amidships (walked straight on and off at a stop), passengers' benches (two places each, facing the bow),
## the cargo bay at the bow (crates of the city's goods), the helm console at the stern (the helmsman stands at it), a
## lamp mast over it, running lights, the empire's roundel on the flanks - in EmpireKit's zones, the empire's material.
## Barge-local: x to starboard, y up (0 the water's surface under it), -z the bow. Plain data: a worker builds it.
## No class name (the live-code rule): load("res://scripts/world/looks/hover_barge_look.gd").
## Edited live in Morpheas (Talos): this file is the "River barges" entry's source.
##   build(seed, {empire, part})  # part "barge" (default): {hull, glow, deck}; "stop": {post, glow, lamp_at} (a stop's sign)
## Its sizes are the canals' (TownPlaces.HEADROOM, TownCanal's width, tests/test_canal_ground.gd): change them together.

const LEN := 11.0              # m: bow to stern
const BEAM := 2.8              # m: the hull at its widest
const HOVER := 0.7             # m: the hull's underside over the water, cruising
const HULL_H := 0.45           # m: its underside to its deck
const DECK_Y := HOVER + HULL_H # m: the deck over the water, cruising (1.15) - at a stop it rises or sinks level with the landing
const DECK_MIN := 0.85         # m: the lowest its deck sinks to (a landing that low)
const DECK_MAX := 2.0          # ...the highest it rises to (a harbour's quay: 1.9)
const RAIL := 0.95             # m: the rail over the deck
const RAIL_IN := 0.16          # m: the rail's posts in from the hull's side (the deck inside them)
const GATE := 1.0              # m: half the gate amidships in each rail (open: walked through)
const TALL := 1.4              # m over the deck: its tallest fixed part (the lamp mast) - 2.55 over the water
const HEAD := 3.0              # m over the water: the head of someone standing on its deck (cruising)
const HELM_Z := 4.55           # where the helmsman stands (facing the bow; his console before him)
const BENCHES := [-2.6, 1.55, 2.75]   # z of the passengers' benches (two places each, facing the bow)
const SEAT_X := 0.62           # m: a place's x either side of the middle
const BENCH_H := 0.46          # m: a bench's seat over the deck (the androids' "sit")
const CARGO := [Vector3(-0.5, 0, -3.75), Vector3(0.5, 0, -3.75), Vector3(0.0, 0, -3.0)]
const PADS := [Vector2(-0.85, -3.4), Vector2(0.85, -3.4), Vector2(-0.95, 0.0), Vector2(0.95, 0.0), Vector2(-0.95, 3.4), Vector2(0.95, 3.4)]
const PAD_R := 0.3
const POD_X := 1.28            # the thruster pods: their axis's x, y, from z .. to z
const POD_Y := 0.98
const POD_Z := [3.6, 5.85]
const POD_R := 0.27
const GLOW := Color(0.4, 0.72, 1.0)
## (ECurves - props_ec.gd: off until approved) Its ECM's layers: one body (nothing on it moves), the glow (its light's
## shapes - additive, design §13).
const PEC := "res://scripts/world/models/props_ec.gd"
const LAYERS := [["body", "Barge"], ["glow", "Glow"]]


static func build(seed := 0, params := {}) -> Dictionary:
	if str(params.get("part", "barge")) == "stop":
		return _stop()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m: EmpireKit.Mesher = load(PEC).mesher()
	var deck := _hull(m)
	_fittings(m, deck, rng)
	deck["kind"] = "hover_barge"
	deck["len"] = LEN
	deck["beam"] = BEAM
	deck["draft"] = 0.0
	deck["hover"] = HOVER
	deck["deck_y"] = DECK_Y
	deck["pads"] = PADS
	var fx: Array = []
	var out := {"hull": m.arrays(), "glow": _glow(fx), "deck": deck}
	if load(PEC).is_rec(m):
		out["model"] = load(PEC).model("hover_barge", [["body", "Barge", m], ["glow", "Glow", fx]])
	return out


## The hull's half width at `z` (its widest amidships, narrowing to a raked bow and a squared stern).
static func half(z: float) -> float:
	var u := clampf((z + LEN * 0.5) / LEN, 0.0, 1.0)
	var bow := clampf(u / 0.3, 0.0, 1.0)
	var stern := clampf((1.0 - u) / 0.06, 0.0, 1.0)
	return BEAM * 0.5 * (0.3 + 0.7 * sqrt(bow)) * (0.82 + 0.18 * stern)


## The hull (a chamfered loft bow to stern, its bow raked up, its belly the pads' plate), the deck's floor: the deck's
## numbers {y, rail, z0, z1, half [[z, half width inside the rails]...], seats, crew, helm, cargo, cabin, gates}.
static func _hull(m: EmpireKit.Mesher) -> Dictionary:
	var secs: Array = []
	var n := 14
	for i in n + 1:
		var u := float(i) / n
		var z := -LEN * 0.5 + u * LEN
		var rake := pow(clampf(1.0 - u / 0.22, 0.0, 1.0), 2.0)   # (the bow's underside swept up)
		secs.append([z, half(z), DECK_Y + 0.08 + rake * 0.12, HOVER + rake * 0.35, 0.16])
	var zone := func(seg: int, f: int) -> int:
		if f == 4:
			return EmpireKit.IRON                       # (its belly)
		if f == 3 or f == 5:
			return EmpireKit.STEEL                      # (the chines over the pads)
		if (f == 2 or f == 6) and seg >= 1 and seg <= n - 2:
			return EmpireKit.ACCENT if seg % 5 == 2 else EmpireKit.MAIN
		return EmpireKit.MAIN
	m.loft(secs, zone)
	# A stripe along each flank (the accent), the roundel at the bow.
	for sx: float in [-1.0, 1.0]:
		m.boxat(Vector3(0.03, 0.07, LEN * 0.78), Vector3(sx * (half(0.0) + 0.005), DECK_Y - 0.2, 0.3), EmpireKit.ACCENT)
		var ez := -LEN * 0.5 + 1.7
		m.disc(Vector3(sx * (half(ez) + 0.02), DECK_Y - 0.17, ez), Vector3(sx, 0, -0.25).normalized(), Vector3.UP, 0.19, EmpireKit.ROUNDEL, 24)
	# The deck's floor: steel, grip bars across, hazard bands at the gates.
	var z0 := -LEN * 0.5 + 0.9
	var z1 := LEN * 0.5 - 0.35
	var tab: Array = []
	var steps := 24
	for i in steps + 1:
		var z := lerpf(z0, z1, float(i) / steps)
		tab.append([z, maxf(half(z) - RAIL_IN - 0.06, 0.2)])
	for i in steps:
		var za: float = tab[i][0]
		var zb: float = tab[i + 1][0]
		var wa: float = tab[i][1] + 0.05
		var wb: float = tab[i + 1][1] + 0.05
		m.quad(Vector3(-wa, DECK_Y + 0.005, za), Vector3(wa, DECK_Y + 0.005, za), Vector3(wb, DECK_Y + 0.005, zb), Vector3(-wb, DECK_Y + 0.005, zb), EmpireKit.STEEL, Vector3(0, DECK_Y - 1.0, (za + zb) * 0.5))
	var z := z0 + 0.6
	while z < z1 - 0.4:
		m.boxat(Vector3(maxf(half(z) - 0.5, 0.2) * 2.0, 0.015, 0.05), Vector3(0, DECK_Y + 0.012, z), EmpireKit.IRON)
		z += 0.55
	for sx: float in [-1.0, 1.0]:
		for gz: float in [-GATE, GATE]:
			m.boxat(Vector3(0.5, 0.018, 0.1), Vector3(sx * (half(gz) - 0.42), DECK_Y + 0.014, gz), EmpireKit.HAZARD)
	return {"y": DECK_Y, "rail": RAIL, "z0": z0, "z1": z1, "half": tab, "gang_z": 0.0, "seats": [], "crew": [], "helm": {}, "cargo": [],
		"cabin": [], "gates": [-GATE, GATE]}


## Its rails (a gate amidships each side), the benches, the cargo bay, the helm console, the lamp mast, the hover
## pads under it, the thruster pods.
static func _fittings(m: EmpireKit.Mesher, deck: Dictionary, rng: RandomNumberGenerator) -> void:
	var dy := DECK_Y
	var z0: float = deck["z0"]
	var z1: float = deck["z1"]
	# The rails: posts and a top tube; open between -GATE and GATE (the gates), a hazard-striped post at each.
	for sx: float in [-1.0, 1.0]:
		for run: Array in [[z0 + 0.2, -GATE], [GATE, z1 - 0.05]]:
			var a: float = run[0]
			var b: float = run[1]
			var k := maxi(2, int((b - a) / 1.1) + 1)
			var prev := Vector3.INF
			for i in k:
				var pz := lerpf(a, b, float(i) / (k - 1))
				var px := sx * (half(pz) - RAIL_IN)
				var top := Vector3(px, dy + RAIL, pz)
				var end := i == 0 and a == GATE or i == k - 1 and b == -GATE
				m.cyl(Vector3(px, dy, pz), top, 0.035, 0.03, EmpireKit.HAZARD if end else EmpireKit.STEEL, 8)
				if prev != Vector3.INF:
					m.cyl(prev, top, 0.03, 0.03, EmpireKit.STEEL, 8, false)
					m.cyl(prev - Vector3(0, RAIL * 0.5, 0), top - Vector3(0, RAIL * 0.5, 0), 0.018, 0.018, EmpireKit.STEEL, 6, false)
				prev = top
	# A low bulwark round the bow, the rails' foot.
	m.loft([[z0 - 0.5, 0.35, dy + 0.35, dy, 0.05], [z0 + 0.1, half(z0) - 0.12, dy + 0.3, dy, 0.05]], func(_s: int, _f: int) -> int: return EmpireKit.MAIN)
	# The benches: across the deck, two places each (an aisle between), facing the bow.
	var seats: Array = deck["seats"]
	for bz: float in BENCHES:
		for sx: float in [-1.0, 1.0]:
			var cx := sx * SEAT_X
			m.boxat(Vector3(0.78, 0.07, 0.48), Vector3(cx, dy + BENCH_H - 0.035, bz + 0.05), EmpireKit.LEATHER)
			m.boxat(Vector3(0.8, 0.05, 0.5), Vector3(cx, dy + BENCH_H - 0.095, bz + 0.05), EmpireKit.STEEL)
			m.box(Vector3(0.78, 0.5, 0.06), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(cx, dy + BENCH_H + 0.26, bz + 0.32)), EmpireKit.LEATHER)
			m.cyl(Vector3(cx, dy, bz + 0.05), Vector3(cx, dy + BENCH_H - 0.12, bz + 0.05), 0.06, 0.05, EmpireKit.IRON, 8)
			seats.append([Vector3(cx, dy, bz - 0.1), Vector3(0, 0, -1)])
	# The cargo bay at the bow: crates of the city's goods, lashed down on a pallet.
	var cargo: Array = deck["cargo"]
	m.boxat(Vector3(1.7, 0.06, 1.7), Vector3(0, dy + 0.03, -3.45), EmpireKit.IRON)
	for i in CARGO.size():
		var at: Vector3 = CARGO[i] + Vector3(0, dy + 0.06, 0)
		var sz := Vector3(0.75, 0.55 if i < 2 else 0.45, 0.6)
		EmpireKit.crate(m, at, sz, i == 2, rng.randf_range(-0.08, 0.08))
		cargo.append(at + Vector3(0, sz.y, 0))
	# The helm console: a pedestal at the stern, its top lying back to the helmsman, its screens lit; a lip of light.
	var hz := HELM_Z
	var cz := hz - 0.5
	m.boxat(Vector3(0.9, 0.86, 0.34), Vector3(0, dy + 0.43, cz), EmpireKit.MAIN)
	var tilt := Basis(Vector3.RIGHT, 0.5)
	m.box(Vector3(0.98, 0.06, 0.5), Transform3D(tilt, Vector3(0, dy + 0.94, cz + 0.04)), EmpireKit.IRON)
	for k in 3:
		var f := float(k - 1)
		var sb := Basis(Vector3.UP, -0.25 * f) * tilt
		m.panel(Vector3(f * 0.3, dy + 0.975, cz + 0.04), sb * Vector3(0.12, 0, 0), sb * Vector3(0, 0, 0.16), EmpireKit.SCREEN, sb * Vector3.UP)
	m.tone = EmpireKit.LAMP_BLUE
	m.boxat(Vector3(0.84, 0.025, 0.03), Vector3(0, dy + 0.88, cz + 0.2), EmpireKit.LAMP)
	m.tone = 0.0
	deck["helm"] = {"at": Vector3(0, dy, hz), "face": Vector3(0, 0, -1)}
	(deck["crew"] as Array).append_array([Vector3(0, dy, hz), Vector3(0.0, dy, z0 + 0.55)])
	# The lamp mast over the stern: its lamp the empire's, a beacon at the top (white); running lights fore.
	var mz := z1 - 0.25
	m.cyl(Vector3(0, dy, mz), Vector3(0, dy + TALL - 0.16, mz), 0.05, 0.035, EmpireKit.STEEL, 8)
	m.tone = EmpireKit.LAMP_OWN
	m.boxat(Vector3(0.16, 0.16, 0.16), Vector3(0, dy + TALL - 0.08, mz), EmpireKit.LAMP)
	m.tone = EmpireKit.LAMP_RED
	m.boxat(Vector3(0.05, 0.06, 0.12), Vector3(-half(z0) + 0.04, dy + 0.3, z0 - 0.2), EmpireKit.LAMP)
	m.tone = EmpireKit.LAMP_GREEN
	m.boxat(Vector3(0.05, 0.06, 0.12), Vector3(half(z0) - 0.04, dy + 0.3, z0 - 0.2), EmpireKit.LAMP)
	m.tone = 0.0
	# The hover pads: a housing under the hull each, its face lit down.
	for p: Vector2 in PADS:
		var c := Vector3(p.x, HOVER, p.y)
		m.cyl(c + Vector3(0, 0.02, 0), c + Vector3(0, 0.14, 0), PAD_R + 0.08, PAD_R + 0.11, EmpireKit.IRON, 16)
		m.cyl(c + Vector3(0, -0.02, 0), c + Vector3(0, 0.03, 0), PAD_R + 0.06, PAD_R + 0.06, EmpireKit.STEEL, 16, false)
		m.tone = EmpireKit.LAMP_BLUE
		m.disc(c + Vector3(0, -0.022, 0), Vector3.DOWN, Vector3.FORWARD, PAD_R, EmpireKit.LAMP, 16)
		m.tone = 0.0
	# The thruster pods at the stern quarters: a nacelle each on a pylon, a blue throat, a grille.
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * POD_X, POD_Y, float(POD_Z[0]))
		var b := Vector3(sx * POD_X, POD_Y, float(POD_Z[1]))
		m.cyl(a - Vector3(0, 0, 0.25), a, POD_R * 0.45, POD_R, EmpireKit.MAIN, 14)
		m.cyl(a, b, POD_R, POD_R * 0.9, EmpireKit.MAIN, 14, false)
		m.cyl(b - Vector3(0, 0, 0.5), b - Vector3(0, 0, 0.35), POD_R + 0.02, POD_R + 0.02, EmpireKit.ACCENT, 14, false)
		m.cyl(b, b + Vector3(0, 0, 0.06), POD_R * 0.9, POD_R * 0.75, EmpireKit.IRON, 14, false)
		m.tone = EmpireKit.LAMP_BLUE
		m.disc(b + Vector3(0, 0, 0.03), Vector3.BACK, Vector3.UP, POD_R * 0.62, EmpireKit.LAMP, 16)
		m.tone = 0.0
		m.boxat(Vector3(0.12, 0.1, 1.2), Vector3(sx * (POD_X - POD_R * 0.7), POD_Y + 0.08, (a.z + b.z) * 0.5 - 0.3), EmpireKit.STEEL)   # (its pylon to the hull)


## The light under it and astern (vertex colours: bright at the root, nothing at the tip; river_barge.gd's additive
## material): a cone from each pad down to the water, a ripple ring on the water under it, a plume out of each pod.
## (props_ec on: its shapes ECurve quads - props_ec.fx_*, the recorder put in `fx`.)
static func _glow(fx := []) -> Array:
	var q: Variant = load(PEC).fx() if load(PEC).use_ec() else null
	if q != null:
		fx.append(q)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clear := Color(0, 0, 0, 0)
	var cone := func(a: Vector3, b: Vector3, ra: float, rb: float, ca: Color) -> void:
		if q != null:
			load(PEC).fx_cone(q, a, b, ra, rb, ca, 14)
			return
		var ax := (b - a).normalized()
		var side := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := ax.cross(side)
		var seg := 14
		for i in seg:
			var d0 := side * cos(TAU * i / seg) + up * sin(TAU * i / seg)
			var d1 := side * cos(TAU * (i + 1) / seg) + up * sin(TAU * (i + 1) / seg)
			for v: Array in [[a + d0 * ra, ca], [b + d0 * rb, clear], [a + d1 * ra, ca], [a + d1 * ra, ca], [b + d0 * rb, clear], [b + d1 * rb, clear]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	var ring := func(c: Vector3, r0: float, r1: float, col: Color) -> void:
		if q != null:
			load(PEC).fx_ring(q, c, r0, r1, col, 20)
			return
		var seg := 20
		for i in seg:
			var d0 := Vector3(cos(TAU * i / seg), 0, sin(TAU * i / seg))
			var d1 := Vector3(cos(TAU * (i + 1) / seg), 0, sin(TAU * (i + 1) / seg))
			var rm := (r0 + r1) * 0.5
			for v: Array in [[c + d0 * r0, clear], [c + d0 * rm, col], [c + d1 * r0, clear], [c + d1 * r0, clear], [c + d0 * rm, col], [c + d1 * rm, col],
					[c + d0 * rm, col], [c + d0 * r1, clear], [c + d1 * rm, col], [c + d1 * rm, col], [c + d0 * r1, clear], [c + d1 * r1, clear]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	for p: Vector2 in PADS:
		var c := Vector3(p.x, HOVER - 0.03, p.y)
		cone.call(c, Vector3(p.x, 0.02, p.y), PAD_R * 0.95, PAD_R * 1.7, Color(GLOW.r * 0.8, GLOW.g * 0.8, GLOW.b, 0.8))
		cone.call(c, c + Vector3(0, -HOVER * 0.5, 0), PAD_R * 0.6, PAD_R * 0.25, Color(0.75, 0.9, 1.0, 1.0))
		ring.call(Vector3(p.x, 0.03, p.y), PAD_R * 0.6, PAD_R * 2.6, Color(GLOW.r * 0.5, GLOW.g * 0.55, GLOW.b * 0.6, 0.6))
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * POD_X, POD_Y, float(POD_Z[1]) + 0.06)
		cone.call(a, a + Vector3(0, 0, 1.6), POD_R * 0.6, POD_R * 0.12, Color(GLOW.r, GLOW.g, GLOW.b, 0.95))
		ring.call(Vector3(sx * POD_X, 0.03, float(POD_Z[1]) + 1.2), 0.2, 1.1, Color(0.25, 0.4, 0.55, 0.45))   # (its wash on the water)
	if q != null:
		return load(PEC).fx_arrays(q)
	return st.commit_to_arrays()


## A stop's sign (on the quay by the landing): a post, a lamp at its head, a plate with the empire's roundel - its
## lamp a glow of its own (`glow`: lit brighter while a barge is in), `lamp_at` its middle. Its foot at the origin.
static func _stop() -> Dictionary:
	var m: EmpireKit.Mesher = load(PEC).mesher()
	m.cyl(Vector3(0, 0, 0), Vector3(0, 0.12, 0), 0.2, 0.17, EmpireKit.IRON, 12)
	m.cyl(Vector3(0, 0.12, 0), Vector3(0, 2.6, 0), 0.07, 0.055, EmpireKit.MAIN, 10)
	m.boxat(Vector3(0.6, 0.6, 0.05), Vector3(0, 2.0, 0), EmpireKit.MAIN)
	for sz: float in [-1.0, 1.0]:
		m.disc(Vector3(0, 2.0, sz * 0.03), Vector3(0, 0, sz), Vector3.UP, 0.23, EmpireKit.ROUNDEL, 24)
	m.boxat(Vector3(0.64, 0.04, 0.07), Vector3(0, 2.32, 0), EmpireKit.ACCENT)
	m.cyl(Vector3(0, 2.6, 0), Vector3(0, 2.66, 0), 0.13, 0.13, EmpireKit.STEEL, 12)
	m.tone = EmpireKit.LAMP_OWN
	m.cyl(Vector3(0, 2.66, 0), Vector3(0, 2.92, 0), 0.1, 0.09, EmpireKit.LAMP, 12)
	m.tone = 0.0
	m.cyl(Vector3(0, 2.92, 0), Vector3(0, 2.98, 0), 0.14, 0.05, EmpireKit.STEEL, 12)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(0, 2.79, 0)
	var hq: Variant = load(PEC).fx() if load(PEC).is_rec(m) else null   # (the cages': the halo's three discs as quads)
	if hq != null:
		for uv: Array in [[Vector3.RIGHT, Vector3.UP], [Vector3.BACK, Vector3.UP], [Vector3.RIGHT, Vector3.BACK]]:
			load(PEC).fx_disc(hq, c, uv[0], uv[1], 0.6, Color(1.0, 0.8, 0.45, 0.7), 16)
	for i in (0 if hq != null else 16):   # (a halo round the lamp: a flat disc facing every way - three crossed)
		for ax: int in 3:
			var a0 := TAU * i / 16
			var a1 := TAU * (i + 1) / 16
			var r := 0.6
			var p0 := Vector3(cos(a0), sin(a0), 0) * r if ax == 0 else (Vector3(0, sin(a0), cos(a0)) * r if ax == 1 else Vector3(cos(a0), 0, sin(a0)) * r)
			var p1 := Vector3(cos(a1), sin(a1), 0) * r if ax == 0 else (Vector3(0, sin(a1), cos(a1)) * r if ax == 1 else Vector3(cos(a1), 0, sin(a1)) * r)
			st.set_color(Color(1.0, 0.8, 0.45, 0.7))
			st.add_vertex(c)
			st.set_color(Color(0, 0, 0, 0))
			st.add_vertex(c + p0)
			st.set_color(Color(0, 0, 0, 0))
			st.add_vertex(c + p1)
	var out := {"post": m.arrays(), "glow": load(PEC).fx_arrays(hq) if hq != null else st.commit_to_arrays(), "lamp_at": c}
	if load(PEC).is_rec(m):
		out["model"] = load(PEC).model("barge_stop", [["body", "Stop", m], ["glow", "Halo", hq]])
	return out
