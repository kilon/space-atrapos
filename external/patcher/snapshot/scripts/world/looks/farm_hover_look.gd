extends RefCounted
## The farm vehicles' look (town_farms.gd drives them over a city's fields; farm_vehicle.gd is the node): the hover
## barges' design language (hover_barge_look.gd) on the land - a chamfered armoured hull riding HOVER m over the
## ground on hover pads (their faces lit an engine's blue, a cone of light down to the soil, a ring on it), pushed by
## thruster pods at its stern quarters (blue throats, plumes of light), the accent's stripe along its flanks, the
## empire's roundel at the bow, the same helm console (lit screens, a lip of light) the farmer stands at, running
## lights, a short lamp mast - in EmpireKit's zones, the empire's material. Each kind its work at a glance:
##   tiller    - a hover tiller: compact, a seed hopper on its foredeck, a canopy over its helm, a toolbar astern
##               with its tines hanging down to the soil (their tips lit where they cut the furrows);
##   harvester - a hover harvester: the longest, riding over the standing grain; its header at the bow (a trough
##               with pointed dividers, the reel across it on two arms), the cab forward of the grain tank, the
##               unloading auger folded along its port side;
##   sprayer   - a hover sprayer: its tank a drum lying amidships, the booms out either side high over the rows
##               (nozzles every half metre, a faint mist under each), the helm forward under its canopy;
##   loader    - a hover loader (the farms' freight - town_farms.gd's runs between the farm warehouses, the city's
##               warehouse and the spaceport): a flatbed, its bed forward with the clamps at its corners that lock on a
##               container's castings (the spaceport's container - container_look.gd, carried as a node of its own:
##               farm_vehicle.gd cargo()), a headboard behind it, the helm astern under its canopy.
## Vehicle-local: x to starboard, y up (0 the ground under it), -z the bow. Plain data: a worker builds it.
## No class name (the live-code rule): load("res://scripts/world/looks/farm_hover_look.gd").
## Edited live in Morpheas (Talos): this file is the "Farm vehicles" entry's source.
##   build(seed, {empire, kind})   # {hull, glow, deck: {kind, title, len, beam, hover, y, helm {at, face}, half, top}}

## Each kind's numbers: length, beam, the hull's underside over the ground, its depth to the deck, the bow's share of
## the length (narrowing), its pads [x share of the half beam, z share of the length], the pods [x, y, z0, z1 (shares of
## the length), radius], where the helm stands (z share; the console before it), its title.
const KINDS := {
	"tiller": {"len": 6.0, "beam": 2.4, "hover": 0.55, "hull_h": 0.5, "bow": 0.3,
		"pads": [[-0.62, -0.3], [0.62, -0.3], [-0.68, 0.24], [0.68, 0.24]], "pad_r": 0.26,
		"pods": [1.06, 0.82, 0.2, 0.44, 0.2], "helm": 0.28, "title": "hover tiller"},
	"harvester": {"len": 9.5, "beam": 3.2, "hover": 0.95, "hull_h": 0.6, "bow": 0.18,
		"pads": [[-0.66, -0.32], [0.66, -0.32], [-0.72, 0.02], [0.72, 0.02], [-0.72, 0.34], [0.72, 0.34]], "pad_r": 0.3,
		"pods": [1.42, 1.25, 0.32, 0.48, 0.27], "helm": -0.26, "title": "hover harvester"},
	"sprayer": {"len": 6.8, "beam": 2.2, "hover": 0.7, "hull_h": 0.5, "bow": 0.28,
		"pads": [[-0.62, -0.3], [0.62, -0.3], [-0.68, 0.26], [0.68, 0.26]], "pad_r": 0.25,
		"pods": [0.98, 0.95, 0.24, 0.46, 0.19], "helm": -0.2, "title": "hover sprayer"},
	"loader": {"len": 7.4, "beam": 2.7, "hover": 0.6, "hull_h": 0.5, "bow": 0.2,
		"pads": [[-0.64, -0.32], [0.64, -0.32], [-0.68, 0.02], [0.68, 0.02], [-0.68, 0.3], [0.68, 0.3]], "pad_r": 0.27,
		"pods": [1.2, 0.92, 0.3, 0.46, 0.22], "helm": 0.36, "title": "hover loader"},
}
const BOX := preload("res://scripts/world/looks/container_look.gd")
const BED_Z := -0.95           # m: a loader's bed's middle (its container's - its length along the loader)
const RAIL := 0.95             # m: the helm's rail over the deck
const CANOPY := 2.15           # m: the canopy's roof over the deck
const BOOM := 3.4              # m: a sprayer's boom out from its side
const BOOM_Y := 2.2            # m over the deck: the booms (high over the vines)
const HEADER_W := 5.2          # m: a harvester's header across
const GLOW := Color(0.4, 0.72, 1.0)
## (ECurves - props_ec.gd: off until approved) Its ECM's layers: one body (nothing on it moves).
const PEC := "res://scripts/world/models/props_ec.gd"
const LAYERS := [["body", "Vehicle"], ["glow", "Glow"]]


static func build(seed := 0, params := {}) -> Dictionary:
	var kind := str(params.get("kind", "tiller"))
	if not KINDS.has(kind):
		kind = "tiller"
	var K: Dictionary = KINDS[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m: EmpireKit.Mesher = load(PEC).mesher()
	var deck := _hull(m, K)
	match kind:
		"harvester": _harvester(m, K, deck, rng)
		"sprayer": _sprayer(m, K, deck, rng)
		"loader": _loader(m, K, deck)
		_: _tiller(m, K, deck, rng)
	_helm(m, K, deck)
	_pads_and_pods(m, K)
	deck["kind"] = kind
	deck["title"] = str(K["title"])
	deck["len"] = float(K["len"])
	deck["beam"] = float(K["beam"])
	deck["hover"] = float(K["hover"])
	var fx: Array = []
	var out := {"hull": m.arrays(), "glow": _glow(K, kind, fx), "deck": deck}
	if load(PEC).is_rec(m):
		out["model"] = load(PEC).model("farm_" + kind, [["body", str(K["title"]).capitalize(), m], ["glow", "Glow", fx]])
	return out


static func deck_y(K: Dictionary) -> float:
	return float(K["hover"]) + float(K["hull_h"])


## The hull's half width at `z` (widest amidships, narrowing to a raked bow, a squared stern - the barge's).
static func half(K: Dictionary, z: float) -> float:
	var L := float(K["len"])
	var u := clampf((z + L * 0.5) / L, 0.0, 1.0)
	var bow := clampf(u / float(K["bow"]), 0.0, 1.0)
	var stern := clampf((1.0 - u) / 0.06, 0.0, 1.0)
	return float(K["beam"]) * 0.5 * (0.32 + 0.68 * sqrt(bow)) * (0.84 + 0.16 * stern)


## The hull (a chamfered loft bow to stern, its bow's underside swept up, its belly the pads' plate), the accent's
## stripe and the roundel on its flanks, its deck's floor with grip bars: the deck's numbers {y, half, top, helm}.
static func _hull(m: EmpireKit.Mesher, K: Dictionary) -> Dictionary:
	var L := float(K["len"])
	var dy := deck_y(K)
	var hv := float(K["hover"])
	var secs: Array = []
	var n := 12
	for i in n + 1:
		var u := float(i) / n
		var z := -L * 0.5 + u * L
		var rake := pow(clampf(1.0 - u / 0.24, 0.0, 1.0), 2.0)
		secs.append([z, half(K, z), dy + 0.08 + rake * 0.14, hv + rake * float(K["hull_h"]) * 0.65, 0.15])
	var zone := func(seg: int, f: int) -> int:
		if f == 4:
			return EmpireKit.IRON
		if f == 3 or f == 5:
			return EmpireKit.STEEL
		if (f == 2 or f == 6) and seg >= 1 and seg <= n - 2:
			return EmpireKit.ACCENT if seg % 5 == 2 else EmpireKit.MAIN
		return EmpireKit.MAIN
	m.loft(secs, zone)
	for sx: float in [-1.0, 1.0]:
		m.boxat(Vector3(0.03, 0.07, L * 0.76), Vector3(sx * (half(K, 0.0) + 0.005), dy - float(K["hull_h"]) * 0.42, L * 0.03), EmpireKit.ACCENT)
		var ez := -L * 0.5 + L * 0.17
		m.disc(Vector3(sx * (half(K, ez) + 0.02), dy - float(K["hull_h"]) * 0.38, ez), Vector3(sx, 0, -0.25).normalized(), Vector3.UP, 0.17, EmpireKit.ROUNDEL, 24)
	var z0 := -L * 0.5 + L * 0.1
	var z1 := L * 0.5 - 0.3
	var tab: Array = []
	var steps := 16
	for i in steps + 1:
		var z := lerpf(z0, z1, float(i) / steps)
		tab.append([z, maxf(half(K, z) - 0.2, 0.2)])
	for i in steps:
		var za: float = tab[i][0]
		var zb: float = tab[i + 1][0]
		var wa: float = tab[i][1] + 0.08
		var wb: float = tab[i + 1][1] + 0.08
		m.quad(Vector3(-wa, dy + 0.005, za), Vector3(wa, dy + 0.005, za), Vector3(wb, dy + 0.005, zb), Vector3(-wb, dy + 0.005, zb), EmpireKit.STEEL, Vector3(0, dy - 1.0, (za + zb) * 0.5))
	var z := z0 + 0.5
	while z < z1 - 0.3:
		m.boxat(Vector3(maxf(half(K, z) - 0.45, 0.2) * 2.0, 0.015, 0.05), Vector3(0, dy + 0.012, z), EmpireKit.IRON)
		z += 0.55
	return {"y": dy, "half": tab, "z0": z0, "z1": z1, "top": dy + CANOPY + 0.1, "helm": {}}


## The helm: the console (the barge's - a pedestal, its top lying back to the farmer, three lit screens, a lip of
## light), a rail round the helm's platform, a canopy over it on four posts (its roof the hull's colour, the accent's
## edge), the lamp mast on its roof, running lights fore.
static func _helm(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary) -> void:
	var L := float(K["len"])
	var dy := float(deck["y"])
	var hz := float(K["helm"]) * L
	var cz := hz - 0.5
	m.boxat(Vector3(0.84, 0.86, 0.32), Vector3(0, dy + 0.43, cz), EmpireKit.MAIN)
	var tilt := Basis(Vector3.RIGHT, 0.5)
	m.box(Vector3(0.92, 0.06, 0.48), Transform3D(tilt, Vector3(0, dy + 0.94, cz + 0.04)), EmpireKit.IRON)
	for k in 3:
		var f := float(k - 1)
		var sb := Basis(Vector3.UP, -0.25 * f) * tilt
		m.panel(Vector3(f * 0.28, dy + 0.975, cz + 0.04), sb * Vector3(0.11, 0, 0), sb * Vector3(0, 0, 0.15), EmpireKit.SCREEN, sb * Vector3.UP)
	m.tone = EmpireKit.LAMP_BLUE
	m.boxat(Vector3(0.8, 0.025, 0.03), Vector3(0, dy + 0.88, cz + 0.2), EmpireKit.LAMP)
	m.tone = 0.0
	deck["helm"] = {"at": Vector3(0, dy, hz), "face": Vector3(0, 0, -1)}
	# The canopy: four posts round the helm, a roof over them (shade in the fields), its edge the accent.
	var w := minf(half(K, hz) - 0.12, 0.95)
	var c0 := cz - 0.35
	var c1 := hz + 0.75
	for px: float in [-w, w]:
		for pz: float in [c0, c1]:
			m.cyl(Vector3(px, dy, pz), Vector3(px, dy + CANOPY, pz), 0.04, 0.035, EmpireKit.STEEL, 8)
	m.boxat(Vector3(w * 2.0 + 0.3, 0.08, c1 - c0 + 0.4), Vector3(0, dy + CANOPY + 0.04, (c0 + c1) * 0.5), EmpireKit.MAIN)
	m.boxat(Vector3(w * 2.0 + 0.34, 0.05, 0.06), Vector3(0, dy + CANOPY, c0 - 0.2), EmpireKit.ACCENT)
	m.boxat(Vector3(w * 2.0 + 0.34, 0.05, 0.06), Vector3(0, dy + CANOPY, c1 + 0.2), EmpireKit.ACCENT)
	# The rail round the platform's back and sides (its front the console): posts and a top tube; a gap to step on.
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * w, dy + RAIL, c0 + 0.1)
		var b := Vector3(sx * w, dy + RAIL, c1 - 0.25)
		m.cyl(a, b, 0.025, 0.025, EmpireKit.STEEL, 6, false)
		m.cyl(Vector3(sx * w, dy, (a.z + b.z) * 0.5), Vector3(sx * w, dy + RAIL, (a.z + b.z) * 0.5), 0.025, 0.025, EmpireKit.HAZARD, 6)
	# The lamp mast on the canopy's roof: its lamp the empire's; running lights fore (red to port, green to starboard).
	var mz := c1
	m.cyl(Vector3(0, dy + CANOPY + 0.08, mz), Vector3(0, dy + CANOPY + 0.55, mz), 0.035, 0.03, EmpireKit.STEEL, 8)
	m.tone = EmpireKit.LAMP_OWN
	m.boxat(Vector3(0.13, 0.13, 0.13), Vector3(0, dy + CANOPY + 0.62, mz), EmpireKit.LAMP)
	var bz := -L * 0.5 + L * 0.12
	m.tone = EmpireKit.LAMP_RED
	m.boxat(Vector3(0.05, 0.06, 0.12), Vector3(-half(K, bz) + 0.04, dy + 0.12, bz), EmpireKit.LAMP)
	m.tone = EmpireKit.LAMP_GREEN
	m.boxat(Vector3(0.05, 0.06, 0.12), Vector3(half(K, bz) - 0.04, dy + 0.12, bz), EmpireKit.LAMP)
	m.tone = EmpireKit.LAMP_WHITE
	for sx: float in [-1.0, 1.0]:   # (work lights under the canopy's front edge, down on the field)
		m.boxat(Vector3(0.18, 0.06, 0.06), Vector3(sx * (w - 0.15), dy + CANOPY - 0.05, c0 - 0.15), EmpireKit.LAMP)
	m.tone = 0.0


## The tiller's: a seed hopper on its foredeck (lid, the accent's band), the toolbar astern on two arms, its tines
## hanging down to the soil (each a shank and a swept share), a spring at each.
static func _tiller(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary, rng: RandomNumberGenerator) -> void:
	var L := float(K["len"])
	var dy := float(deck["y"])
	var hz := -L * 0.5 + L * 0.27
	m.boxat(Vector3(1.3, 0.75, 1.1), Vector3(0, dy + 0.375, hz), EmpireKit.MAIN)
	m.boxat(Vector3(1.36, 0.08, 1.16), Vector3(0, dy + 0.78, hz), EmpireKit.IRON)
	m.boxat(Vector3(1.34, 0.08, 1.14), Vector3(0, dy + 0.55, hz), EmpireKit.ACCENT)
	EmpireKit.crate(m, Vector3(0.45, dy, hz + 0.95), Vector3(0.5, 0.4, 0.45), false, rng.randf_range(-0.1, 0.1))
	var bz := L * 0.5 + 0.55
	var bw := float(K["beam"]) * 0.5 + 0.35
	for sx: float in [-1.0, 1.0]:
		m.cyl(Vector3(sx * 0.7, dy - 0.15, L * 0.5 - 0.35), Vector3(sx * 0.7, dy - 0.35, bz), 0.07, 0.07, EmpireKit.STEEL, 8)
	m.boxat(Vector3(bw * 2.0, 0.16, 0.18), Vector3(0, dy - 0.38, bz), EmpireKit.STEEL)
	m.boxat(Vector3(bw * 2.0 + 0.04, 0.05, 0.2), Vector3(0, dy - 0.28, bz), EmpireKit.HAZARD)
	var nt := 7
	for i in nt:
		var x := lerpf(-bw + 0.15, bw - 0.15, float(i) / (nt - 1))
		var top := Vector3(x, dy - 0.45, bz)
		var foot := Vector3(x, 0.16, bz + 0.18)
		m.cyl(top, foot, 0.035, 0.03, EmpireKit.IRON, 6)
		m.box(Vector3(0.1, 0.03, 0.3), Transform3D(Basis(Vector3.RIGHT, -0.5), foot + Vector3(0, -0.04, -0.08)), EmpireKit.STEEL)
		m.cyl(top + Vector3(0, 0.12, 0), top + Vector3(0, 0.02, 0), 0.06, 0.06, EmpireKit.ACCENT, 8)
	deck["tines"] = {"z": bz + 0.1, "w": bw - 0.15, "n": nt}


## The harvester's: its header at the bow (a trough across with pointed dividers at its ends, the cutter bar, the
## reel on two arms with its bats), the grain tank amidships (its grille, the accent's band), the auger folded
## along its port side.
static func _harvester(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary, rng: RandomNumberGenerator) -> void:
	var L := float(K["len"])
	var dy := float(deck["y"])
	var hw := HEADER_W * 0.5
	var fz := -L * 0.5 - 0.9             # (the trough's middle)
	var y0 := 0.3
	# The trough: its floor, its back wall up to the hull, its ends; the feeder up into the hull's bow.
	m.boxat(Vector3(HEADER_W, 0.08, 1.3), Vector3(0, y0, fz), EmpireKit.STEEL)
	m.boxat(Vector3(HEADER_W, 0.75, 0.1), Vector3(0, y0 + 0.37, fz + 0.62), EmpireKit.MAIN)
	m.boxat(Vector3(HEADER_W + 0.04, 0.08, 0.12), Vector3(0, y0 + 0.72, fz + 0.62), EmpireKit.ACCENT)
	for sx: float in [-1.0, 1.0]:
		m.boxat(Vector3(0.08, 0.75, 1.3), Vector3(sx * hw, y0 + 0.37, fz), EmpireKit.MAIN)
		# (a divider: a point forward of each end, parting the stalks)
		var dv := Vector3(sx * hw, 0, 0)
		m.cyl(dv + Vector3(0, y0 + 0.08, fz - 1.3), dv + Vector3(0, y0 + 0.22, fz - 0.6), 0.015, 0.16, EmpireKit.HAZARD, 10)
		m.boxat(Vector3(0.24, 0.5, 0.65), dv + Vector3(0, y0 + 0.2, fz - 0.6), EmpireKit.MAIN)
	m.boxat(Vector3(HEADER_W - 0.1, 0.04, 0.12), Vector3(0, y0 + 0.02, fz - 0.62), EmpireKit.IRON)   # (the cutter bar)
	var k := 0
	var x := -hw + 0.2
	while x < hw - 0.1:   # (its knife's teeth)
		m.boxat(Vector3(0.05, 0.03, 0.14), Vector3(x, y0 + 0.02, fz - 0.74), EmpireKit.STEEL)
		x += 0.16
		k += 1
	m.boxat(Vector3(1.2, 0.5, 1.2), Vector3(0, dy - 0.3, -L * 0.5 + 0.2), EmpireKit.IRON)   # (the feeder, up into the hull)
	# The reel: a drum across over the trough's front on two arms from the bow, its bats round it.
	var rz := fz - 0.35
	var ry := y0 + 1.05
	for sx: float in [-1.0, 1.0]:
		m.cyl(Vector3(sx * (hw - 0.25), ry, rz), Vector3(sx * 0.9, dy + 0.15, -L * 0.5 + 0.9), 0.06, 0.06, EmpireKit.STEEL, 8)
	m.cyl(Vector3(-hw + 0.25, ry, rz), Vector3(hw - 0.25, ry, rz), 0.08, 0.08, EmpireKit.STEEL, 10)
	for i in 6:
		var a := TAU * i / 6.0
		var off := Vector3(0, cos(a), sin(a)) * 0.45
		m.cyl(Vector3(-hw + 0.3, ry, rz) + off, Vector3(hw - 0.3, ry, rz) + off, 0.03, 0.03, EmpireKit.ACCENT if i % 3 == 0 else EmpireKit.IRON, 6)
		for sx: float in [-0.66, 0.0, 0.66]:
			m.cyl(Vector3(sx * hw, ry, rz), Vector3(sx * hw, ry, rz) + off, 0.02, 0.02, EmpireKit.STEEL, 5, false)
	# The grain tank amidships: walls of the hull's colour, the accent's band, a grille on its open top.
	var tz0 := -0.6
	var tz1 := L * 0.5 - 1.6
	var tw := half(K, 0.5) - 0.3
	m.boxat(Vector3(tw * 2.0, 1.4, tz1 - tz0), Vector3(0, dy + 0.7, (tz0 + tz1) * 0.5), EmpireKit.MAIN)
	m.boxat(Vector3(tw * 2.0 + 0.04, 0.14, tz1 - tz0 + 0.04), Vector3(0, dy + 1.0, (tz0 + tz1) * 0.5), EmpireKit.ACCENT)
	m.boxat(Vector3(tw * 2.0 + 0.08, 0.06, tz1 - tz0 + 0.08), Vector3(0, dy + 1.42, (tz0 + tz1) * 0.5), EmpireKit.IRON)
	var gz := tz0 + 0.3
	while gz < tz1 - 0.2:
		m.boxat(Vector3(tw * 2.0 - 0.1, 0.04, 0.05), Vector3(0, dy + 1.46, gz), EmpireKit.STEEL)
		gz += 0.35
	# The auger: a tube from the tank's back corner folded forward along its port side, its spout down.
	var ab := Vector3(-tw - 0.15, dy + 1.25, tz1 - 0.2)
	var af := Vector3(-tw - 0.15, dy + 1.35, tz0 - 1.0)
	m.cyl(Vector3(-tw + 0.2, dy + 0.4, tz1 - 0.2), ab, 0.15, 0.15, EmpireKit.ACCENT, 10)
	m.cyl(ab, af, 0.14, 0.14, EmpireKit.ACCENT, 10)
	m.cyl(af, af + Vector3(0, -0.35, -0.1), 0.12, 0.1, EmpireKit.IRON, 8)
	m.boxat(Vector3(0.12, 0.5, 0.12), Vector3(-tw - 0.15, dy + 1.0, tz0 - 0.6), EmpireKit.STEEL)   # (its rest)
	# Sacks of grain on the deck by the tank: the harvest, ready for the farm.
	for i in 2:
		EmpireKit.crate(m, Vector3(tw - 0.2 - i * 0.6, dy, tz1 + 0.5), Vector3(0.5, 0.42, 0.45), false, rng.randf_range(-0.15, 0.15))
	deck["header"] = {"z": fz, "w": hw}


## The sprayer's: its tank a drum lying along it amidships (bands of the accent, a filler cap), the boom mast astern
## and the booms out either side high over the rows (a truss each, nozzles along it every half metre).
static func _sprayer(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary, _rng: RandomNumberGenerator) -> void:
	var L := float(K["len"])
	var dy := float(deck["y"])
	var tr := 0.6
	var tz0 := -0.2
	var tz1 := L * 0.5 - 0.9
	var ty := dy + tr + 0.08
	for sz: float in [tz0 + 0.3, tz1 - 0.3]:   # (its cradles)
		m.boxat(Vector3(1.1, 0.25, 0.2), Vector3(0, dy + 0.12, sz), EmpireKit.STEEL)
	m.cyl(Vector3(0, ty, tz0), Vector3(0, ty, tz1), tr, tr, EmpireKit.MAIN, 18)
	m.cyl(Vector3(0, ty, tz0 - 0.12), Vector3(0, ty, tz0), tr * 0.8, tr, EmpireKit.MAIN, 18, false)
	for f: float in [0.25, 0.75]:
		var bz := lerpf(tz0, tz1, f)
		m.cyl(Vector3(0, ty, bz - 0.06), Vector3(0, ty, bz + 0.06), tr + 0.03, tr + 0.03, EmpireKit.ACCENT, 18, false)
	m.cyl(Vector3(0, ty + tr - 0.05, (tz0 + tz1) * 0.5), Vector3(0, ty + tr + 0.15, (tz0 + tz1) * 0.5), 0.14, 0.14, EmpireKit.IRON, 10)
	# The boom mast astern, the booms out either side at BOOM_Y over the deck: a truss each, nozzles down from it.
	var mz := L * 0.5 - 0.35
	var by := dy + BOOM_Y
	for sx: float in [-1.0, 1.0]:
		m.cyl(Vector3(sx * 0.55, dy, mz), Vector3(sx * 0.55, by + 0.1, mz), 0.06, 0.05, EmpireKit.STEEL, 8)
	m.boxat(Vector3(1.3, 0.14, 0.14), Vector3(0, by, mz), EmpireKit.MAIN)
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * 0.6, by, mz)
		var b := Vector3(sx * (0.6 + BOOM), by, mz)
		m.cyl(a, b, 0.05, 0.035, EmpireKit.STEEL, 6)
		m.cyl(a + Vector3(0, 0.35, 0), b + Vector3(0, 0.05, 0), 0.025, 0.02, EmpireKit.STEEL, 6)
		var k := 0
		var x := 0.9
		while x < 0.6 + BOOM - 0.05:
			var p := Vector3(sx * x, by, mz)
			if k % 2 == 0:   # (the truss's struts)
				m.cyl(p, p + Vector3(sx * 0.5, 0.35 * (1.0 - (x - 0.6) / BOOM), 0), 0.015, 0.015, EmpireKit.STEEL, 4, false)
			m.cyl(p, p + Vector3(0, -0.22, 0), 0.02, 0.018, EmpireKit.IRON, 5)
			x += 0.5
			k += 1
		m.boxat(Vector3(0.12, 0.12, 0.12), b, EmpireKit.HAZARD)
	deck["booms"] = {"y": by - 0.22, "z": mz, "x0": 0.9, "x1": 0.6 + BOOM}


## The loader's: its bed (a frame of steel rails on the deck a container stands on, its length along the loader), a clamp
## at each corner (its jaw up where a container's corner casting sits), the hazard bands on the bed's ends, a headboard
## between the bed and the helm (a ladder of bars, the accent's top rail), a coil of strap on it. deck["bed"]: {y (a
## container's bottom), z (its middle)}.
static func _loader(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary) -> void:
	var dy := float(deck["y"])
	var csz: Vector3 = BOX.SIZE
	var hz := csz.z * 0.5
	var hx := csz.x * 0.5
	var by := dy + 0.12
	for sx: float in [-1.0, 1.0]:   # (its two long rails, its cross members)
		m.boxat(Vector3(0.18, 0.12, csz.z + 0.3), Vector3(sx * (hx - 0.12), dy + 0.06, BED_Z), EmpireKit.STEEL)
	for f: float in [-1.0, -0.33, 0.33, 1.0]:
		m.boxat(Vector3(csz.x - 0.1, 0.1, 0.16), Vector3(0, dy + 0.05, BED_Z + f * (hz - 0.08)), EmpireKit.IRON)
	for sz: float in [-1.0, 1.0]:   # (the clamps at its corners, the hazard band along each end)
		m.boxat(Vector3(csz.x + 0.06, 0.04, 0.14), Vector3(0, dy + 0.12, BED_Z + sz * (hz + 0.1)), EmpireKit.HAZARD)
		for sx: float in [-1.0, 1.0]:
			var c := Vector3(sx * (hx - 0.1), by, BED_Z + sz * (hz - 0.1))
			m.boxat(Vector3(0.3, 0.16, 0.3), c + Vector3(0, -0.02, 0), EmpireKit.IRON)
			m.boxat(Vector3(0.12, 0.14, 0.12), c + Vector3(0, 0.12, 0), EmpireKit.ACCENT)
	# The headboard: two posts, bars across, the accent's top rail - the container's end kept off the helm.
	var zh := BED_Z + hz + 0.4
	var top := by + 2.0
	for sx: float in [-1.0, 1.0]:
		m.boxat(Vector3(0.12, top - dy, 0.12), Vector3(sx * (hx + 0.02), (dy + top) * 0.5, zh), EmpireKit.STEEL)
	var yb := dy + 0.4
	while yb < top - 0.2:
		m.boxat(Vector3(csz.x + 0.04, 0.07, 0.06), Vector3(0, yb, zh), EmpireKit.STEEL)
		yb += 0.42
	m.boxat(Vector3(csz.x + 0.16, 0.12, 0.14), Vector3(0, top, zh), EmpireKit.ACCENT)
	m.cyl(Vector3(-0.5, top - 0.35, zh + 0.12), Vector3(-0.5, top - 0.15, zh + 0.12), 0.16, 0.16, EmpireKit.IRON, 10)
	deck["bed"] = {"y": by, "z": BED_Z}


## The hover pads (a housing under the hull each, its face lit down) and the thruster pods at its stern quarters (a
## nacelle on a pylon each, the accent's ring, a grille, a blue throat).
static func _pads_and_pods(m: EmpireKit.Mesher, K: Dictionary) -> void:
	var L := float(K["len"])
	var hv := float(K["hover"])
	var pr := float(K["pad_r"])
	for p: Array in K["pads"]:
		var c := Vector3(float(p[0]) * float(K["beam"]) * 0.5, hv, float(p[1]) * L)
		m.cyl(c + Vector3(0, 0.02, 0), c + Vector3(0, 0.14, 0), pr + 0.07, pr + 0.1, EmpireKit.IRON, 16)
		m.cyl(c + Vector3(0, -0.02, 0), c + Vector3(0, 0.03, 0), pr + 0.05, pr + 0.05, EmpireKit.STEEL, 16, false)
		m.tone = EmpireKit.LAMP_BLUE
		m.disc(c + Vector3(0, -0.022, 0), Vector3.DOWN, Vector3.FORWARD, pr, EmpireKit.LAMP, 16)
		m.tone = 0.0
	var P: Array = K["pods"]
	var r := float(P[4])
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * float(P[0]), float(P[1]), float(P[2]) * L)
		var b := Vector3(sx * float(P[0]), float(P[1]), float(P[3]) * L)
		m.cyl(a - Vector3(0, 0, 0.22), a, r * 0.45, r, EmpireKit.MAIN, 14)
		m.cyl(a, b, r, r * 0.9, EmpireKit.MAIN, 14, false)
		m.cyl(b - Vector3(0, 0, 0.4), b - Vector3(0, 0, 0.28), r + 0.02, r + 0.02, EmpireKit.ACCENT, 14, false)
		m.cyl(b, b + Vector3(0, 0, 0.05), r * 0.9, r * 0.75, EmpireKit.IRON, 14, false)
		m.tone = EmpireKit.LAMP_BLUE
		m.disc(b + Vector3(0, 0, 0.03), Vector3.BACK, Vector3.UP, r * 0.62, EmpireKit.LAMP, 16)
		m.tone = 0.0
		m.boxat(Vector3(0.1, 0.09, (b.z - a.z) + 0.2), Vector3(sx * (float(P[0]) - r * 0.7), float(P[1]) + 0.07, (a.z + b.z) * 0.5 - 0.1), EmpireKit.STEEL)


## The light under it and astern (vertex colours: bright at the root, nothing at the tip - the barges' additive
## material, barge_meshes.gd): a cone from each pad down to the ground and a ring on it, a plume out of each pod; the
## tiller's tines lit where they cut, the sprayer's mist under its nozzles.
## (props_ec on: its shapes ECurve quads - props_ec.fx_*, the recorder put in `fx`.)
static func _glow(K: Dictionary, kind: String, fx := []) -> Array:
	var q: Variant = load(PEC).fx() if load(PEC).use_ec() else null
	if q != null:
		fx.append(q)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clear := Color(0, 0, 0, 0)
	var cone := func(a: Vector3, b: Vector3, ra: float, rb: float, ca: Color, seg := 12) -> void:
		if q != null:
			load(PEC).fx_cone(q, a, b, ra, rb, ca, seg)
			return
		var ax := (b - a).normalized()
		var side := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := ax.cross(side)
		for i in seg:
			var d0 := side * cos(TAU * i / seg) + up * sin(TAU * i / seg)
			var d1 := side * cos(TAU * (i + 1) / seg) + up * sin(TAU * (i + 1) / seg)
			for v: Array in [[a + d0 * ra, ca], [b + d0 * rb, clear], [a + d1 * ra, ca], [a + d1 * ra, ca], [b + d0 * rb, clear], [b + d1 * rb, clear]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	var ring := func(c: Vector3, r0: float, r1: float, col: Color) -> void:
		if q != null:
			load(PEC).fx_ring(q, c, r0, r1, col, 18)
			return
		var seg := 18
		for i in seg:
			var d0 := Vector3(cos(TAU * i / seg), 0, sin(TAU * i / seg))
			var d1 := Vector3(cos(TAU * (i + 1) / seg), 0, sin(TAU * (i + 1) / seg))
			var rm := (r0 + r1) * 0.5
			for v: Array in [[c + d0 * r0, clear], [c + d0 * rm, col], [c + d1 * r0, clear], [c + d1 * r0, clear], [c + d0 * rm, col], [c + d1 * rm, col],
					[c + d0 * rm, col], [c + d0 * r1, clear], [c + d1 * rm, col], [c + d1 * rm, col], [c + d0 * r1, clear], [c + d1 * r1, clear]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	var L := float(K["len"])
	var hv := float(K["hover"])
	var pr := float(K["pad_r"])
	for p: Array in K["pads"]:
		var x := float(p[0]) * float(K["beam"]) * 0.5
		var z := float(p[1]) * L
		var c := Vector3(x, hv - 0.03, z)
		cone.call(c, Vector3(x, 0.03, z), pr * 0.95, pr * 1.6, Color(GLOW.r * 0.8, GLOW.g * 0.8, GLOW.b, 0.75))
		cone.call(c, c + Vector3(0, -hv * 0.5, 0), pr * 0.6, pr * 0.25, Color(0.75, 0.9, 1.0, 1.0))
		ring.call(Vector3(x, 0.04, z), pr * 0.6, pr * 2.4, Color(GLOW.r * 0.45, GLOW.g * 0.5, GLOW.b * 0.55, 0.5))
	var P: Array = K["pods"]
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * float(P[0]), float(P[1]), float(P[3]) * L + 0.05)
		cone.call(a, a + Vector3(0, 0, 1.3), float(P[4]) * 0.6, float(P[4]) * 0.12, Color(GLOW.r, GLOW.g, GLOW.b, 0.95))
	match kind:
		"tiller":   # (each tine's tip lit where it cuts the soil)
			var bz := L * 0.5 + 0.55
			var bw := float(K["beam"]) * 0.5 + 0.2
			for i in 7:
				var x := lerpf(-bw, bw, float(i) / 6.0)
				ring.call(Vector3(x, 0.05, bz + 0.15), 0.02, 0.32, Color(0.5, 0.75, 1.0, 0.7))
		"sprayer":   # (a fine mist under each nozzle, pale)
			var by := deck_y(K) + BOOM_Y - 0.22
			var mz := L * 0.5 - 0.35
			for sx: float in [-1.0, 1.0]:
				var x := 0.9
				while x < 0.6 + BOOM - 0.05:
					cone.call(Vector3(sx * x, by, mz), Vector3(sx * x, by - 1.3, mz), 0.03, 0.4, Color(0.55, 0.65, 0.7, 0.22), 8)
					x += 0.5
	if q != null:
		return load(PEC).fx_arrays(q)
	return st.commit_to_arrays()
