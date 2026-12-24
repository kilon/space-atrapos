extends RefCounted
## The sea's hover vessels (CosmosSea sails them: SeaTraffic's timetable, SeaShip the node) - the hover barge's
## design language (hover_barge_look.gd) at every size: no sails, no oars, no keel in the water - an armoured hull
## riding its HOVER over the waves on hover pads (their faces lit an engine's blue, a cone of light down to the water,
## a ripple ring on it), pushed by thruster pods astern (blue throats, plumes of light). Each kind its role at a glance:
##   fisher   - a hover skiff: small and quick, an open deck, a helm console aft, its net drum and fish boxes;
##   merchant - a hover freighter: a long cargo deck of containers forward, the bridge tower aft (lit windows, its
##              wing), eight pads, four pods;
##   ferry    - a hover ferry: the passengers' saloon amidships (a band of lit windows), its roof the upper deck (a
##              rail round it, benches), the bridge at its front, benches on the foredeck, four pods.
## A rail along each side (its gap at the gangway, the boarding steps up to it), running lights, the lamp mast, the
## empire's roundel on the bow and its accent's stripe - EmpireKit's zones, the empire's material.
## Ship-local: x to starboard, y up (0 the water's surface under it), -z the bow. Plain data: a worker builds it.
## No class name (the live-code rule): load("res://scripts/world/looks/hover_ship_look.gd").
## Edited live in Morpheas (Talos): this file is the "Hover ships" entry's source.
##   build(seed, {kind, empire})   # {hull, glow, lamps, sail, furled, oars [], deck} (SeaShip's meshes; sail, furled empty)

## Each kind's numbers: length, beam, the hull's underside over the water (cruising), its depth to the deck, the rail,
## its pads (x, z as shares of the half beam and the length), thruster pods (x share, y, z0 .. z1 as shares, radius),
## the gangway's place (z share), the bow's share of the length (narrowing).
const KINDS := {
	"fisher": {"len": 9.0, "beam": 3.2, "hover": 0.8, "hull_h": 0.55, "rail": 0.85, "bow": 0.32, "gang": 0.05,
		"pads": [[-0.55, -0.28], [0.55, -0.28], [-0.62, 0.3], [0.62, 0.3]], "pad_r": 0.34,
		"pods": [[0.82, 1.05, 0.33, 0.5, 0.3]], "title": "hover skiff"},
	"merchant": {"len": 28.0, "beam": 8.0, "hover": 1.1, "hull_h": 1.0, "rail": 1.0, "bow": 0.22, "gang": 0.1,
		"pads": [[-0.6, -0.34], [0.6, -0.34], [-0.7, -0.12], [0.7, -0.12], [-0.7, 0.1], [0.7, 0.1], [-0.7, 0.32], [0.7, 0.32]], "pad_r": 0.62,
		"pods": [[0.8, 1.7, 0.36, 0.51, 0.62], [0.42, 1.3, 0.4, 0.52, 0.5]], "title": "hover freighter"},
	"ferry": {"len": 32.0, "beam": 7.0, "hover": 1.0, "hull_h": 0.8, "rail": 1.0, "bow": 0.25, "gang": 0.08,
		"pads": [[-0.6, -0.33], [0.6, -0.33], [-0.7, -0.1], [0.7, -0.1], [-0.7, 0.12], [0.7, 0.12], [-0.7, 0.34], [0.7, 0.34]], "pad_r": 0.56,
		"pods": [[0.8, 1.55, 0.37, 0.52, 0.56], [0.4, 1.2, 0.41, 0.52, 0.44]], "title": "hover ferry"},
}
const DRESS := "res://scripts/world/looks/hover_dress.gd"
const RAIL_IN := 0.2           # m: the rail's posts in from the hull's side
const GAP := 0.7               # m: half the rail's gap at the gangway
const GLOW := Color(0.4, 0.72, 1.0)


static func build(seed := 0, params := {}) -> Dictionary:
	var kind := str(params.get("kind", "merchant"))
	if not KINDS.has(kind):
		kind = "merchant"
	var K: Dictionary = KINDS[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m := _mesher()
	var lamps := _mesher()
	var deck := _hull(m, K, kind)
	_rails(m, K, deck)
	match kind:
		"fisher": _skiff(m, K, deck, rng)
		"ferry": _ferry(m, K, deck, rng)
		_: _freighter(m, K, deck, rng)
	_lights(m, lamps, K, deck, kind)
	_pads_and_pods(m, K)
	deck["kind"] = kind
	deck["len"] = float(K["len"])
	deck["beam"] = float(K["beam"])
	deck["draft"] = 0.0
	deck["hover"] = float(K["hover"])
	deck["title"] = str(K["title"])
	var empty := EmpireKit.Mesher.new()
	return {"hull": m.arrays(), "glow": _glow(K), "lamps": lamps.arrays(), "sail": empty.arrays(), "furled": empty.arrays(), "oars": [], "deck": deck}


## A mesher: a spline-cage recorder (ShipKit.ec_rec) - the same arrays out, made of quad cages.
static func _mesher() -> EmpireKit.Mesher:
	return ShipKit.ec_rec()


static func deck_y(K: Dictionary) -> float:
	return float(K["hover"]) + float(K["hull_h"])


## The hull's half width at `z` (its widest amidships, narrowing to a raked bow, a squared stern).
static func half(K: Dictionary, z: float) -> float:
	var L := float(K["len"])
	var u := clampf((z + L * 0.5) / L, 0.0, 1.0)
	var bow := clampf(u / float(K["bow"]), 0.0, 1.0)
	var stern := clampf((1.0 - u) / 0.05, 0.0, 1.0)
	return float(K["beam"]) * 0.5 * (0.25 + 0.75 * sqrt(bow)) * (0.85 + 0.15 * stern)


## The hull (a chamfered loft, its bow's underside swept up, its belly the pads' plate), the deck's floor - the deck's
## numbers (SeaShip's: y, rail, z0, z1, half, gang_z, seats, crew, cargo, cabin).
static func _hull(m: EmpireKit.Mesher, K: Dictionary, kind := "") -> Dictionary:
	var L := float(K["len"])
	var dy := deck_y(K)
	var hv := float(K["hover"])
	var secs: Array = []
	var n := 18
	for i in n + 1:
		var u := float(i) / n
		var z := -L * 0.5 + u * L
		var rake := pow(clampf(1.0 - u / 0.2, 0.0, 1.0), 2.0)
		secs.append([z, half(K, z), dy - 0.02 + pow(clampf(1.0 - u / 0.09, 0.0, 1.0), 2.0) * L * 0.012,   # (under the deck's floor: its planks are what's walked on)
			 hv + rake * float(K["hull_h"]) * 0.7, 0.05 * L / 9.0 + 0.1])
	var zone := func(seg: int, f: int) -> int:
		if f == 4:
			return EmpireKit.IRON
		if f == 3 or f == 5:
			return EmpireKit.STEEL
		if (f == 2 or f == 6) and seg >= 1 and seg <= n - 2:
			return EmpireKit.ACCENT if seg % 6 == 3 else EmpireKit.MAIN
		return EmpireKit.MAIN
	m.loft(secs, zone)
	for sx: float in [-1.0, 1.0]:
		var ez := -L * 0.5 + L * 0.16
		m.disc(Vector3(sx * (half(K, ez) + 0.03), dy - float(K["hull_h"]) * 0.35, ez), Vector3(sx, 0, -0.25).normalized(), Vector3.UP, 0.18 * L / 9.0 + 0.1, EmpireKit.ROUNDEL, 24)
	load(DRESS).hull(m, func(z: float) -> float: return half(K, z), L, dy, float(K["hull_h"]), 1.0 if L < 12.0 else 1.9, true, 4 if L < 12.0 else 8, 1.5)
	var hb := float(K["beam"]) * 0.5
	load(DRESS).bulwark(m, func(z: float) -> float: return half(K, z), L, dy, 0.62 if L < 12.0 else 1.25, 1.0 if L < 12.0 else 1.7)
	load(DRESS).floats(m, absf(float(K["pads"][2][0])) * hb, float(K["pad_r"]) * 1.25, hv, float(K["hull_h"]) * 0.55, L)
	var z0 := -L * 0.5 + L * 0.08
	var z1 := L * 0.5 - 0.4
	var tab: Array = []
	var steps := 28
	for i in steps + 1:
		var z := lerpf(z0, z1, float(i) / steps)
		tab.append([z, maxf(half(K, z) - RAIL_IN - 0.08, 0.25)])
	for i in steps:
		var za: float = tab[i][0]
		var zb: float = tab[i + 1][0]
		var wa: float = tab[i][1] + 0.07
		var wb: float = tab[i + 1][1] + 0.07
		m.quad(Vector3(-wa, dy + 0.005, za), Vector3(wa, dy + 0.005, za), Vector3(wb, dy + 0.005, zb), Vector3(-wb, dy + 0.005, zb), EmpireKit.STEEL if kind == "merchant" else EmpireKit.WOOD, Vector3(0, dy - 1.0, (za + zb) * 0.5))
	var z := z0 + 0.6
	while z < z1 - 0.4:
		m.boxat(Vector3(maxf(half(K, z) - 0.6, 0.2) * 2.0, 0.015, 0.05), Vector3(0, dy + 0.012, z), EmpireKit.IRON)
		z += 0.6
	return {"y": dy, "rail": float(K["rail"]), "z0": z0, "z1": z1, "half": tab, "gang_z": L * float(K["gang"]), "seats": [], "crew": [], "cargo": [], "cabin": []}


static func _dhalf(deck: Dictionary, z: float) -> float:
	var tab: Array = deck["half"]
	for k in tab.size() - 1:
		if z <= float(tab[k + 1][0]):
			return lerpf(float(tab[k][1]), float(tab[k + 1][1]), clampf((z - float(tab[k][0])) / maxf(float(tab[k + 1][0]) - float(tab[k][0]), 1e-4), 0.0, 1.0))
	return float(tab[tab.size() - 1][1])


## A rail along each side (posts and two tubes; a gap at the gangway, a hazard-striped post each side of it), a low
## bulwark round the bow; the boarding steps up to the gap (SeaShip lays its gangway over them to the pier).
static func _rails(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary) -> void:
	var dy := float(deck["y"])
	var rail := float(K["rail"])
	var z0: float = deck["z0"]
	var z1: float = deck["z1"]
	var gz: float = deck["gang_z"]
	var big := float(K["len"]) > 12.0
	for sx: float in [-1.0, 1.0]:
		for run: Array in ([[z0 + 0.2, gz - GAP], [gz + GAP, z1 - 0.05]] if big else [[z0 + 0.2, z1 - 0.05]]):
			var a: float = run[0]
			var b: float = run[1]
			var k := maxi(2, int((b - a) / 1.3) + 1)
			var prev := Vector3.INF
			for i in k:
				var pz := lerpf(a, b, float(i) / (k - 1))
				var px := sx * (half(K, pz) - RAIL_IN)
				var top := Vector3(px, dy + rail, pz)
				var end := big and (i == 0 and a == gz + GAP or i == k - 1 and b == gz - GAP)
				m.cyl(Vector3(px, dy, pz), top, 0.04, 0.035, EmpireKit.HAZARD if end else EmpireKit.STEEL, 8)
				if prev != Vector3.INF:
					m.cyl(prev, top, 0.035, 0.035, EmpireKit.STEEL, 8, false)
					m.cyl(prev - Vector3(0, rail * 0.5, 0), top - Vector3(0, rail * 0.5, 0), 0.02, 0.02, EmpireKit.STEEL, 6, false)
				prev = top
	m.loft([[z0 - float(K["len"]) * 0.06, 0.35, dy + 0.45, dy, 0.06], [z0 + 0.1, half(K, z0) - 0.15, dy + 0.38, dy, 0.06]], func(_s: int, _f: int) -> int: return EmpireKit.MAIN)
	var hw := _dhalf(deck, gz)
	if big:
		for sx: float in [-1.0, 1.0]:
			for k in 3:
				var top := dy + rail * (k + 1) / 3.2
				var x0 := hw - 1.05 + k * 0.35
				m.box(Vector3(0.35, top - dy, 1.1), Transform3D(Basis.IDENTITY, Vector3((x0 + 0.175) * sx, (dy + top) * 0.5, gz)), EmpireKit.STEEL)
				m.boxat(Vector3(0.3, 0.02, 1.0), Vector3((x0 + 0.175) * sx, top + 0.01, gz), EmpireKit.HAZARD)
		deck["steps_x"] = hw - 1.05
	deck["rail_x"] = hw + RAIL_IN + 0.1


## A helm console (a pedestal, its top lying back to the helmsman, three lit screens, a lip of light): the helmsman
## stands at `at` facing the bow.
static func _console(m: EmpireKit.Mesher, at: Vector3, w := 0.9) -> void:
	var cz := at.z - 0.5
	var dy := at.y
	m.boxat(Vector3(w, 0.86, 0.34), Vector3(at.x, dy + 0.43, cz), EmpireKit.MAIN)
	var tilt := Basis(Vector3.RIGHT, 0.5)
	m.box(Vector3(w + 0.08, 0.06, 0.5), Transform3D(tilt, Vector3(at.x, dy + 0.94, cz + 0.04)), EmpireKit.IRON)
	for k in 3:
		var f := float(k - 1)
		var sb := Basis(Vector3.UP, -0.25 * f) * tilt
		m.panel(Vector3(at.x + f * w * 0.33, dy + 0.975, cz + 0.04), sb * Vector3(0.12, 0, 0), sb * Vector3(0, 0, 0.16), EmpireKit.SCREEN, sb * Vector3.UP, EmpireKit.scr(EmpireKit.SCR.RADAR))
	m.tone = EmpireKit.LAMP_BLUE
	m.boxat(Vector3(w - 0.06, 0.025, 0.03), Vector3(at.x, dy + 0.88, cz + 0.2), EmpireKit.LAMP)
	m.tone = 0.0


## A bench across (two places, facing the bow): its seats appended.
static func _bench(m: EmpireKit.Mesher, deck: Dictionary, c: Vector3, places := 2) -> void:
	var w := 0.62 * places
	m.boxat(Vector3(w, 0.07, 0.48), Vector3(c.x, c.y + 0.425, c.z + 0.05), EmpireKit.LEATHER)
	m.boxat(Vector3(w + 0.02, 0.05, 0.5), Vector3(c.x, c.y + 0.365, c.z + 0.05), EmpireKit.STEEL)
	m.box(Vector3(w, 0.5, 0.06), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(c.x, c.y + 0.72, c.z + 0.32)), EmpireKit.LEATHER)
	for k in places:
		var x := c.x + (k - (places - 1) * 0.5) * 0.62
		m.cyl(Vector3(x, c.y, c.z + 0.05), Vector3(x, c.y + 0.34, c.z + 0.05), 0.05, 0.045, EmpireKit.IRON, 8)
		(deck["seats"] as Array).append([Vector3(x, c.y, c.z - 0.1), Vector3(0, 0, -1)])


## The skiff: open, its console aft (the helmsman), its net drum astern of it, fish boxes forward, a seat each side.
static func _skiff(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary, rng: RandomNumberGenerator) -> void:
	var dy := float(deck["y"])
	var L := float(K["len"])
	var hz := L * 0.5 - 1.9
	_console(m, Vector3(0, dy, hz), 0.8)
	var dz := L * 0.5 - 0.9
	m.cyl(Vector3(-0.75, dy + 0.55, dz), Vector3(0.75, dy + 0.55, dz), 0.4, 0.4, EmpireKit.STEEL, 16)   # (the net drum)
	m.cyl(Vector3(-0.7, dy + 0.55, dz), Vector3(0.7, dy + 0.55, dz), 0.44, 0.44, EmpireKit.LEATHER, 16, false)
	for k in 5:   # (the net wound on it: its folds, its floats)
		m.cyl(Vector3(-0.6 + k * 0.3 - 0.06, dy + 0.55, dz), Vector3(-0.6 + k * 0.3 + 0.06, dy + 0.55, dz), 0.475, 0.475, EmpireKit.LEATHER, 14)
		m.cyl(Vector3(-0.66 + k * 0.3, dy + 1.02, dz - 0.1), Vector3(-0.52 + k * 0.3, dy + 1.02, dz - 0.1), 0.055, 0.055, EmpireKit.ACCENT, 8)
	for sx: float in [-1.0, 1.0]:
		m.boxat(Vector3(0.08, 0.55, 0.5), Vector3(sx * 0.82, dy + 0.27, dz), EmpireKit.IRON)
		m.cyl(Vector3(sx * 0.76, dy + 0.55, dz), Vector3(sx * 0.8, dy + 0.55, dz), 0.52, 0.52, EmpireKit.ACCENT, 16)
		# (the hauling gallows over the stern: a leg each side, leaning out)
		m.cyl(Vector3(sx * 1.05, dy, dz - 0.1), Vector3(sx * 0.8, dy + 1.75, dz + 0.45), 0.055, 0.04, EmpireKit.STEEL, 8)
		m.cyl(Vector3(sx * 0.45, dy + 1.72, dz + 0.45), Vector3(sx * 0.45, dy + 1.5, dz + 0.45), 0.09, 0.09, EmpireKit.GOLD, 10)
	m.cyl(Vector3(-0.85, dy + 1.75, dz + 0.45), Vector3(0.85, dy + 1.75, dz + 0.45), 0.05, 0.05, EmpireKit.ACCENT, 8)
	load(DRESS).canopy(m, 0.78, hz - 0.95, hz + 0.45, dy, dy + 2.12)
	var cargo: Array = deck["cargo"]
	for k in 4:
		var at := Vector3((k % 2 - 0.5) * 0.9, dy, -L * 0.5 + 2.3 + (k / 2) * 0.75)
		EmpireKit.crate(m, at, Vector3(0.7, 0.4, 0.55), k == 2, rng.randf_range(-0.1, 0.1))
		cargo.append(at + Vector3(0, 0.4, 0))
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(sx * (_dhalf(deck, 0.4) - 0.45), dy, 0.4)
		m.boxat(Vector3(0.5, 0.42, 0.9), c + Vector3(0, 0.21, 0), EmpireKit.MAIN)
		(deck["seats"] as Array).append([c + Vector3(0, 0.0, 0), Vector3(-sx, 0, 0)])
	(deck["crew"] as Array).append_array([Vector3(0, dy, hz), Vector3(0.5, dy, -L * 0.5 + 1.6)])
	deck["helm"] = {"at": Vector3(0, dy, hz), "face": Vector3(0, 0, -1)}
	deck["mast_z"] = hz + 0.15
	deck["mast_y"] = dy + 2.28


## The freighter: its bridge tower aft (two floors of lit windows, the bridge's wings, its console inside the open
## wheelhouse's front), the cargo deck forward of it - a hatch, stacks of containers lashed in their bays.
static func _freighter(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary, rng: RandomNumberGenerator) -> void:
	var dy := float(deck["y"])
	var L := float(K["len"])
	var z1: float = deck["z1"]
	var tw := minf(_dhalf(deck, z1 - 4.0), _dhalf(deck, z1 - 1.0)) - 0.6
	var c0 := Vector3(-tw, dy, z1 - 5.6)
	var c1 := Vector3(tw, dy + 2.6, z1 - 0.8)
	var D: GDScript = load(DRESS)
	D.cabin(m, c0, c1, 0.5, 0.3, EmpireKit.STEEL)
	D.house(m, c0 + Vector3(0.02, 0, 0.55), c1 - Vector3(0.02, 0.03, 0.35), 0)
	for sx: float in [-1.0, 1.0]:
		D.glass(m, Vector3(sx * tw, dy + 1.05, c0.z + 0.95), Vector3(sx * tw, dy + 1.05, c1.z - 0.75), 0.75, Vector3(sx, 0, 0), 0.0, 0.8)
		for k in 2:   # (the exhaust stacks behind the bridge, raked)
			var e := Vector3(sx * (tw * 0.5 + k * 0.55), c1.y, c1.z - 0.75)
			m.cyl(e, e + Vector3(0, 1.25, 0.4), 0.2, 0.17, EmpireKit.MAIN, 12)
			m.cyl(e + Vector3(0, 0.85, 0.27), e + Vector3(0, 1.0, 0.32), 0.205, 0.2, EmpireKit.ACCENT, 12, false)
			m.cyl(e + Vector3(0, 1.22, 0.39), e + Vector3(0, 1.32, 0.42), 0.2, 0.2, EmpireKit.IRON, 12)
	m.panel(Vector3(tw * 0.55, dy + 0.95, c0.z - 0.02), Vector3(0.45, 0, 0), Vector3(0, 0.95, 0), EmpireKit.IRON, Vector3(0, 0, -1))   # (its door)
	m.boxat(Vector3(1.06, 2.02, 0.16), Vector3(tw * 0.55, dy + 1.0, c0.z + 0.07), EmpireKit.STEEL)
	# (the wheelhouse on top: raked glass, the bridge's wings out over the sides on their brackets)
	var b0 := Vector3(-tw * 0.8, c1.y + 0.12, c0.z + 0.2)
	var b1 := Vector3(tw * 0.8, c1.y + 2.05, c0.z + 3.0)
	D.cabin(m, b0, b1, 0.8)
	var rk := atan2(0.66, (b1.y - b0.y) * 0.54)
	D.glass(m, Vector3(-tw * 0.7, b0.y + 0.8, b0.z + 0.02), Vector3(tw * 0.7, b0.y + 0.8, b0.z + 0.02), 1.12, Vector3(0, 0, -1), rk * 0.92, 0.8)
	for sx: float in [-1.0, 1.0]:
		D.glass(m, Vector3(sx * tw * 0.8, b0.y + 0.85, b0.z + 0.95), Vector3(sx * tw * 0.8, b0.y + 0.85, b1.z - 0.6), 0.75, Vector3(sx, 0, 0), 0.0, 0.8)
		var wx := float(K["beam"]) * 0.5 - 0.1
		m.boxat(Vector3(wx - tw * 0.78, 0.12, 1.3), Vector3(sx * (wx + tw * 0.78) * 0.5, b0.y + 0.1, b0.z + 1.2), EmpireKit.STEEL)
		m.boxat(Vector3(0.07, 0.8, 1.3), Vector3(sx * wx, b0.y + 0.5, b0.z + 1.2), EmpireKit.MAIN)
		m.boxat(Vector3(0.1, 0.06, 1.36), Vector3(sx * wx, b0.y + 0.92, b0.z + 1.2), EmpireKit.GOLD)
		m.cyl(Vector3(sx * wx * 0.97, b0.y + 0.05, b0.z + 1.2), Vector3(sx * tw, dy + 1.95, b0.z + 1.2), 0.06, 0.06, EmpireKit.STEEL, 8)
	D.glass(m, Vector3(-tw * 0.55, b0.y + 0.8, b1.z), Vector3(tw * 0.55, b0.y + 0.8, b1.z), 0.6, Vector3(0, 0, 1), 0.0, 0.9)
	for sx: float in [-1.0, 1.0]:   # (the back of the house: vents, a door between them)
		for k in 5:
			m.boxat(Vector3(1.1, 0.07, 0.08), Vector3(sx * tw * 0.62, dy + 0.75 + k * 0.2, c1.z + 0.02), EmpireKit.STEEL)
	m.boxat(Vector3(1.0, 1.95, 0.08), Vector3(0, dy + 1.0, c1.z), EmpireKit.STEEL)
	m.panel(Vector3(0, dy + 0.98, c1.z + 0.05), Vector3(0.42, 0, 0), Vector3(0, 0.9, 0), EmpireKit.IRON, Vector3(0, 0, 1))
	deck["arch"] = [tw * 0.6, b1.y + 0.08, b0.z + 1.5, 1.5, 1.4]
	deck["cabin"] = [c0, c1]
	# (the cargo deck: its hatch, containers in two stacks a side of the middle)
	var cz0 := float(deck["z0"]) + 2.4
	var cz1 := c0.z - 1.6
	m.boxat(Vector3(tw * 2.0, 0.3, cz1 - cz0), Vector3(0, dy + 0.15, (cz0 + cz1) * 0.5), EmpireKit.IRON)
	var cargo: Array = deck["cargo"]
	var z := cz0 + 0.3
	var k := 0
	while z + 2.4 < cz1:
		for sx: float in [-1.0, 1.0]:
			var hw := _dhalf(deck, z + 1.2)
			if hw < 2.2:
				continue
			var tiers := 1 + (k + (1 if sx > 0 else 0)) % 2
			for tr in tiers:
				var at := Vector3(sx * 1.25, dy + 0.3 + tr * 1.25, z + 1.2)
				if tr == tiers - 1 and (k * 2 + (1 if sx > 0 else 0)) % 5 == 2:   # (a tank among them, in its cradle)
					D.tank(m, at, Vector3(2.0, 1.15, 2.3))
				else:
					EmpireKit.crate(m, at, Vector3(2.2, 1.2, 2.3), (tr + k) % 2 == 0, rng.randf_range(-0.02, 0.02))
			for lz: float in [0.55, 1.85]:   # (lashed down: a strap over each stack)
				var ty := dy + 0.33 + tiers * 1.25
				m.boxat(Vector3(2.3, 0.03, 0.08), Vector3(sx * 1.25, ty - 0.03, z + lz), EmpireKit.IRON)
				m.boxat(Vector3(0.03, ty - dy - 0.3, 0.08), Vector3(sx * 2.385, (ty + dy + 0.3) * 0.5, z + lz), EmpireKit.IRON)
			cargo.append(Vector3(sx * 1.25, dy + 0.3 + tiers * 1.25, z + 1.2))
		k += 1
		z += 2.6
	var gy := dy + 4.1   # (the gantry: it runs over the stacks on a rail each side)
	var gzz := cz0 + 1.6
	for sx: float in [-1.0, 1.0]:
		var gx := 2.75 * sx
		m.boxat(Vector3(0.14, 0.12, cz1 - cz0 - 0.4), Vector3(gx, dy + 0.36, (cz0 + cz1) * 0.5), EmpireKit.STEEL)
		for dz: float in [-0.7, 0.7]:
			m.cyl(Vector3(gx, dy + 0.4, gzz + dz), Vector3(gx * 0.94, gy, gzz + dz * 0.35), 0.1, 0.08, EmpireKit.ACCENT, 8)
		m.boxat(Vector3(0.26, 0.3, 1.8), Vector3(gx, dy + 0.52, gzz), EmpireKit.HAZARD)
	m.boxat(Vector3(6.0, 0.34, 0.5), Vector3(0, gy + 0.1, gzz), EmpireKit.ACCENT)
	m.boxat(Vector3(6.1, 0.06, 0.56), Vector3(0, gy + 0.3, gzz), EmpireKit.GOLD)
	m.boxat(Vector3(0.8, 0.4, 0.8), Vector3(0.9, gy - 0.22, gzz), EmpireKit.MAIN)   # (its trolley, hook and falls)
	for fx: float in [-0.2, 0.2]:
		m.cyl(Vector3(0.9 + fx, gy - 0.4, gzz), Vector3(0.9 + fx, gy - 0.95, gzz), 0.015, 0.015, EmpireKit.IRON, 4, false)
	m.boxat(Vector3(0.7, 0.12, 0.5), Vector3(0.9, gy - 1.0, gzz), EmpireKit.HAZARD)
	(deck["seats"] as Array).append_array([[Vector3(-tw - 0.45, dy, c0.z - 0.8), Vector3(1, 0, 0)], [Vector3(tw + 0.45, dy, c0.z - 0.8), Vector3(-1, 0, 0)]])
	_console(m, Vector3(-tw - 0.0 + 1.1, dy, c0.z - 1.0), 0.8)   # (the deck's own console: the helmsman by the bridge's door)
	(deck["crew"] as Array).append_array([Vector3(-tw + 1.1, dy, c0.z - 1.0), Vector3(1.6, dy, cz0 - 0.6), Vector3(-2.2, dy, (cz0 + cz1) * 0.5)])
	deck["helm"] = {"at": Vector3(-tw + 1.1, dy, c0.z - 1.0), "face": Vector3(0, 0, -1)}


## The ferry: its saloon amidships (lit windows all along, doors fore and aft), its roof the upper deck (a rail round
## it, benches), the bridge at its front (lit glazing, the console under it on the main deck), benches forward.
static func _ferry(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary, _rng: RandomNumberGenerator) -> void:
	var dy := float(deck["y"])
	var L := float(K["len"])
	var gz: float = deck["gang_z"]
	var sw := _dhalf(deck, 2.0) - 0.9
	var c0 := Vector3(-sw, dy, gz + 1.6)
	var c1 := Vector3(sw, dy + 2.5, L * 0.5 - 3.2)
	var D: GDScript = load(DRESS)
	D.cabin(m, c0, c1, 0.35, 0.3, EmpireKit.STEEL)
	D.house(m, c0 + Vector3(0.02, 0, 0.4), c1 - Vector3(0.02, 0.03, 0.35), 0)
	for sx: float in [-1.0, 1.0]:
		D.glass(m, Vector3(sx * sw, dy + 0.85, c0.z + 0.8), Vector3(sx * sw, dy + 0.85, c1.z - 0.75), 1.05, Vector3(sx, 0, 0), 0.0, 1.05)
		D.glass(m, Vector3(sx * sw * 0.45, dy + 1.0, c0.z - 0.01), Vector3(sx * sw * 0.86, dy + 1.0, c0.z - 0.01), 0.7, Vector3(0, 0, -1), 0.0, 0.8)
	D.glass(m, Vector3(-sw * 0.75, dy + 0.9, c1.z), Vector3(sw * 0.75, dy + 0.9, c1.z), 0.95, Vector3(0, 0, 1), 0.0, 0.9)
	m.boxat(Vector3(1.36, 2.12, 0.3), Vector3(0, dy + 1.05, c0.z + 0.13), EmpireKit.STEEL)
	m.panel(Vector3(0, dy + 1.0, c0.z - 0.03), Vector3(0.6, 0, 0), Vector3(0, 1.0, 0), EmpireKit.IRON, Vector3(0, 0, -1))
	# (the bridge: raked glass on the saloon's fore end)
	var b0 := Vector3(-sw * 0.72, c1.y + 0.1, c0.z + 0.1)
	var b1 := Vector3(sw * 0.72, c1.y + 1.95, c0.z + 3.0)
	D.cabin(m, b0, b1, 0.85)
	var rk := atan2(0.7, (b1.y - b0.y) * 0.54)
	D.glass(m, Vector3(-sw * 0.62, b0.y + 0.76, b0.z + 0.02), Vector3(sw * 0.62, b0.y + 0.76, b0.z + 0.02), 1.1, Vector3(0, 0, -1), rk * 0.92, 0.75)
	for sx: float in [-1.0, 1.0]:
		D.glass(m, Vector3(sx * sw * 0.72, b0.y + 0.8, b0.z + 1.0), Vector3(sx * sw * 0.72, b0.y + 0.8, b1.z - 0.6), 0.72, Vector3(sx, 0, 0), 0.0, 0.8)
	D.glass(m, Vector3(-sw * 0.5, b0.y + 0.8, b1.z), Vector3(sw * 0.5, b0.y + 0.8, b1.z), 0.6, Vector3(0, 0, 1), 0.0, 0.9)
	deck["arch"] = [sw * 0.55, b1.y + 0.08, b0.z + 1.5, 1.35, 1.25]
	# (the upper deck: the saloon's roof aft of the bridge - its floor, a rail round, benches facing the bow)
	var uy := c1.y + 0.12
	m.boxat(Vector3(sw * 2.0 + 0.3, 0.12, c1.z - c0.z + 0.2), Vector3(0, c1.y + 0.06, (c0.z + c1.z) * 0.5), EmpireKit.STEEL)
	for sx: float in [-1.0, 1.0]:
		m.cyl(Vector3(sx * sw, uy + 0.95, b1.z), Vector3(sx * sw, uy + 0.95, c1.z), 0.035, 0.035, EmpireKit.STEEL, 8)
		var z := b1.z
		while z <= c1.z + 0.01:
			m.cyl(Vector3(sx * sw, uy, z), Vector3(sx * sw, uy + 0.95, z), 0.035, 0.03, EmpireKit.STEEL, 8)
			z += 1.4
	m.cyl(Vector3(-sw, uy + 0.95, c1.z), Vector3(sw, uy + 0.95, c1.z), 0.035, 0.035, EmpireKit.STEEL, 8)
	var bz := b1.z + 1.4
	while bz < c1.z - 0.8:
		_bench(m, {"seats": []}, Vector3(-sw * 0.5, uy, bz), 2)
		_bench(m, {"seats": []}, Vector3(sw * 0.5, uy, bz), 2)
		bz += 1.5
	D.awning(m, func(_z: float) -> float: return sw - 0.12, b1.z + 0.6, c1.z - 0.25, uy, uy + 2.15, 3)
	deck["cabin"] = [c0, c1]
	deck["upper"] = uy
	# (the foredeck: benches in rows facing the bow, an aisle down the middle)
	var z := float(deck["z0"]) + 2.4
	while z < gz - 1.2:
		var hw := _dhalf(deck, z)
		if hw > 1.8:
			for sx: float in [-1.0, 1.0]:
				_bench(m, deck, Vector3(sx * minf(hw - 0.9, 1.6), dy, z), 2)
		z += 1.5
	D.awning(m, func(q: float) -> float: return minf(_dhalf(deck, q) - 0.1, 2.75), float(deck["z0"]) + 4.0, gz - 1.5, dy, dy + 2.3, 5)
	var hz := c0.z - 1.0
	_console(m, Vector3(0, dy, hz), 0.9)
	(deck["crew"] as Array).append_array([Vector3(0, dy, hz), Vector3(1.4, dy, gz - 0.2), Vector3(-1.2, dy, float(deck["z0"]) + 1.2)])
	deck["helm"] = {"at": Vector3(0, dy, hz), "face": Vector3(0, 0, -1)}


## The mast arch over the bridge (the skiff: a lamp on its canopy), its lamps the empire's (lit by night: `lamps`); running lights at the bow (red to port, green to starboard) - always on.
static func _lights(m: EmpireKit.Mesher, lamps: EmpireKit.Mesher, K: Dictionary, deck: Dictionary, _kind: String) -> void:
	var dy := float(deck["y"])
	lamps.tone = EmpireKit.LAMP_OWN
	if deck.has("arch"):
		var A: Array = deck["arch"]
		var t: Vector3 = load(DRESS).arch(m, A[0], A[1], A[2], A[3], A[4])
		lamps.boxat(Vector3(0.2, 0.2, 0.2), t + Vector3(0, 0.08, 0), EmpireKit.LAMP)
		for sx: float in [-1.0, 1.0]:
			m.cyl(Vector3(sx * float(A[0]) * 0.5, t.y - 0.5, t.z - 0.05), Vector3(sx * float(A[0]) * 0.5, t.y - 0.5, t.z - 0.3), 0.1, 0.13, EmpireKit.IRON, 10)
			lamps.disc(Vector3(sx * float(A[0]) * 0.5, t.y - 0.5, t.z - 0.306), Vector3.FORWARD, Vector3.UP, 0.1, EmpireKit.LAMP, 10)
	else:
		var mz := float(deck.get("mast_z", float(deck["z1"]) - 0.5))
		var my := float(deck.get("mast_y", dy))
		m.cyl(Vector3(0, my - 0.05, mz), Vector3(0, my + 0.7, mz + 0.12), 0.04, 0.025, EmpireKit.STEEL, 8)
		lamps.cyl(Vector3(0, my + 0.68, mz + 0.12), Vector3(0, my + 0.84, mz + 0.14), 0.075, 0.06, EmpireKit.LAMP, 10)
		for sx: float in [-1.0, 1.0]:
			lamps.boxat(Vector3(0.2, 0.06, 0.05), Vector3(sx * 0.4, my - 0.16, mz - 1.28), EmpireKit.LAMP)
	var z0: float = deck["z0"]
	m.tone = EmpireKit.LAMP_RED
	m.boxat(Vector3(0.06, 0.08, 0.16), Vector3(-half(K, z0) + 0.05, dy + 0.3, z0 - 0.3), EmpireKit.LAMP)
	m.tone = EmpireKit.LAMP_GREEN
	m.boxat(Vector3(0.06, 0.08, 0.16), Vector3(half(K, z0) - 0.05, dy + 0.3, z0 - 0.3), EmpireKit.LAMP)
	m.tone = 0.0


## The hover pads under the hull (a housing, its face lit down) and the thruster pods astern (a nacelle on a pylon, a
## blue throat, an accent band).
static func _pads_and_pods(m: EmpireKit.Mesher, K: Dictionary) -> void:
	var hv := float(K["hover"])
	var L := float(K["len"])
	var hb := float(K["beam"]) * 0.5
	var r := float(K["pad_r"])
	for p: Array in K["pads"]:
		var c := Vector3(float(p[0]) * hb, hv, float(p[1]) * L)
		load(DRESS).pad(m, c, r, 18)
	for pd: Array in K["pods"]:
		var pr := float(pd[4])
		for sx: float in [-1.0, 1.0]:
			var a := Vector3(sx * float(pd[0]) * hb, float(pd[1]), float(pd[2]) * L)
			var b := Vector3(a.x, a.y, float(pd[3]) * L)
			load(DRESS).pod(m, a, b, pr, sx, 18)
			var inner := sx * (absf(a.x) - pr * 0.7)
			m.boxat(Vector3(pr * 0.45, pr * 0.4, (b.z - a.z) * 0.8), Vector3(inner, a.y + pr * 0.3, (a.z + b.z) * 0.5), EmpireKit.STEEL)


## The light under it and astern (vertex colours, the additive glow material - barge_meshes.gd's): a cone from each
## pad down to the water, a ripple ring on the water under it, a plume out of each pod and its wash.
static func _glow(K: Dictionary) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clear := Color(0, 0, 0, 0)
	var cone := func(a: Vector3, b: Vector3, ra: float, rb: float, ca: Color) -> void:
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
		var seg := 20
		for i in seg:
			var d0 := Vector3(cos(TAU * i / seg), 0, sin(TAU * i / seg))
			var d1 := Vector3(cos(TAU * (i + 1) / seg), 0, sin(TAU * (i + 1) / seg))
			var rm := (r0 + r1) * 0.5
			for v: Array in [[c + d0 * r0, clear], [c + d0 * rm, col], [c + d1 * r0, clear], [c + d1 * r0, clear], [c + d0 * rm, col], [c + d1 * rm, col],
					[c + d0 * rm, col], [c + d0 * r1, clear], [c + d1 * rm, col], [c + d1 * rm, col], [c + d0 * r1, clear], [c + d1 * r1, clear]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	var hv := float(K["hover"])
	var L := float(K["len"])
	var hb := float(K["beam"]) * 0.5
	var r := float(K["pad_r"])
	for p: Array in K["pads"]:
		var x := float(p[0]) * hb
		var z := float(p[1]) * L
		var c := Vector3(x, hv - 0.04, z)
		cone.call(c, Vector3(x, 0.02, z), r * 0.95, r * 1.7, Color(GLOW.r * 0.8, GLOW.g * 0.8, GLOW.b, 0.8))
		cone.call(c, c + Vector3(0, -hv * 0.5, 0), r * 0.6, r * 0.25, Color(0.75, 0.9, 1.0, 1.0))
		ring.call(Vector3(x, 0.03, z), r * 0.6, r * 2.6, Color(GLOW.r * 0.5, GLOW.g * 0.55, GLOW.b * 0.6, 0.6))
	for pd: Array in K["pods"]:
		var pr := float(pd[4])
		for sx: float in [-1.0, 1.0]:
			var a := Vector3(sx * float(pd[0]) * hb, float(pd[1]), float(pd[3]) * L + 0.08)
			cone.call(a, a + Vector3(0, 0, pr * 6.0), pr * 0.6, pr * 0.12, Color(GLOW.r, GLOW.g, GLOW.b, 0.95))
			ring.call(Vector3(a.x, 0.03, a.z + pr * 4.0), pr * 0.7, pr * 4.0, Color(0.25, 0.4, 0.55, 0.45))
	return st.commit_to_arrays()
