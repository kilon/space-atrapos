extends RefCounted
## The weapons of the arms on foot (Gear.FOOT's weapon slot: what EquipRig puts in a hand) - each an asset of its own,
## made here by code: bolt_pistol, plasma_pistol, marksman_rifle (guns), labrys, storm_labrys (double axes), dory_spear,
## lightning_spear. Every one on its own skeleton (BONES): "grip" - its root, where it's held: the wearer's "gun" bone at
## run time (Y the barrel / haft, Z its top, the grip at the origin) - and a bone for each moving piece (a pistol's
## slide, the plasma coil, the rifle's stock, magazine, barrel and scope, an axe's or a spear's head), with clips of its
## own where they make sense (CLIPS: fire, charge, reload, fold) - pose(item, clip, t). Its pieces' meshes in its own
## space at rest (each tagged with its bone, "piece"); EquipRig rides them all on the wearer's "gun" bone (EquipmentLook
## asks here for its weapons). Physically based in pbr_vc's vertex format (EquipmentLook's Mesher and materials).
## Morpheas: Weapons > each one (MorpheasAdaptersWorld._arm: its skeleton, its clips). Loaded by path (no class name).
## build(seed, params) - params: item - returns {parts: [{bone: "gun", piece, arrays, field: false}], span: [haft's
## lowest, highest] (along Y), muzzle (a gun's), bones: {piece: [parent, pivot]}}.

const EQ := preload("res://scripts/world/looks/equipment_look.gd")

const ITEMS := ["bolt_pistol", "plasma_pistol", "marksman_rifle", "labrys", "storm_labrys", "dory_spear", "lightning_spear"]
const ROOT := "grip"
## (Spline cages - props_ec.gd, always) Its ECM's layers: the grip (its root piece) the body, each moving piece its own.
const LAYERS := [["body", "Grip"], ["part:gun.*", "Pieces"]]
const SOCKET := "gun"
## Each weapon's bones but the root: piece -> [parent, pivot (its space: x its side, y the barrel / haft, z its top)].
const BONES := {
	"bolt_pistol": {"gun.slide": [ROOT, Vector3(0, 0.06, 0.075)]},
	"plasma_pistol": {"gun.coil": [ROOT, Vector3(0, 0.05, 0.08)]},
	"marksman_rifle": {"gun.stock": [ROOT, Vector3(0.022, -0.09, 0.035)], "gun.mag": [ROOT, Vector3(0, 0.16, 0.04)],
		"gun.barrel": [ROOT, Vector3(0, 0.27, 0.065)], "gun.scope": [ROOT, Vector3(0, 0.12, 0.112)]},
	"labrys": {"gun.head": [ROOT, Vector3(0, 0.66, 0)]},
	"storm_labrys": {"gun.head": [ROOT, Vector3(0, 0.66, 0)]},
	"dory_spear": {"gun.head": [ROOT, Vector3(0, 1.0, 0)]},
	"lightning_spear": {"gun.head": [ROOT, Vector3(0, 1.0, 0)]},
}
## Each weapon's clips: name -> [length (s), loops].
const CLIPS := {
	"bolt_pistol": {"fire": [0.35, false]},
	"plasma_pistol": {"charge": [1.2, true]},
	"marksman_rifle": {"reload": [1.4, false], "fold": [1.2, false]},
}
## The labrys's blades (m, along the haft from the grip / out from it): their middle, half their height at the
## horns, how far out the horns reach, how far the edge bulges past them.
const BLADE_MID := 0.66
const BLADE_HALF := 0.21
const BLADE_OUT := 0.26
const BLADE_BULGE := 0.07
## (Their own materials beside EquipmentLook's: [colour, metal, roughness, glow, slot])
const GRAPHITE := [Color(0.33, 0.36, 0.40), 0.75, 0.38, 0.0, 0]     # (machined, bead-blasted)
const COMPOSITE := [Color(0.20, 0.215, 0.235), 0.1, 0.5, 0.0, 0]    # (moulded stocks and handguards)
const RUBBER := [Color(0.075, 0.08, 0.09), 0.0, 0.78, 0.0, 0]
const BORE := [Color(0.01, 0.01, 0.012), 0.2, 0.9, 0.0, 0]
const GLASS := [Color(0.10, 0.22, 0.20), 0.6, 0.08, 0.25, 0]
const CORE := [Color(1.0, 0.45, 0.12), 0.0, 0.25, 3.0, 0]           # (the plasma itself)
const SLIDE_BACK := 0.035      # m: a bolt pistol's slide thrown back by a shot
const MAG_DROP := 0.12         # m: the rifle's magazine out
const STOCK_FOLD := 175.0      # degrees: the rifle's stock swung forward along its side


## A weapon's pieces. params: item.
static func build(_seed: int = 0, params: Dictionary = {}) -> Dictionary:
	var item := str(params.get("item", "labrys"))
	var out := {"parts": [], "span": [0.0, 0.0], "muzzle": Vector3.ZERO, "bones": BONES.get(item, {})}
	var ms := {}
	match item:
		"bolt_pistol", "plasma_pistol", "marksman_rifle":
			_gun(out, ms, item)
		"labrys", "storm_labrys":
			_labrys(out, ms, item)
		"dory_spear", "lightning_spear":
			_spear(out, ms, item)
	for piece in ms:
		out["parts"].append({"bone": SOCKET, "piece": piece, "arrays": (ms[piece] as EQ.Mesher).arrays(), "field": false, "ec": ms[piece]})
	return EQ.ec_finish(out, item)   # (ECurve cages - props_ec: its ECM, "model": the root the body, each moving piece its layer)


static func has_look(kind: String) -> bool:
	return kind in ITEMS


## Clip `clip` of `item` at `t` (s): {bone: its place against its parent}; the bones it doesn't move at rest.
static func pose(item: String, clip: String, t: float) -> Dictionary:
	var bones: Dictionary = BONES.get(item, {})
	var len_s := float(CLIPS.get(item, {}).get(clip, [1.0])[0])
	var u := clampf(t / len_s, 0.0, 1.0)
	match [item, clip]:
		["bolt_pistol", "fire"]:
			var d := smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.25, 1.0, u))
			return {"gun.slide": Transform3D(Basis.IDENTITY, bones["gun.slide"][1] - Vector3(0, SLIDE_BACK * d, 0))}
		["plasma_pistol", "charge"]:
			return {"gun.coil": Transform3D(Basis(Vector3(0, 1, 0), u * TAU), bones["gun.coil"][1])}
		["marksman_rifle", "reload"]:
			var d := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.6, 0.9, u))
			return {"gun.mag": Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(-8.0) * d), bones["gun.mag"][1] + Vector3(0, 0.015, -MAG_DROP) * d)}
		["marksman_rifle", "fold"]:
			var d := smoothstep(0.0, 1.0, u)
			return {"gun.stock": Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(STOCK_FOLD) * d), bones["gun.stock"][1])}
	return {}


## The mesher of piece `piece` (made the first time).
static func _m(ms: Dictionary, piece: String) -> EQ.Mesher:
	if not ms.has(piece):
		ms[piece] = EQ._mesher()
	return ms[piece]


# --- Guns (Y the barrel, Z its top, the grip at the origin) -------------------------------------------------

## A profile (y, z)... as slab wants it.
static func _p(a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(0, a.size(), 2):
		out.append(Vector2(a[k], a[k + 1]))
	return out


## Turned parts along the barrel at (0, y, z): lathe profiles are (radius, how far on).
static func _on(y: float, z: float, x := 0.0) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## A turned part lying across (its axis along X), from its middle at `at`.
static func _across(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)), at)


## ... and standing up (its axis along Z).
static func _up(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)), at)


static func _disc(r: float, h: float) -> Array:
	return [Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r, h * 0.7), Vector2(r - h * 0.3, h), Vector2(0.0, h)]


## The pistol grip every gun here has: moulded, waisted for the fingers, leaning back, with its side panels, a cap below
## and a strap down the back - and the trigger in its guard. `w` its width.
static func _grip(m: EQ.Mesher, w: float, panel: Array, cap: Array) -> void:
	m.slab(_p([0.018, 0.034, 0.012, 0.012, 0.0045, -0.003, 0.0065, -0.016, -0.001, -0.028, -0.0005, -0.041, -0.008, -0.053, -0.009, -0.070,
		-0.052, -0.074, -0.049, -0.050, -0.040, -0.020, -0.035, 0.004, -0.044, 0.022, -0.046, 0.034]), w, COMPOSITE, 0.009, 3)
	for sx: float in [1.0, -1.0]:
		m.slab(_p([0.002, 0.006, -0.004, -0.022, -0.011, -0.046, -0.014, -0.062, -0.042, -0.064, -0.040, -0.046, -0.031, -0.016, -0.027, 0.006]), 0.004, panel, 0.0014, 1, sx * w * 0.5)
		for k in 5:   # (its checkering: ridges across the panel)
			var z := -0.004 - k * 0.0115
			var y := -0.0155 + 0.29 * (z + 0.012)
			m.box(Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(16.0)), Vector3(sx * (w * 0.5 + 0.0022), y, z)), Vector3(0.0014, 0.019, 0.0028), RUBBER)
	m.slab(_p([-0.006, -0.068, -0.007, -0.080, -0.012, -0.084, -0.053, -0.085, -0.056, -0.080, -0.054, -0.071]), w + 0.004, cap, 0.0025)
	# the guard: a bent bar, and the trigger's blade in it
	m.slab(_p([0.010, 0.030, 0.010, 0.022, 0.019, 0.0005, 0.026, -0.0045, 0.058, -0.0055, 0.067, 0.0, 0.074, 0.018, 0.076, 0.030,
		0.071, 0.030, 0.069, 0.019, 0.063, 0.0035, 0.057, -0.001, 0.027, 0.0, 0.0225, 0.0035, 0.0145, 0.022, 0.0145, 0.030]), 0.010, GRAPHITE, 0.0016)
	m.slab(_p([0.030, 0.030, 0.0315, 0.020, 0.036, 0.011, 0.0425, 0.005, 0.040, 0.013, 0.038, 0.021, 0.039, 0.030]), 0.0065, EQ.STEEL, 0.001)


static func _gun(out: Dictionary, ms: Dictionary, item: String) -> void:
	match item:
		"bolt_pistol":
			_bolt_pistol(out, ms)
		"plasma_pistol":
			_plasma_pistol(out, ms)
		_:
			_marksman(out, ms)


## The bolt pistol: a steel slide with raked serrations over a graphite frame, the bolt's charge in a lit channel down
## each side, a heavy crowned barrel, an accessory rail and a spare cell under it.
static func _bolt_pistol(out: Dictionary, ms: Dictionary) -> void:
	var m := _m(ms, ROOT)
	var sl := _m(ms, "gun.slide")
	_grip(m, 0.029, EQ.LEATHER, EQ.STEEL)
	m.slab(_p([-0.060, 0.040, -0.050, 0.049, 0.146, 0.049, 0.152, 0.043, 0.152, 0.031, 0.146, 0.026, 0.082, 0.026, 0.074, 0.030, -0.034, 0.030, -0.052, 0.033]), 0.027, GRAPHITE, 0.003)
	for k in 4:   # (the rail's slots)
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.092 + k * 0.014, 0.0245)), Vector3(0.022, 0.007, 0.005), GRAPHITE)
	m.turned(_disc(0.0052, 0.0035), 14, _across(Vector3(0.0125, 0.004, 0.040)), EQ.STEEL)      # (the frame's pins)
	m.turned(_disc(0.0040, 0.0035), 12, _across(Vector3(0.0125, 0.066, 0.039)), EQ.STEEL)
	m.slab(_p([-0.040, 0.046, -0.022, 0.046, -0.018, 0.040, -0.036, 0.039]), 0.034, EQ.STEEL, 0.0015)   # (the safety, both sides)
	sl.slab(_p([-0.058, 0.051, -0.062, 0.058, -0.058, 0.086, -0.050, 0.093, 0.120, 0.093, 0.158, 0.088, 0.166, 0.080, 0.166, 0.054, 0.162, 0.051]), 0.033, EQ.STEEL, 0.0055, 2)
	sl.slab(_p([-0.046, 0.0915, -0.042, 0.0965, 0.118, 0.0965, 0.124, 0.0915]), 0.013, GRAPHITE, 0.0015)      # (the top rib)
	for sx: float in [1.0, -1.0]:
		for k in 6:   # (serrations raked forward, behind; three more by the muzzle)
			var y := -0.050 + k * 0.0075
			sl.slab(_p([y, 0.057, y + 0.0035, 0.057, y + 0.0105, 0.084, y + 0.007, 0.084]), 0.0022, GRAPHITE, 0.0006, 1, sx * 0.0162)
		for k in 3:
			var y := 0.128 + k * 0.0075
			sl.slab(_p([y, 0.057, y + 0.0035, 0.057, y + 0.0095, 0.080, y + 0.006, 0.080]), 0.0022, GRAPHITE, 0.0006, 1, sx * 0.0162)
		sl.slab(_p([0.006, 0.0585, 0.010, 0.0705, 0.112, 0.0705, 0.118, 0.0645, 0.114, 0.0585]), 0.003, EQ.GUNMETAL, 0.0008, 1, sx * 0.0160)   # (the charge's channel)
		sl.slab(_p([0.012, 0.0625, 0.014, 0.0665, 0.106, 0.0665, 0.108, 0.0625]), 0.0022, EQ.GLOW_ORANGE, 0.0006, 1, sx * 0.0172)
	sl.slab(_p([0.030, 0.0765, 0.034, 0.0925, 0.082, 0.0925, 0.082, 0.0765]), 0.006, BORE, 0.001, 1, 0.0140)     # (the port, and the barrel's hood in it)
	sl.slab(_p([0.036, 0.079, 0.038, 0.0905, 0.076, 0.0905, 0.076, 0.079]), 0.005, EQ.BRONZE, 0.001, 1, 0.0150)
	for sx: float in [1.0, -1.0]:   # (the sights)
		sl.slab(_p([-0.050, 0.093, -0.047, 0.103, -0.040, 0.103, -0.034, 0.093]), 0.0055, EQ.GUNMETAL, 0.0008, 1, sx * 0.0060)
		sl.ball(Vector3(sx * 0.0060, -0.0490, 0.0995), 0.0016, EQ.GLOW_ORANGE)
	sl.slab(_p([0.138, 0.089, 0.150, 0.102, 0.153, 0.102, 0.155, 0.088]), 0.0045, EQ.GUNMETAL, 0.0008)
	sl.ball(Vector3(0, 0.1435, 0.0985), 0.0018, EQ.GLOW_ORANGE)
	sl.turned([Vector2(0.0145, 0.0), Vector2(0.0145, 0.006), Vector2(0.0118, 0.008), Vector2(0.0118, 0.030), Vector2(0.0138, 0.032), Vector2(0.0138, 0.050),
		Vector2(0.0122, 0.053), Vector2(0.0070, 0.053), Vector2(0.0066, 0.046)], 20, _on(0.163, 0.070), GRAPHITE)
	sl.turned([Vector2(0.0, 0.0), Vector2(0.0072, 0.0)], 16, _on(0.210, 0.070), BORE)
	for k in 3:
		sl.turned([Vector2(0.0118, 0.0), Vector2(0.0128, 0.0008), Vector2(0.0128, 0.0024), Vector2(0.0118, 0.0032)], 18, _on(0.1745 + k * 0.006, 0.070), EQ.BRONZE)
	sl.turned(_disc(0.0062, 0.012), 16, _on(0.150, 0.0365), EQ.STEEL)      # (the recoil rod's end)
	out["muzzle"] = Vector3(0, 0.22, 0.070)
	out["span"] = [-0.04, 0.22]


## The plasma pistol: a bronze pressure vessel open along its waist, the plasma lit inside its turning coil, cooling
## fins behind, three prongs closing the field at the mouth.
static func _plasma_pistol(out: Dictionary, ms: Dictionary) -> void:
	var m := _m(ms, ROOT)
	var co := _m(ms, "gun.coil")
	_grip(m, 0.029, EQ.LEATHER, EQ.BRONZE)
	m.slab(_p([-0.066, 0.046, -0.058, 0.060, -0.030, 0.064, 0.098, 0.050, 0.106, 0.043, 0.102, 0.032, 0.080, 0.028, -0.034, 0.030, -0.056, 0.034]), 0.028, GRAPHITE, 0.004, 2)
	for sx: float in [1.0, -1.0]:
		m.slab(_p([-0.040, 0.038, -0.036, 0.054, 0.012, 0.050, 0.060, 0.044, 0.056, 0.036]), 0.004, EQ.BRONZE, 0.0012, 1, sx * 0.0140)
		m.turned(_disc(0.0042, 0.003), 12, _across(Vector3(0.0155 if sx > 0.0 else -0.0185, -0.024, 0.0455)), EQ.GOLD)
		m.slab(_p([0.000, 0.0415, 0.002, 0.0445, 0.040, 0.0425, 0.040, 0.0400]), 0.0025, EQ.GLOW_ORANGE, 0.0006, 1, sx * 0.0160)   # (its charge)
	var ax := 0.082
	m.turned([Vector2(0.0, -0.074), Vector2(0.010, -0.074), Vector2(0.015, -0.069), Vector2(0.017, -0.060), Vector2(0.026, -0.052), Vector2(0.032, -0.040),
		Vector2(0.032, -0.012), Vector2(0.029, -0.004), Vector2(0.022, 0.004)], 28, _on(0.0, ax), EQ.BRONZE_DARK)       # (the rear chamber)
	for k in 4:
		m.turned([Vector2(0.031, 0.0), Vector2(0.0365, 0.001), Vector2(0.0365, 0.0032), Vector2(0.031, 0.0042)], 28, _on(-0.040 + k * 0.0078, ax), EQ.BRONZE)
	m.turned([Vector2(0.0, 0.0), Vector2(0.0075, 0.0), Vector2(0.0085, 0.003), Vector2(0.0085, 0.006), Vector2(0.0, 0.006)], 16, _on(-0.079, ax), EQ.GOLD)
	m.lathe([Vector2(0.0, 0.0), Vector2(0.010, 0.002), Vector2(0.0135, 0.02), Vector2(0.0145, 0.05), Vector2(0.0135, 0.08), Vector2(0.010, 0.098), Vector2(0.0, 0.10)], 18, _on(0.0, ax), CORE)
	for k in 3:   # (the cage's ribs, over the opening)
		var a := (k + 0.5) * TAU / 3.0 - PI * 0.5
		var c := Vector3(cos(a) * 0.0295, 0.0, ax + sin(a) * 0.0295)
		m.tube_path([c + Vector3(0, -0.008, 0), c + Vector3(0, 0.05, 0) + Vector3(cos(a), 0, sin(a)) * 0.0035, c + Vector3(0, 0.108, 0)], 0.0042, EQ.BRONZE, 10)
	m.turned([Vector2(0.018, 0.098), Vector2(0.027, 0.098), Vector2(0.0325, 0.104), Vector2(0.0325, 0.116), Vector2(0.028, 0.121), Vector2(0.0225, 0.134), Vector2(0.0205, 0.150),
		Vector2(0.0225, 0.153), Vector2(0.0225, 0.160), Vector2(0.0145, 0.160), Vector2(0.0125, 0.140)], 28, _on(0.0, ax), EQ.BRONZE_DARK)     # (the throat)
	m.turned([Vector2(0.0325, 0.0), Vector2(0.0342, 0.0012), Vector2(0.0342, 0.0044), Vector2(0.0325, 0.0056)], 28, _on(0.1072, ax), EQ.GOLD)
	m.turned([Vector2(0.0, 0.0), Vector2(0.0135, 0.0)], 20, _on(0.146, ax), CORE)
	for k in 3:   # (the prongs that hold the field)
		var a := k * TAU / 3.0 + PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		var o := Vector3(0, 0, ax)
		m.tube_path([o + d * 0.0205 + Vector3(0, 0.150, 0), o + d * 0.0235 + Vector3(0, 0.170, 0), o + d * 0.0200 + Vector3(0, 0.186, 0), o + d * 0.0125 + Vector3(0, 0.194, 0)], 0.0034, EQ.BRONZE, 8)
	m.slab(_p([-0.046, ax + 0.030, -0.040, ax + 0.045, -0.034, ax + 0.045, -0.026, ax + 0.030]), 0.005, EQ.GUNMETAL, 0.001)       # (sights)
	m.slab(_p([0.104, ax + 0.031, 0.110, ax + 0.043, 0.113, ax + 0.043, 0.116, ax + 0.031]), 0.004, EQ.GOLD, 0.001)
	for y: float in [0.018, 0.05, 0.082]:   # (the coil: it turns)
		co.tube_loop(28, func(u: float) -> Vector3:
			var a := u * TAU
			return Vector3(cos(a) * 0.0215, y, ax + sin(a) * 0.0215), 0.0030, EQ.GOLD)
	for k in 6:
		var a := k * TAU / 6.0
		var pts := []
		for i in 9:   # (its windings: each a sixth of a turn along)
			var t := i / 8.0
			var b := a + t * TAU / 6.0
			pts.append(Vector3(cos(b) * 0.0215, lerpf(0.018, 0.082, t), ax + sin(b) * 0.0215))
		co.tube_path(pts, 0.0017, EQ.GLOW_ORANGE, 6)
	out["muzzle"] = Vector3(0, 0.195, ax)
	out["span"] = [-0.06, 0.19]


## The marksman's rifle: a skeleton stock with a cheek rest, a graphite receiver with its bolt, a slotted handguard, a
## fluted barrel to a ported brake, a long scope in two rings.
static func _marksman(out: Dictionary, ms: Dictionary) -> void:
	var m := _m(ms, ROOT)
	var st := _m(ms, "gun.stock")
	var mg := _m(ms, "gun.mag")
	var br := _m(ms, "gun.barrel")
	var sc := _m(ms, "gun.scope")
	_grip(m, 0.030, EQ.LEATHER, EQ.BRONZE_DARK)
	# ---- the receiver, its rail, its bolt
	m.slab(_p([-0.090, 0.040, -0.094, 0.052, -0.086, 0.084, -0.074, 0.092, 0.150, 0.092, 0.156, 0.088, 0.156, 0.036, 0.150, 0.031, 0.128, 0.026, 0.080, 0.028, -0.070, 0.030]), 0.040, GRAPHITE, 0.005, 2)
	m.slab(_p([-0.070, 0.091, -0.066, 0.0975, 0.150, 0.0975, 0.150, 0.091]), 0.017, EQ.GUNMETAL, 0.0012)
	for k in 14:
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.058 + k * 0.0152, 0.0990)), Vector3(0.0205, 0.0075, 0.0042), EQ.GUNMETAL)
	m.slab(_p([0.018, 0.0635, 0.022, 0.081, 0.084, 0.081, 0.088, 0.0635]), 0.006, BORE, 0.001, 1, 0.0182)          # (the port, the bolt in it)
	m.turned([Vector2(0.0, 0.0), Vector2(0.0085, 0.0), Vector2(0.0085, 0.058), Vector2(0.0, 0.058)], 16, _on(0.024, 0.0725, 0.0145), EQ.STEEL)
	m.tube_path([Vector3(0.018, -0.022, 0.0725), Vector3(0.030, -0.024, 0.070), Vector3(0.043, -0.030, 0.058)], 0.0042, EQ.STEEL, 10)
	m.ball(Vector3(0.046, -0.0315, 0.054), 0.0088, EQ.STEEL)
	for sx: float in [1.0, -1.0]:
		m.slab(_p([-0.062, 0.0455, -0.058, 0.0555, 0.118, 0.0555, 0.130, 0.0490, 0.126, 0.0455]), 0.003, COMPOSITE, 0.0008, 1, sx * 0.0200)
		m.slab(_p([-0.048, 0.0490, -0.046, 0.0525, 0.104, 0.0525, 0.106, 0.0490]), 0.0024, EQ.GLOW_GREEN, 0.0006, 1, sx * 0.0214)
		for y: float in [-0.076, 0.012, 0.138]:
			m.turned(_disc(0.0046, 0.003), 12, _across(Vector3(0.0190 if sx > 0.0 else -0.0220, y, 0.038)), EQ.BRONZE)
	# ---- the handguard
	m.slab(_p([0.150, 0.036, 0.154, 0.088, 0.300, 0.086, 0.330, 0.080, 0.336, 0.070, 0.332, 0.050, 0.310, 0.034, 0.200, 0.029, 0.160, 0.030]), 0.040, COMPOSITE, 0.010, 3)
	for sx: float in [1.0, -1.0]:
		for k in 4:
			var y := 0.176 + k * 0.034
			m.slab(_p([y, 0.060, y + 0.005, 0.071, y + 0.024, 0.071, y + 0.019, 0.060]), 0.003, BORE, 0.0008, 1, sx * 0.0196)
	for k in 6:
		m.slab(_p([0.178 + k * 0.020, 0.030, 0.182 + k * 0.020, 0.026, 0.188 + k * 0.020, 0.026, 0.192 + k * 0.020, 0.030]), 0.026, RUBBER, 0.0012)
	m.turned([Vector2(0.0150, 0.0), Vector2(0.0190, 0.002), Vector2(0.0190, 0.010), Vector2(0.0150, 0.014)], 20, _on(0.328, 0.065), EQ.BRONZE_DARK)
	# ---- the stock
	st.slab(_p([-0.088, 0.034, -0.090, 0.074, -0.150, 0.072, -0.380, 0.066, -0.380, 0.050, -0.165, 0.054, -0.150, 0.046, -0.150, 0.026, -0.110, 0.028]), 0.028, COMPOSITE, 0.006, 3)
	st.slab(_p([-0.128, 0.050, -0.134, 0.030, -0.215, 0.012, -0.380, -0.042, -0.380, -0.022, -0.216, 0.030, -0.160, 0.052]), 0.024, COMPOSITE, 0.005, 3)
	st.slab(_p([-0.362, 0.070, -0.362, -0.044, -0.386, -0.050, -0.390, 0.074]), 0.032, GRAPHITE, 0.004, 2)
	st.slab(_p([-0.386, 0.074, -0.386, -0.050, -0.400, -0.052, -0.405, -0.030, -0.400, 0.010, -0.405, 0.060, -0.401, 0.075]), 0.034, RUBBER, 0.005, 3)
	st.slab(_p([-0.176, 0.076, -0.186, 0.094, -0.200, 0.099, -0.300, 0.097, -0.316, 0.090, -0.322, 0.076]), 0.034, EQ.LEATHER, 0.009, 3)       # (the cheek rest)
	for y: float in [-0.205, -0.290]:
		st.turned(_disc(0.0045, 0.020), 12, _up(Vector3(0, y, 0.060)), EQ.STEEL)
	st.turned([Vector2(0.0, -0.019), Vector2(0.0095, -0.019), Vector2(0.0095, 0.019), Vector2(0.0, 0.019)], 16, _across(Vector3(0, -0.090, 0.050)), EQ.BRONZE)
	# ---- the magazine: curved forward, ribbed
	mg.slab(_p([0.104, 0.034, 0.108, 0.000, 0.118, -0.036, 0.166, -0.024, 0.158, 0.006, 0.156, 0.034]), 0.024, EQ.STEEL, 0.004, 2)
	mg.slab(_p([0.114, -0.034, 0.116, -0.044, 0.170, -0.031, 0.169, -0.021]), 0.029, COMPOSITE, 0.003)
	for k in 3:
		mg.slab(_p([0.112 + k * 0.004, 0.016 - k * 0.014, 0.112 + k * 0.004, 0.020 - k * 0.014, 0.150 + k * 0.003, 0.024 - k * 0.012, 0.150 + k * 0.003, 0.020 - k * 0.012]), 0.0262, GRAPHITE, 0.0008)
	# ---- the barrel, fluted, and its brake
	br.turned([Vector2(0.0160, 0.0), Vector2(0.0160, 0.050), Vector2(0.0135, 0.060), Vector2(0.0110, 0.60), Vector2(0.0135, 0.604), Vector2(0.0135, 0.624), Vector2(0.0105, 0.628), Vector2(0.0105, 0.640)], 20, _on(0.335, 0.065), EQ.STEEL)
	for k in 6:
		var a := k * TAU / 6.0
		br.tube_path([Vector3(cos(a) * 0.0112, 0.42, 0.065 + sin(a) * 0.0112), Vector3(cos(a) * 0.0097, 0.90, 0.065 + sin(a) * 0.0097)], 0.0030, EQ.GUNMETAL, 6)
	br.slab(_p([0.965, 0.050, 0.961, 0.056, 0.961, 0.074, 0.965, 0.080, 1.022, 0.080, 1.030, 0.074, 1.030, 0.056, 1.022, 0.050]), 0.034, GRAPHITE, 0.005, 2)
	for k in 3:
		br.slab(_p([0.972 + k * 0.016, 0.055, 0.976 + k * 0.016, 0.075, 0.983 + k * 0.016, 0.075, 0.979 + k * 0.016, 0.055]), 0.0355, BORE, 0.0008)
	br.turned([Vector2(0.0, 0.0), Vector2(0.0075, 0.0)], 16, _on(1.0305, 0.065), BORE)
	# ---- the scope: ocular, tube, turrets, objective, on two rings
	var sz := 0.137
	sc.turned([Vector2(0.0200, -0.046), Vector2(0.0245, -0.046), Vector2(0.0255, -0.042), Vector2(0.0255, -0.018), Vector2(0.0235, -0.012), Vector2(0.0225, 0.004), Vector2(0.0165, 0.020),
		Vector2(0.0165, 0.200), Vector2(0.0205, 0.214), Vector2(0.0275, 0.240), Vector2(0.0275, 0.286), Vector2(0.0290, 0.288), Vector2(0.0290, 0.304), Vector2(0.0245, 0.304)], 28, _on(0.0, sz), EQ.GUNMETAL)
	for k in 5:
		sc.turned([Vector2(0.0250, 0.0), Vector2(0.0266, 0.0008), Vector2(0.0266, 0.0026), Vector2(0.0250, 0.0034)], 28, _on(-0.040 + k * 0.0046, sz), RUBBER)
	sc.turned([Vector2(0.0246, 0.0), Vector2(0.0, 0.0)], 24, _on(0.2985, sz), GLASS)
	sc.turned([Vector2(0.0, 0.0), Vector2(0.0202, 0.0)], 24, _on(-0.0445, sz), GLASS)
	sc.turned([Vector2(0.0292, 0.0), Vector2(0.0300, 0.001), Vector2(0.0300, 0.003), Vector2(0.0292, 0.004)], 28, _on(0.290, sz), EQ.GLOW_GREEN)
	sc.turned([Vector2(0.0, 0.0), Vector2(0.0110, 0.0), Vector2(0.0110, 0.005), Vector2(0.0092, 0.006), Vector2(0.0092, 0.016), Vector2(0.0078, 0.018), Vector2(0.0, 0.018)], 18, _up(Vector3(0, 0.112, sz + 0.013)), GRAPHITE)
	sc.turned([Vector2(0.0, 0.0), Vector2(0.0105, 0.0), Vector2(0.0105, 0.005), Vector2(0.0088, 0.006), Vector2(0.0088, 0.014), Vector2(0.0, 0.015)], 18, _across(Vector3(0.013, 0.112, sz)), GRAPHITE)
	sc.slab(_p([0.092, sz - 0.018, 0.090, sz + 0.012, 0.096, sz + 0.0185, 0.128, sz + 0.0185, 0.134, sz + 0.012, 0.132, sz - 0.018]), 0.030, EQ.GUNMETAL, 0.006, 2)
	for y: float in [0.050, 0.166]:
		sc.turned([Vector2(0.0160, 0.0), Vector2(0.0205, 0.001), Vector2(0.0205, 0.015), Vector2(0.0160, 0.016)], 24, _on(y, sz), GRAPHITE)
		sc.slab(_p([y - 0.002, 0.100, y, sz - 0.010, y + 0.016, sz - 0.010, y + 0.018, 0.100]), 0.022, GRAPHITE, 0.002)
		sc.turned(_disc(0.0042, 0.005), 12, _across(Vector3(0.011, y + 0.008, 0.108)), EQ.BRONZE)
	out["muzzle"] = Vector3(0, 1.033, 0.065)
	out["span"] = [-0.4, 1.03]


# --- The double axe ----------------------------------------------------------------------------------------

## A leather binding wound on a haft of radius `r` from `y0` to `y1`: the wrap, the cord's turns standing on it, a metal
## band at each end.
static func _wrap(m: EQ.Mesher, r: float, y0: float, y1: float, band: Array) -> void:
	m.turned([Vector2(r, y0), Vector2(r + 0.0022, y0 + 0.002), Vector2(r + 0.0022, y1 - 0.002), Vector2(r, y1)], 18, Transform3D.IDENTITY, EQ.LEATHER)
	var turns := (y1 - y0) / 0.0125
	var pts := []
	var n := int(turns * 12.0)
	for i in n + 1:
		var t := float(i) / n
		var a := t * turns * TAU
		pts.append(Vector3(cos(a) * (r + 0.0018), lerpf(y0 + 0.004, y1 - 0.004, t), sin(a) * (r + 0.0018)))
	m.tube_path(pts, 0.0021, EQ.LEATHER, 5)
	for y: float in [y0 - 0.004, y1 - 0.004]:
		_band(m, r, y, 0.008, band)


## A ring standing on a haft of radius `r` at `y`, `h` high.
static func _band(m: EQ.Mesher, r: float, y: float, h: float, mat: Array) -> void:
	m.turned([Vector2(r - 0.001, y), Vector2(r + 0.0030, y + 0.0008), Vector2(r + 0.0042, y + h * 0.35), Vector2(r + 0.0042, y + h * 0.65), Vector2(r + 0.0030, y + h - 0.0008), Vector2(r - 0.001, y + h)], 20, Transform3D.IDENTITY, mat)


## A crescent of the labrys: `v` 0..1 from its lower horn to the upper, `d` 0 at the socket .. 1 at its edge -> (y, z out).
static func _crescent(v: float, d: float) -> Vector2:
	var s := v * 2.0 - 1.0
	var a := s * 0.45 * PI
	var edge := Vector2(BLADE_MID + sin(a) * BLADE_HALF / sin(0.45 * PI), BLADE_OUT + cos(a) * BLADE_BULGE - BLADE_BULGE * cos(0.45 * PI))
	var root := Vector2(BLADE_MID + s * 0.052, 0.022)
	var waist := Vector2(BLADE_MID + s * 0.062, BLADE_OUT * 0.62)   # (swept: narrow till near the edge, then flung out to the horns)
	return root.lerp(waist, d).lerp(waist.lerp(edge, d), d)


static func _labrys(out: Dictionary, ms: Dictionary, item: String) -> void:
	var m := _m(ms, ROOT)
	var hd := _m(ms, "gun.head")
	var storm := item == "storm_labrys"
	var haft: Array = GRAPHITE if storm else EQ.ASH_WOOD
	var trim: Array = EQ.GOLD
	var blade: Array = EQ.BLUE_STEEL if storm else EQ.BRONZE
	# ---- the haft: swelling a little at the hand and the foot, a pommel, bindings, bands
	m.lathe([Vector2(0.0158, -0.335), Vector2(0.0172, -0.28), Vector2(0.0160, -0.18), Vector2(0.0168, -0.08), Vector2(0.0172, 0.02), Vector2(0.0162, 0.14), Vector2(0.0158, 0.35), Vector2(0.0162, 0.60)], 18, Transform3D.IDENTITY, haft)
	m.turned([Vector2(0.0, -0.372), Vector2(0.010, -0.370), Vector2(0.0225, -0.358), Vector2(0.0255, -0.348), Vector2(0.0225, -0.338), Vector2(0.0190, -0.334), Vector2(0.0190, -0.322), Vector2(0.0158, -0.320)], 22, Transform3D.IDENTITY, trim)
	_wrap(m, 0.0168, -0.10, 0.12, trim)
	_wrap(m, 0.0165, -0.30, -0.20, trim)
	for y: float in [0.30, 0.312, 0.324]:
		_band(m, 0.0158, y, 0.006, trim if y != 0.312 else blade)
	# ---- the socket: a turned sleeve, langets down the haft, a finial over it
	hd.turned([Vector2(0.0175, 0.545), Vector2(0.0235, 0.549), Vector2(0.0255, 0.556), Vector2(0.0235, 0.563), Vector2(0.0215, 0.575), Vector2(0.0245, 0.610), Vector2(0.0275, 0.632), Vector2(0.0275, 0.688),
		Vector2(0.0245, 0.710), Vector2(0.0215, 0.745), Vector2(0.0235, 0.757), Vector2(0.0255, 0.764), Vector2(0.0235, 0.771), Vector2(0.0185, 0.776)], 24, Transform3D.IDENTITY, trim)
	hd.lathe([Vector2(0.0185, 0.774), Vector2(0.0200, 0.786), Vector2(0.0170, 0.800), Vector2(0.0085, 0.818), Vector2(0.0060, 0.828), Vector2(0.0075, 0.836), Vector2(0.0050, 0.846), Vector2(0.0, 0.852)], 20, Transform3D.IDENTITY, blade)
	for sx: float in [1.0, -1.0]:
		m.slab(_p([0.400, 0.000, 0.412, 0.0075, 0.552, 0.0075, 0.552, -0.0075, 0.412, -0.0075]), 0.0045, blade, 0.0012, 1, sx * 0.0172)
		for y: float in [0.430, 0.480, 0.530]:
			m.ball(Vector3(sx * 0.0196, y, 0), 0.0030, trim)
	# ---- the crescents: one skin each, thick at the socket, hollow-ground, a bevel to the edge
	var thick := func(d: float) -> float: return lerpf(0.0125, 0.0062, smoothstep(0.0, 0.55, d)) if d < 0.80 else lerpf(0.0062, 0.0006, (d - 0.80) / 0.20)
	var ds := [0.0, 0.22, 0.45, 0.65, 0.80, 0.90, 1.0]
	for sz: float in [-1.0, 1.0]:
		hd.grid(12, 26, func(u: float, v: float) -> Vector3:
			var k := u * 12.0
			var i := int(round(k)) % 12
			var side := 1.0 if i <= 6 else -1.0
			var d: float = ds[i if i <= 6 else 12 - i]
			var vv := clampf(v, 0.0, 1.0)
			var q := _crescent(vv, d)
			var t: float = float(thick.call(d)) * lerpf(1.0, 0.25, pow(absf(vv * 2.0 - 1.0), 6.0))
			return Vector3(side * t, q.x, q.y * sz), blade, true)
		for sx: float in [1.0, -1.0]:
			# (chased on each face: a line round inside the bevel, the double spiral by the socket)
			var line := []
			for i in 25:
				var q := _crescent(lerpf(0.05, 0.95, i / 24.0), 0.76)
				line.append(Vector3(sx * 0.0064, q.x, q.y * sz))
			hd.tube_path(line, 0.0017 if not storm else 0.0026, EQ.GLOW_STORM if storm else trim, 6)
			for w: float in [1.0, -1.0]:
				var sp := []
				for i in 34:
					var t := i / 33.0
					var a := t * TAU * 1.9
					var r := lerpf(0.0215, 0.0020, t)
					sp.append(Vector3(sx * lerpf(0.0092, 0.0084, t), BLADE_MID + w * (0.0235 - cos(a) * r), (0.112 + sin(a) * r) * sz))
				hd.tube_path(sp, 0.0015, trim if not storm else EQ.GLOW_STORM, 6)
	if storm:
		for y: float in [0.20, 0.23, 0.26]:
			_band(m, 0.0160, y, 0.006, EQ.GLOW_STORM)
	out["span"] = [-0.36, 0.85]


# --- The spear ----------------------------------------------------------------------------------------------

static func _spear(out: Dictionary, ms: Dictionary, item: String) -> void:
	var m := _m(ms, ROOT)
	var hd := _m(ms, "gun.head")
	var lightning := item == "lightning_spear"
	var metal: Array = EQ.BLUE_STEEL if lightning else EQ.BRONZE
	var trim: Array = EQ.GOLD
	m.lathe([Vector2(0.0142, -0.74), Vector2(0.0158, -0.45), Vector2(0.0166, -0.10), Vector2(0.0166, 0.20), Vector2(0.0154, 0.60), Vector2(0.0138, 0.985)], 16, Transform3D.IDENTITY, GRAPHITE if lightning else EQ.ASH_WOOD)
	_wrap(m, 0.0166, -0.13, 0.15, trim)
	for y: float in [-0.42, -0.405, 0.46, 0.475]:
		_band(m, 0.0156, y, 0.008, trim)
	# ---- the lizard-killer: a collar and a four-edged spike
	m.turned([Vector2(0.0142, -0.725), Vector2(0.0200, -0.728), Vector2(0.0215, -0.736), Vector2(0.0200, -0.744), Vector2(0.0180, -0.750), Vector2(0.0180, -0.780), Vector2(0.0205, -0.786), Vector2(0.0205, -0.794), Vector2(0.0150, -0.800)], 20, Transform3D.IDENTITY, trim)
	m.turned([Vector2(0.0150, -0.798), Vector2(0.0165, -0.815), Vector2(0.0105, -0.900), Vector2(0.0, -0.962)], 4, Transform3D.IDENTITY, metal)
	# ---- the socket: flared, ringed, riveted
	hd.turned([Vector2(0.0140, 0.952), Vector2(0.0195, 0.955), Vector2(0.0212, 0.962), Vector2(0.0195, 0.969), Vector2(0.0180, 0.974), Vector2(0.0165, 1.040), Vector2(0.0185, 1.045), Vector2(0.0185, 1.053), Vector2(0.0150, 1.058), Vector2(0.0110, 1.100)], 22, Transform3D.IDENTITY, trim)
	for sx: float in [1.0, -1.0]:
		hd.ball(Vector3(sx * 0.0178, 1.005, 0), 0.0032, metal)
	# ---- the leaf: one skin, a round midrib standing out of hollow-ground blades
	var wide := func(t: float) -> float: return 0.0560 * pow(sin(pow(t, 0.62) * PI), 0.85) * (1.0 - 0.15 * t) + 0.0095 * (1.0 - t)
	var ws := [0.0, 0.10, 0.20, 0.34, 0.62, 0.86, 1.0]              # (out from the middle, in shares of its half width)
	var hs := [0.0088, 0.0080, 0.0056, 0.0040, 0.0034, 0.0022, 0.0004]
	hd.grid(24, 28, func(u: float, v: float) -> Vector3:
		var i := int(round(u * 24.0)) % 24
		var sx := 1.0 if i < 12 else -1.0      # (round it: one face from edge to edge, then the other)
		var j := i % 12 - 6
		var z := float(ws[absi(j)]) * signf(j) * -sx
		var x := float(hs[absi(j)])
		var t := clampf(v, 0.0, 1.0)
		var taper := 1.0 - pow(t, 3.0)
		return Vector3(sx * x * maxf(taper, 0.03), lerpf(1.075, 1.47, t), z * maxf(float(wide.call(t)), 0.0006)), metal, true)
	for sx: float in [1.0, -1.0]:
		for sz: float in [1.0, -1.0]:
			var line := []
			for i in 16:
				var t := lerpf(0.12, 0.80, i / 15.0)
				line.append(Vector3(sx * 0.0040 * (1.0 - pow(t, 3.0)), lerpf(1.075, 1.47, t), sz * 0.52 * float(wide.call(t))))
			hd.tube_path(line, 0.0016 if lightning else 0.0012, EQ.GLOW_STORM if lightning else trim, 6)
	if lightning:
		hd.tube_path([Vector3(0.0, 1.09, 0.0), Vector3(0.0, 1.40, 0.0)], 0.0100, EQ.GLOW_STORM, 10)
		for y: float in [0.80, 0.84, 0.88]:
			_band(m, 0.0146, y, 0.008, EQ.GLOW_STORM)
	out["span"] = [-0.96, 1.47]
