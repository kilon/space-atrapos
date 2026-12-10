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
const RAIL_IN := 0.2           # m: the rail's posts in from the hull's side
const GAP := 0.7               # m: half the rail's gap at the gangway
const MAST := 3.0              # m: the lamp mast over the bridge's roof (the skiff's: over its deck)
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
	var deck := _hull(m, K)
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


## A mesher: the old one, or (ShipKit.use_ec) an ECurve recorder - the same arrays out, made of quad cages.
static func _mesher() -> EmpireKit.Mesher:
	return ShipKit.ec_rec() if ShipKit.use_ec() else EmpireKit.Mesher.new()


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
static func _hull(m: EmpireKit.Mesher, K: Dictionary) -> Dictionary:
	var L := float(K["len"])
	var dy := deck_y(K)
	var hv := float(K["hover"])
	var secs: Array = []
	var n := 18
	for i in n + 1:
		var u := float(i) / n
		var z := -L * 0.5 + u * L
		var rake := pow(clampf(1.0 - u / 0.2, 0.0, 1.0), 2.0)
		secs.append([z, half(K, z), dy + 0.1 + rake * L * 0.012, hv + rake * float(K["hull_h"]) * 0.7, 0.05 * L / 9.0 + 0.1])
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
		m.boxat(Vector3(0.04, 0.09 * L / 9.0 + 0.04, L * 0.8), Vector3(sx * (half(K, 0.0) + 0.01), dy - float(K["hull_h"]) * 0.4, L * 0.03), EmpireKit.ACCENT)
		var ez := -L * 0.5 + L * 0.16
		m.disc(Vector3(sx * (half(K, ez) + 0.03), dy - float(K["hull_h"]) * 0.35, ez), Vector3(sx, 0, -0.25).normalized(), Vector3.UP, 0.18 * L / 9.0 + 0.1, EmpireKit.ROUNDEL, 24)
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
		m.quad(Vector3(-wa, dy + 0.005, za), Vector3(wa, dy + 0.005, za), Vector3(wb, dy + 0.005, zb), Vector3(-wb, dy + 0.005, zb), EmpireKit.STEEL, Vector3(0, dy - 1.0, (za + zb) * 0.5))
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
		m.panel(Vector3(at.x + f * w * 0.33, dy + 0.975, cz + 0.04), sb * Vector3(0.12, 0, 0), sb * Vector3(0, 0, 0.16), EmpireKit.SCREEN, sb * Vector3.UP)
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


## A block of windows (a lit band along a wall: the lamp zone, the empire's light) from `a` to `b` (its foot), `h` tall.
static func _windows(m: EmpireKit.Mesher, a: Vector3, b: Vector3, h: float, out: Vector3) -> void:
	var len := a.distance_to(b)
	var along := (b - a) / maxf(len, 0.01)
	var n := maxi(1, int(len / 1.4))
	for k in n:
		var c := a + along * (len * (k + 0.5) / n) + out * 0.02
		m.tone = EmpireKit.LAMP_OWN
		m.panel(c + Vector3(0, h * 0.5, 0), along * (len / n * 0.36), Vector3(0, h * 0.5, 0), EmpireKit.LAMP, out)
		m.tone = 0.0


## The skiff: open, its console aft (the helmsman), its net drum astern of it, fish boxes forward, a seat each side.
static func _skiff(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary, rng: RandomNumberGenerator) -> void:
	var dy := float(deck["y"])
	var L := float(K["len"])
	var hz := L * 0.5 - 1.9
	_console(m, Vector3(0, dy, hz), 0.8)
	var dz := L * 0.5 - 0.9
	m.cyl(Vector3(-0.75, dy + 0.55, dz), Vector3(0.75, dy + 0.55, dz), 0.4, 0.4, EmpireKit.STEEL, 16)   # (the net drum)
	m.cyl(Vector3(-0.7, dy + 0.55, dz), Vector3(0.7, dy + 0.55, dz), 0.44, 0.44, EmpireKit.LEATHER, 16, false)
	for sx: float in [-1.0, 1.0]:
		m.boxat(Vector3(0.08, 0.55, 0.5), Vector3(sx * 0.82, dy + 0.27, dz), EmpireKit.IRON)
	var cargo: Array = deck["cargo"]
	for k in 4:
		var at := Vector3((k % 2 - 0.5) * 0.9, dy, -L * 0.5 + 2.3 + (k / 2) * 0.75)
		EmpireKit.crate(m, at, Vector3(0.7, 0.4, 0.55), false, rng.randf_range(-0.1, 0.1))
		cargo.append(at + Vector3(0, 0.4, 0))
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(sx * (_dhalf(deck, 0.4) - 0.45), dy, 0.4)
		m.boxat(Vector3(0.5, 0.42, 0.9), c + Vector3(0, 0.21, 0), EmpireKit.MAIN)
		(deck["seats"] as Array).append([c + Vector3(0, 0.0, 0), Vector3(-sx, 0, 0)])
	(deck["crew"] as Array).append_array([Vector3(0, dy, hz), Vector3(0.5, dy, -L * 0.5 + 1.6)])
	deck["helm"] = {"at": Vector3(0, dy, hz), "face": Vector3(0, 0, -1)}
	deck["mast_z"] = hz + 0.6


## The freighter: its bridge tower aft (two floors of lit windows, the bridge's wings, its console inside the open
## wheelhouse's front), the cargo deck forward of it - a hatch, stacks of containers lashed in their bays.
static func _freighter(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary, rng: RandomNumberGenerator) -> void:
	var dy := float(deck["y"])
	var L := float(K["len"])
	var z1: float = deck["z1"]
	var tw := minf(_dhalf(deck, z1 - 4.0), _dhalf(deck, z1 - 1.0)) - 0.6
	var c0 := Vector3(-tw, dy, z1 - 5.6)
	var c1 := Vector3(tw, dy + 2.6, z1 - 0.8)
	m.boxat(c1 - c0, (c0 + c1) * 0.5, EmpireKit.MAIN)
	m.boxat(Vector3(tw * 2.0 + 0.2, 0.16, c1.z - c0.z + 0.2), Vector3(0, c1.y + 0.08, (c0.z + c1.z) * 0.5), EmpireKit.STEEL)
	_windows(m, Vector3(-tw * 0.85, dy + 1.0, c0.z), Vector3(tw * 0.85, dy + 1.0, c0.z), 0.9, Vector3(0, 0, -1))
	for sx: float in [-1.0, 1.0]:
		_windows(m, Vector3(sx * tw, dy + 1.0, c0.z + 0.6), Vector3(sx * tw, dy + 1.0, c1.z - 0.6), 0.9, Vector3(sx, 0, 0))
	m.panel(Vector3(tw * 0.55, dy + 0.95, c0.z - 0.02), Vector3(0.45, 0, 0), Vector3(0, 0.95, 0), EmpireKit.IRON, Vector3(0, 0, -1))   # (its door)
	# (the wheelhouse on top: glazed all round, the bridge's wings out over the sides)
	var b0 := Vector3(-tw * 0.8, c1.y + 0.16, c0.z + 0.3)
	var b1 := Vector3(tw * 0.8, c1.y + 2.0, c0.z + 2.6)
	m.boxat(b1 - b0, (b0 + b1) * 0.5, EmpireKit.MAIN)
	_windows(m, Vector3(-tw * 0.75, b0.y + 0.7, b0.z), Vector3(tw * 0.75, b0.y + 0.7, b0.z), 0.9, Vector3(0, 0, -1))
	m.boxat(Vector3(float(K["beam"]) - 0.2, 0.14, 1.2), Vector3(0, b0.y + 0.5, b0.z + 0.6), EmpireKit.STEEL)
	m.boxat(Vector3(tw * 1.7, 0.16, b1.z - b0.z + 0.3), Vector3(0, b1.y + 0.08, (b0.z + b1.z) * 0.5), EmpireKit.ACCENT)
	deck["cabin"] = [c0, c1]
	deck["mast_z"] = (b0.z + b1.z) * 0.5
	deck["mast_y"] = b1.y + 0.16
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
				EmpireKit.crate(m, at, Vector3(2.2, 1.2, 2.3), tr == 0, rng.randf_range(-0.02, 0.02))
			cargo.append(Vector3(sx * 1.25, dy + 0.3 + tiers * 1.25, z + 1.2))
		k += 1
		z += 2.6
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
	m.boxat(c1 - c0, (c0 + c1) * 0.5, EmpireKit.MAIN)
	for sx: float in [-1.0, 1.0]:
		_windows(m, Vector3(sx * sw, dy + 0.9, c0.z + 0.5), Vector3(sx * sw, dy + 0.9, c1.z - 0.5), 1.1, Vector3(sx, 0, 0))
	_windows(m, Vector3(-sw * 0.8, dy + 0.9, c1.z), Vector3(sw * 0.8, dy + 0.9, c1.z), 1.1, Vector3(0, 0, 1))
	m.panel(Vector3(0, dy + 1.0, c0.z - 0.02), Vector3(0.6, 0, 0), Vector3(0, 1.0, 0), EmpireKit.IRON, Vector3(0, 0, -1))
	# (the bridge: a glazed front on the saloon's fore end, raised)
	var b0 := Vector3(-sw * 0.7, c1.y, c0.z)
	var b1 := Vector3(sw * 0.7, c1.y + 1.7, c0.z + 2.6)
	m.boxat(b1 - b0, (b0 + b1) * 0.5, EmpireKit.MAIN)
	_windows(m, Vector3(-sw * 0.6, b0.y + 0.6, b0.z), Vector3(sw * 0.6, b0.y + 0.6, b0.z), 0.85, Vector3(0, 0, -1))
	m.boxat(Vector3(sw * 1.5, 0.14, b1.z - b0.z + 0.2), Vector3(0, b1.y + 0.07, (b0.z + b1.z) * 0.5), EmpireKit.ACCENT)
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
	deck["cabin"] = [c0, c1]
	deck["upper"] = uy
	deck["mast_z"] = (b0.z + b1.z) * 0.5
	deck["mast_y"] = b1.y + 0.14
	# (the foredeck: benches in rows facing the bow, an aisle down the middle)
	var z := float(deck["z0"]) + 2.4
	while z < gz - 1.2:
		var hw := _dhalf(deck, z)
		if hw > 1.8:
			for sx: float in [-1.0, 1.0]:
				_bench(m, deck, Vector3(sx * minf(hw - 0.9, 1.6), dy, z), 2)
		z += 1.5
	var hz := c0.z - 1.0
	_console(m, Vector3(0, dy, hz), 0.9)
	(deck["crew"] as Array).append_array([Vector3(0, dy, hz), Vector3(1.4, dy, gz - 0.2), Vector3(-1.2, dy, float(deck["z0"]) + 1.2)])
	deck["helm"] = {"at": Vector3(0, dy, hz), "face": Vector3(0, 0, -1)}


## The lamp mast (on the bridge, or the skiff's console), its lamp the empire's (lit by night: `lamps`), a white
## beacon; running lights at the bow (red to port, green to starboard) - always on.
static func _lights(m: EmpireKit.Mesher, lamps: EmpireKit.Mesher, K: Dictionary, deck: Dictionary, _kind: String) -> void:
	var dy := float(deck["y"])
	var mz := float(deck.get("mast_z", float(deck["z1"]) - 0.5))
	var my := float(deck.get("mast_y", dy))
	var top := my + MAST * (0.6 if float(K["len"]) < 12.0 else 1.0)
	m.cyl(Vector3(0, my, mz), Vector3(0, top, mz), 0.06, 0.04, EmpireKit.STEEL, 8)
	m.boxat(Vector3(0.9, 0.05, 0.05), Vector3(0, top - 0.6, mz), EmpireKit.STEEL)
	lamps.tone = EmpireKit.LAMP_OWN
	lamps.boxat(Vector3(0.2, 0.2, 0.2), Vector3(0, top + 0.1, mz), EmpireKit.LAMP)
	for sx: float in [-1.0, 1.0]:
		lamps.boxat(Vector3(0.12, 0.12, 0.12), Vector3(sx * 0.45, top - 0.5, mz), EmpireKit.LAMP)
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
		m.cyl(c + Vector3(0, 0.02, 0), c + Vector3(0, 0.18, 0), r + 0.1, r + 0.14, EmpireKit.IRON, 18)
		m.cyl(c + Vector3(0, -0.03, 0), c + Vector3(0, 0.03, 0), r + 0.07, r + 0.07, EmpireKit.STEEL, 18, false)
		m.tone = EmpireKit.LAMP_BLUE
		m.disc(c + Vector3(0, -0.032, 0), Vector3.DOWN, Vector3.FORWARD, r, EmpireKit.LAMP, 18)
		m.tone = 0.0
	for pd: Array in K["pods"]:
		var pr := float(pd[4])
		for sx: float in [-1.0, 1.0]:
			var a := Vector3(sx * float(pd[0]) * hb, float(pd[1]), float(pd[2]) * L)
			var b := Vector3(a.x, a.y, float(pd[3]) * L)
			m.cyl(a - Vector3(0, 0, pr), a, pr * 0.45, pr, EmpireKit.MAIN, 16)
			m.cyl(a, b, pr, pr * 0.9, EmpireKit.MAIN, 16, false)
			m.cyl(b - Vector3(0, 0, pr * 1.8), b - Vector3(0, 0, pr * 1.3), pr + 0.03, pr + 0.03, EmpireKit.ACCENT, 16, false)
			m.cyl(b, b + Vector3(0, 0, 0.08), pr * 0.9, pr * 0.75, EmpireKit.IRON, 16, false)
			m.tone = EmpireKit.LAMP_BLUE
			m.disc(b + Vector3(0, 0, 0.04), Vector3.BACK, Vector3.UP, pr * 0.62, EmpireKit.LAMP, 18)
			m.tone = 0.0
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
