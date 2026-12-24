extends RefCounted
## The farm vehicles' look (town_farms.gd drives them over a city's fields; farm_vehicle.gd is the node): the working
## machines of the land (land_dress.gd) - a wedge-nosed armoured chassis riding HOVER m over the ground on ducted lift
## fans at its corners (their faces lit an engine's blue, a cone of light down to the soil, a ring on it), pushed by jets
## over its stern (blue throats, plumes of light), the accent's plates along its flanks, the empire's roundel at the bow,
## a cab of thick pillars and glass round the helm console (lit screens, a lip of light) the farmer stands at, running
## lights, a bar of work lamps - in EmpireKit's zones, the empire's material. Each kind its work at a glance:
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
		"pads": [[-0.96, -0.27], [0.96, -0.27], [-0.96, 0.3], [0.96, 0.3]], "pad_r": 0.4,
		"pods": [0.98, 1.5, 0.27, 0.46, 0.2], "helm": 0.28, "title": "hover tiller"},
	"harvester": {"len": 9.5, "beam": 3.2, "hover": 0.95, "hull_h": 0.6, "bow": 0.18,
		"pads": [[-0.95, -0.3], [0.95, -0.3], [-0.95, 0.04], [0.95, 0.04], [-0.95, 0.36], [0.95, 0.36]], "pad_r": 0.5,
		"pods": [1.3, 2.05, 0.34, 0.49, 0.27], "helm": -0.26, "title": "hover harvester"},
	"sprayer": {"len": 6.8, "beam": 2.2, "hover": 0.7, "hull_h": 0.5, "bow": 0.28,
		"pads": [[-1.0, -0.25], [1.0, -0.25], [-1.0, 0.3], [1.0, 0.3]], "pad_r": 0.42,
		"pods": [1.0, 1.65, 0.28, 0.46, 0.19], "helm": -0.2, "title": "hover sprayer"},
	"loader": {"len": 7.4, "beam": 2.7, "hover": 0.6, "hull_h": 0.5, "bow": 0.2,
		"pads": [[-0.95, -0.31], [0.95, -0.31], [-0.95, 0.0], [0.95, 0.0], [-0.95, 0.31], [0.95, 0.31]], "pad_r": 0.4,
		"pods": [1.16, 1.56, 0.33, 0.48, 0.21], "helm": 0.36, "title": "hover loader"},
}
const BOX := preload("res://scripts/world/looks/container_look.gd")
const BED_Z := -0.95           # m: a loader's bed's middle (its container's - its length along the loader)
const CANOPY := 2.15           # m: the cab's roof over the deck
const BOOM := 3.4              # m: a sprayer's boom out from its side
const BOOM_Y := 2.2            # m over the deck: the booms (high over the vines)
const HEADER_W := 5.2          # m: a harvester's header across
const GLOW := Color(0.4, 0.72, 1.0)
## (Spline cages - props_ec.gd, always) Its ECM's layers: one body (nothing on it moves).
const DRESS := "res://scripts/world/looks/hover_dress.gd"   # (the hover craft's tanks and engines)
const LAND := "res://scripts/world/looks/land_dress.gd"     # (the land's own: chassis, lift fans, cab)
const WAIST := 0.66            # the chassis' half width between its fans, a share of the beam's half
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


## The chassis' half width at `z`: a waist between its fans, its nose cut in at the corners, its stern squared.
static func half(K: Dictionary, z: float) -> float:
	var L := float(K["len"])
	var u := clampf((z + L * 0.5) / L, 0.0, 1.0)
	return float(K["beam"]) * 0.5 * WAIST * (0.8 + 0.2 * clampf(u / 0.1, 0.0, 1.0)) * (0.92 + 0.08 * clampf((1.0 - u) / 0.05, 0.0, 1.0))


## The chassis (a chamfered loft, its nose a wedge under the deck), its armour between the fans, the bumper and its lights,
## the roundel on its nose, its deck's floor with grip bars: the deck's numbers {y, half, top, helm}.
static func _hull(m: EmpireKit.Mesher, K: Dictionary) -> Dictionary:
	var L := float(K["len"])
	var dy := deck_y(K)
	var hv := float(K["hover"])
	var hh := float(K["hull_h"])
	var LD := load(LAND) as GDScript
	var secs: Array = []
	for u: float in [0.0, 0.05, 0.1, 0.22, 0.5, 0.78, 0.95, 1.0]:
		var z := -L * 0.5 + u * L
		var rake := pow(clampf(1.0 - u / 0.22, 0.0, 1.0), 1.5)
		secs.append([z, half(K, z), dy - 0.012 - (0.12 * hh if u == 0.0 else 0.0), hv + 0.02 + rake * hh * 0.42 + (0.2 * hh if u == 1.0 else 0.0), 0.1])
	var F := load("res://scripts/world/looks/soft_form.gd") as GDScript
	F.body(m, secs, [EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN], 4.6, 18)   # (one smooth hull, its nose the accent's)
	for sx: float in [-1.0, 1.0]:   # (the deck's edge: a roll following the hull)
		var pts: Array = []
		for u: float in [0.015, 0.05, 0.1, 0.4, 0.7, 0.95, 0.99]:
			pts.append(Vector3(sx * (half(K, -L * 0.5 + u * L) - 0.05), dy - 0.02, -L * 0.5 + u * L))
		F.tube(m, pts, 0.055, EmpireKit.STEEL, 8, 2)
	var gaps: Array = []
	var fz: Array = []
	for p: Array in K["pads"]:
		if float(p[0]) > 0.0:
			fz.append(float(p[1]) + 0.5)
	var e := float(K["pad_r"]) * 1.36 / L
	for i in fz.size() - 1:
		if float(fz[i + 1]) - float(fz[i]) - e * 2.0 > 0.04:
			gaps.append([float(fz[i]) + e, float(fz[i + 1]) - e])
	var hf := func(z: float) -> float: return half(K, z)
	LD.chassis(m, hf, L, dy, hh, gaps, K["title"] != "hover harvester")
	LD.stern(m, half(K, L * 0.5 - 0.02), dy, hh, L * 0.5)
	for sx: float in [-1.0, 1.0]:   # (the roundel: on a shield standing on the nose's flank)
		var ez := -L * 0.5 + L * (float(fz[0]) - e) * 0.62
		var ex := sx * (half(K, ez) + 0.05)
		m.boxat(Vector3(0.08, hh * 0.86, minf(0.5, L * 0.08)), Vector3(ex - sx * 0.02, dy - hh * 0.4, ez), EmpireKit.ACCENT)
		m.disc(Vector3(ex + sx * 0.024, dy - hh * 0.4, ez), Vector3(sx, 0, 0), Vector3.UP, hh * 0.34, EmpireKit.ROUNDEL, 20)
	var z0 := -L * 0.5 + L * 0.08
	var z1 := L * 0.5 - 0.2
	var tab: Array = []
	var steps := 8
	for i in steps + 1:
		var z := lerpf(z0, z1, float(i) / steps)
		tab.append([z, maxf(half(K, z) - 0.1, 0.2)])
	for i in steps:
		var za: float = tab[i][0]
		var zb: float = tab[i + 1][0]
		var wa: float = tab[i][1]
		var wb: float = tab[i + 1][1]
		m.quad(Vector3(-wa, dy + 0.005, za), Vector3(wa, dy + 0.005, za), Vector3(wb, dy + 0.005, zb), Vector3(-wb, dy + 0.005, zb), EmpireKit.STEEL, Vector3(0, dy - 1.0, (za + zb) * 0.5))
	var z := z0 + 0.3
	while z < z1 - 0.2:
		m.boxat(Vector3((half(K, z) - 0.16) * 2.0, 0.015, 0.05), Vector3(0, dy + 0.012, z), EmpireKit.IRON)
		z += 0.55
	return {"y": dy, "half": tab, "z0": z0, "z1": z1, "top": dy + CANOPY + 0.2, "helm": {}}


## A cab's numbers: [half width, its front, its back].
static func _cab(K: Dictionary) -> Array:
	var hz := float(K["helm"]) * float(K["len"])
	return [clampf(half(K, hz) + 0.05, 0.8, 0.95), hz - 0.85, hz + 0.7]


## The helm: the console (the barge's - a pedestal, its top lying back to the farmer, three lit screens, a lip of
## light) in its cab (land_dress.gd), the beacon on its roof, running lights fore.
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
		m.panel(Vector3(f * 0.28, dy + 0.975, cz + 0.04), sb * Vector3(0.11, 0, 0), sb * Vector3(0, 0, 0.15), EmpireKit.SCREEN, sb * Vector3.UP, EmpireKit.scr(EmpireKit.SCR.RADAR))
	m.tone = EmpireKit.LAMP_BLUE
	m.boxat(Vector3(0.8, 0.025, 0.03), Vector3(0, dy + 0.88, cz + 0.2), EmpireKit.LAMP)
	m.tone = 0.0
	deck["helm"] = {"at": Vector3(0, dy, hz), "face": Vector3(0, 0, -1)}
	var cb := _cab(K)   # (the cab round it: its back open, to step in and out)
	(load(LAND) as GDScript).cab(m, cb[0], cb[1], cb[2], dy, dy + CANOPY)
	# The beacon on its roof, the empire's; running lights on the fore fans' fenders (red to port, green to starboard).
	var top := dy + CANOPY + 0.17
	m.cyl(Vector3(float(cb[0]) * 0.7, top - 0.05, float(cb[2]) - 0.25), Vector3(float(cb[0]) * 0.7, top + 0.05, float(cb[2]) - 0.25), 0.09, 0.08, EmpireKit.IRON, 10)
	m.tone = EmpireKit.LAMP_OWN
	m.cyl(Vector3(float(cb[0]) * 0.7, top + 0.05, float(cb[2]) - 0.25), Vector3(float(cb[0]) * 0.7, top + 0.17, float(cb[2]) - 0.25), 0.065, 0.05, EmpireKit.LAMP, 10)
	var p: Array = K["pads"][1]
	var bx := float(p[0]) * float(K["beam"]) * 0.5 + float(K["pad_r"]) * 0.7
	for sx: float in [-1.0, 1.0]:
		m.tone = EmpireKit.LAMP_RED if sx < 0.0 else EmpireKit.LAMP_GREEN
		m.boxat(Vector3(0.12, 0.06, 0.12), Vector3(sx * bx, float(K["hover"]) + float(K["hull_h"]) * 0.96 + 0.02, float(p[1]) * L - float(K["pad_r"]) * 0.95), EmpireKit.LAMP)
	m.tone = 0.0


## The tiller's: a seed hopper on its foredeck (lid, the accent's band), the toolbar astern on two arms, its tines
## hanging down to the soil (each a shank and a swept share), a spring at each.
static func _tiller(m: EmpireKit.Mesher, K: Dictionary, deck: Dictionary, rng: RandomNumberGenerator) -> void:
	var L := float(K["len"])
	var dy := float(deck["y"])
	var hz := -L * 0.5 + L * 0.27
	load(DRESS).tank(m, Vector3(0, dy, hz), Vector3(1.36, 0.78, 1.2), 3)
	m.cyl(Vector3(0, dy + 0.76, hz), Vector3(0, dy + 0.86, hz), 0.34, 0.3, EmpireKit.IRON, 14)
	EmpireKit.crate(m, Vector3(0.45, dy, hz + 0.95), Vector3(0.5, 0.4, 0.45), false, rng.randf_range(-0.1, 0.1))
	var bz := L * 0.5 + 0.55
	var bw := float(K["beam"]) * 0.5 + 0.35
	for sx: float in [-1.0, 1.0]:
		m.boxat(Vector3(0.12, 0.2, 0.9), Vector3(sx * 0.5, dy - 0.34, L * 0.5 + 0.12), EmpireKit.MAIN)
		m.cyl(Vector3(sx * 0.5, dy + 0.12, L * 0.5 - 0.15), Vector3(sx * 0.5, dy - 0.06, L * 0.5 + 0.24), 0.055, 0.055, EmpireKit.IRON, 8)   # (a ram on it)
		m.cyl(Vector3(sx * 0.5, dy - 0.06, L * 0.5 + 0.24), Vector3(sx * 0.5, dy - 0.26, bz), 0.03, 0.03, EmpireKit.STEEL, 8)
	m.boxat(Vector3(bw * 2.0, 0.16, 0.18), Vector3(0, dy - 0.38, bz), EmpireKit.STEEL)
	m.boxat(Vector3(bw * 2.0 + 0.04, 0.05, 0.2), Vector3(0, dy - 0.28, bz), EmpireKit.HAZARD)
	var nt := 7
	for i in nt:
		var x := lerpf(-bw + 0.15, bw - 0.15, float(i) / (nt - 1))
		var top := Vector3(x, dy - 0.45, bz)
		var foot := Vector3(x, 0.16, bz + 0.18)
		var knee := Vector3(x, lerpf(top.y, foot.y, 0.45), bz + 0.34)   # (a shank bowed back, its share a blade)
		m.cyl(top, knee, 0.045, 0.04, EmpireKit.STEEL, 6)
		m.cyl(knee, foot, 0.04, 0.03, EmpireKit.STEEL, 6)
		m.box(Vector3(0.2, 0.025, 0.26), Transform3D(Basis(Vector3.RIGHT, -0.5), foot + Vector3(0, -0.03, -0.08)), EmpireKit.MAIN)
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
	# The trough: its floor, its back wall leaning over it with ribs, a throat of armour up into the nose.
	var LD := load(LAND) as GDScript
	m.boxat(Vector3(HEADER_W, 0.08, 1.3), Vector3(0, y0, fz), EmpireKit.STEEL)
	m.box(Vector3(HEADER_W, 0.86, 0.1), Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(0, y0 + 0.42, fz + 0.62)), EmpireKit.MAIN)
	m.cyl(Vector3(-hw, y0 + 0.86, fz + 0.68), Vector3(hw, y0 + 0.86, fz + 0.68), 0.075, 0.075, EmpireKit.ACCENT, 8)
	for i in 9:
		m.box(Vector3(0.07, 0.8, 0.09), Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(lerpf(-hw + 0.3, hw - 0.3, i / 8.0), y0 + 0.42, fz + 0.71)), EmpireKit.STEEL)
	m.cyl(Vector3(-hw + 0.1, y0 + 0.24, fz + 0.3), Vector3(hw - 0.1, y0 + 0.24, fz + 0.3), 0.09, 0.09, EmpireKit.STEEL, 8)   # (the screw that gathers the grain in, its flights)
	for i in 16:
		var fx := lerpf(-hw + 0.25, hw - 0.25, i / 15.0)
		m.box(Vector3(0.02, 0.36, 0.36), Transform3D(Basis(Vector3.RIGHT, i * 0.8) * Basis(Vector3.BACK, 0.35 * signf(fx)), Vector3(fx, y0 + 0.24, fz + 0.3)), EmpireKit.HAZARD if i in [7, 8] else EmpireKit.STEEL)
	LD.block(m, [[fz + 0.6, 0.0, 0.85, y0 + 0.78, y0 + 0.02, 0.1], [-L * 0.5 - 0.02, 0.0, 0.72, dy - 0.02, dy - 0.56, 0.1], [-L * 0.5 + 0.4, 0.0, 0.7, dy + 0.02, dy - 0.56, 0.1]],
		func(_k: int, f: int) -> int: return EmpireKit.IRON if f in [3, 4, 5] else (EmpireKit.STEEL if f == 0 else EmpireKit.MAIN))
	for sx: float in [-1.0, 1.0]:
		# (its end: a shield of armour swept forward into the divider's point, low where it parts the stalks)
		LD.block(m, [[fz - 1.45, sx * hw, 0.015, y0 + 0.02, y0 - 0.02, 0.005], [fz - 1.05, sx * (hw + 0.02), 0.09, y0 + 0.26, y0 - 0.06, 0.04], [fz - 0.45, sx * (hw + 0.04), 0.13, y0 + 0.62, y0 - 0.06, 0.06],
			[fz + 0.2, sx * (hw + 0.04), 0.13, y0 + 0.92, y0 - 0.04, 0.06], [fz + 0.78, sx * (hw + 0.02), 0.09, y0 + 0.86, y0 + 0.04, 0.05]],
			func(k: int, f: int) -> int: return EmpireKit.HAZARD if k == 0 else (EmpireKit.ACCENT if f in [0, 1, 7] else EmpireKit.MAIN))
		m.tone = EmpireKit.LAMP_WHITE
		m.disc(Vector3(sx * hw * 0.8, y0 + 0.98, fz + 0.585), Vector3.FORWARD, Vector3.UP, 0.07, EmpireKit.LAMP, 12)
		m.tone = 0.0
		m.boxat(Vector3(0.24, 0.2, 0.14), Vector3(sx * hw * 0.8, y0 + 0.98, fz + 0.665), EmpireKit.IRON)
		m.cyl(Vector3(sx * 0.98, dy - 0.32, -L * 0.5 + 0.3), Vector3(sx * 1.0, y0 + 0.6, fz + 0.72), 0.07, 0.07, EmpireKit.IRON, 8)   # (the rams that lift it)
	m.boxat(Vector3(HEADER_W - 0.1, 0.04, 0.12), Vector3(0, y0 + 0.02, fz - 0.62), EmpireKit.IRON)   # (the cutter bar)
	var x := -hw + 0.2
	while x < hw - 0.1:   # (its knife's teeth)
		m.cyl(Vector3(x, y0 + 0.02, fz - 0.66), Vector3(x, y0 + 0.01, fz - 0.86), 0.035, 0.006, EmpireKit.STEEL, 4, false)
		x += 0.2
	# The reel: a drum across over the trough's front on two arms from the header's back, its six bats round it - each a
	# blade with fingers hanging from it - a wheel of spokes at each end.
	var rz := fz - 0.35
	var ry := y0 + 1.05
	for sx: float in [-1.0, 1.0]:
		_arm(m, Vector3(sx * (hw - 0.12), y0 + 0.86, fz + 0.66), Vector3(sx * (hw - 0.12), ry + 0.34, fz + 0.2), 0.055)
		_arm(m, Vector3(sx * (hw - 0.12), ry + 0.34, fz + 0.2), Vector3(sx * (hw - 0.12), ry, rz), 0.05)
	m.cyl(Vector3(-hw + 0.1, ry, rz), Vector3(hw - 0.1, ry, rz), 0.075, 0.075, EmpireKit.STEEL, 10)
	for i in 6:
		var an := TAU * i / 6.0 + 0.26
		var off := Vector3(0, cos(an), sin(an)) * 0.52
		m.box(Vector3(HEADER_W - 0.44, 0.12, 0.03), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, ry, rz) + off), EmpireKit.ACCENT if i % 2 == 0 else EmpireKit.STEEL)
		var tx := -hw + 0.4
		while tx < hw - 0.3:
			m.cyl(Vector3(tx, ry - 0.04, rz) + off, Vector3(tx, ry - 0.22, rz + 0.05) + off, 0.012, 0.006, EmpireKit.IRON, 3, false)
			tx += 0.4
		var nx := off.cross(Vector3.RIGHT).normalized()
		for wx: float in [-hw + 0.24, -hw * 0.33, hw * 0.33, hw - 0.24]:
			m.box(Vector3(0.03, 0.05, 0.5), Transform3D(Basis(Vector3.RIGHT, nx, off.normalized()), Vector3(wx, ry, rz) + off * 0.5), EmpireKit.STEEL)
	# The grain tank amidships: walls of the hull's colour, the accent's band, a grille on its open top.
	var tz0 := -0.6
	var tz1 := L * 0.5 - 1.6
	var tw := float(K["beam"]) * 0.5 - 0.42   # (out over its fans)
	load(DRESS).tank(m, Vector3(0, dy, (tz0 + tz1) * 0.5), Vector3(tw * 2.0, 1.42, tz1 - tz0), 5)
	m.boxat(Vector3(tw * 1.5, 0.06, (tz1 - tz0) * 0.74), Vector3(0, dy + 1.43, (tz0 + tz1) * 0.5), EmpireKit.IRON)
	var gz := tz0 + (tz1 - tz0) * 0.15
	while gz < tz1 - (tz1 - tz0) * 0.13:
		m.boxat(Vector3(tw * 1.5, 0.04, 0.05), Vector3(0, dy + 1.46, gz), EmpireKit.STEEL)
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
		EmpireKit.crate(m, Vector3(0.32 - i * 0.64, dy, tz1 + 0.5), Vector3(0.5, 0.42, 0.45), false, rng.randf_range(-0.15, 0.15))
	deck["header"] = {"z": fz, "w": hw}


static func _arm(m: EmpireKit.Mesher, a: Vector3, b: Vector3, t: float) -> void:
	m.cyl(a, b, t, t * 0.85, EmpireKit.MAIN, 6)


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
	for sx: float in [-1.0, 1.0]:   # (a sight glass low on each side, a pipe from the tank to the mast)
		m.boxat(Vector3(0.05, 0.34, 0.1), Vector3(sx * (tr + 0.02), ty, lerpf(tz0, tz1, 0.5)), EmpireKit.IRON)
		m.tone = EmpireKit.LAMP_BLUE
		m.boxat(Vector3(0.03, 0.26, 0.05), Vector3(sx * (tr + 0.045), ty - 0.02, lerpf(tz0, tz1, 0.5)), EmpireKit.LAMP)
		m.tone = 0.0
		m.cyl(Vector3(sx * 0.3, ty + 0.2, tz1), Vector3(sx * 0.42, ty + 0.35, L * 0.5 - 0.42), 0.05, 0.05, EmpireKit.ACCENT, 8)
	m.disc(Vector3(0, ty, tz1 + 0.006), Vector3.BACK, Vector3.UP, tr * 0.62, EmpireKit.ROUNDEL, 20)
	# The boom mast astern, the booms out either side at BOOM_Y over the deck: a truss each, nozzles down from it.
	var mz := L * 0.5 - 0.35
	var by := dy + BOOM_Y
	for sx: float in [-1.0, 1.0]:
		m.cyl(Vector3(sx * 0.55, dy, mz), Vector3(sx * 0.55, by + 0.1, mz), 0.06, 0.05, EmpireKit.STEEL, 8)
	m.boxat(Vector3(1.3, 0.16, 0.16), Vector3(0, by, mz), EmpireKit.MAIN)
	m.boxat(Vector3(1.0, 0.05, 0.05), Vector3(0, dy + 1.3, mz), EmpireKit.STEEL)
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * 0.6, by, mz)
		var b := Vector3(sx * (0.6 + BOOM), by, mz)
		m.cyl(a, b, 0.07, 0.045, EmpireKit.MAIN, 6)
		m.cyl(a + Vector3(0, 0.35, 0), b + Vector3(0, 0.05, 0), 0.04, 0.03, EmpireKit.STEEL, 6)
		m.boxat(Vector3(0.2, 0.56, 0.22), a + Vector3(sx * 0.02, 0.14, 0), EmpireKit.ACCENT)   # (its hinge)
		var k := 0
		var x := 0.9
		while x < 0.6 + BOOM - 0.05:
			var p := Vector3(sx * x, by, mz)
			if k % 2 == 0:   # (the truss's struts)
				m.cyl(p, p + Vector3(sx * 0.5, 0.35 * (1.0 - (x - 0.6) / BOOM), 0), 0.022, 0.022, EmpireKit.STEEL, 4, false)
			m.cyl(p, p + Vector3(0, -0.16, 0), 0.022, 0.02, EmpireKit.IRON, 5)
			m.cyl(p + Vector3(0, -0.16, 0), p + Vector3(0, -0.22, 0), 0.02, 0.05, EmpireKit.GOLD, 6)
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
	for sx: float in [-1.0, 1.0]:   # (armour low on it, a brace back to the deck each side, a lamp on its corner)
		m.boxat(Vector3(0.62, 0.62, 0.05), Vector3(sx * 0.72, dy + 0.36, zh - 0.01), EmpireKit.MAIN)
		m.cyl(Vector3(sx * (hx + 0.02), top - 0.5, zh), Vector3(sx * (hx - 0.24), dy, zh + 0.5), 0.05, 0.05, EmpireKit.STEEL, 6)
		m.tone = EmpireKit.LAMP_OWN
		m.boxat(Vector3(0.12, 0.1, 0.12), Vector3(sx * (hx + 0.02), top + 0.1, zh), EmpireKit.LAMP)
		m.tone = 0.0
	m.cyl(Vector3(-0.5, top - 0.35, zh + 0.12), Vector3(-0.5, top - 0.15, zh + 0.12), 0.16, 0.16, EmpireKit.IRON, 10)
	deck["bed"] = {"y": by, "z": BED_Z}


## The lift fans at its corners and the jets over its stern quarters (a nacelle on two pylons each, the accent's ring,
## a blue throat).
static func _pads_and_pods(m: EmpireKit.Mesher, K: Dictionary) -> void:
	var L := float(K["len"])
	var hv := float(K["hover"])
	var pr := float(K["pad_r"])
	for p: Array in K["pads"]:
		var c := Vector3(float(p[0]) * float(K["beam"]) * 0.5, hv, float(p[1]) * L)
		(load(LAND) as GDScript).fan(m, c, pr, float(K["hull_h"]) * 0.9, signf(c.x) * half(K, c.z))
	var P: Array = K["pods"]
	var r := float(P[4])
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * float(P[0]), float(P[1]), float(P[2]) * L)
		var b := Vector3(sx * float(P[0]), float(P[1]), float(P[3]) * L)
		load(DRESS).pod(m, a, b, r, sx)
		var hx := half(K, a.z) - 0.1   # (its pylon: up and out from the deck's edge)
		var dy := deck_y(K)
		for k: float in [0.2, 0.7]:
			var pz := lerpf(a.z, b.z, k)
			m.quad(Vector3(sx * hx, dy - 0.05, pz - 0.12), Vector3(sx * hx, dy - 0.05, pz + 0.16), Vector3(sx * float(P[0]), float(P[1]), pz + 0.1), Vector3(sx * float(P[0]), float(P[1]), pz - 0.1), EmpireKit.STEEL, Vector3(sx * 9.0, 0, pz))
			m.quad(Vector3(sx * (hx + 0.12), dy - 0.05, pz - 0.12), Vector3(sx * (hx + 0.12), dy - 0.05, pz + 0.16), Vector3(sx * (float(P[0]) + 0.05), float(P[1]), pz + 0.1), Vector3(sx * (float(P[0]) + 0.05), float(P[1]), pz - 0.1), EmpireKit.STEEL, Vector3(0, 9.0, pz))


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
	var cb := _cab(K)
	for g: Array in (load(LAND) as GDScript).panes(cb[0], cb[1], cb[2], deck_y(K), deck_y(K) + CANOPY):   # (the cab's glass: a sheen, brighter to its head)
		var lo := Color(0.012, 0.018, 0.024, 1.0)
		var hi := Color(0.055, 0.075, 0.095, 1.0)
		if q != null:
			q.group()
			load(PEC)._fx_face(q, g, [lo, lo, hi, hi], q.smooth_group())
			continue
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(lo if i < 2 else hi)
			st.add_vertex(g[i])
	var P: Array = K["pods"]
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * float(P[0]), float(P[1]), float(P[3]) * L + 0.05)
		cone.call(a, a + Vector3(0, 0, 1.6), float(P[4]) * 0.6, float(P[4]) * 0.12, Color(GLOW.r, GLOW.g, GLOW.b, 0.95))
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
