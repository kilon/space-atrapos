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
## (ECurves - props_ec.gd: off until approved) Its ECM's layers: the grip (its root piece) the body, each moving piece its own.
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

static func _gun(out: Dictionary, ms: Dictionary, item: String) -> void:
	var m := _m(ms, ROOT)
	var grip_b := Basis(Vector3(1, 0, 0), deg_to_rad(-16.0))
	if item != "marksman_rifle":
		m.box(Transform3D(grip_b, Vector3(0, -0.018, -0.02)), Vector3(0.028, 0.034, 0.11), EQ.POLYMER)   # the grip
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.028, 0.022)), Vector3(0.008, 0.05, 0.006), EQ.GUNMETAL)   # the trigger guard
	if item == "bolt_pistol":
		var sl := _m(ms, "gun.slide")
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0.045)), Vector3(0.03, 0.1, 0.022), EQ.GUNMETAL)   # the frame under the slide
		sl.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0.068)), Vector3(0.032, 0.22, 0.04), EQ.GUNMETAL)
		sl.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.07, 0.092)), Vector3(0.022, 0.18, 0.012), EQ.STEEL)
		for sx in [-1.0, 1.0]:
			sl.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.0165, 0.07, 0.07)), Vector3(0.002, 0.13, 0.008), EQ.GLOW_ORANGE)
		sl.lathe([Vector2(0.0, 0.0), Vector2(0.013, 0.0), Vector2(0.013, 0.04), Vector2(0.008, 0.045), Vector2(0.0, 0.045)], 14,
			Transform3D(Basis.IDENTITY, Vector3(0, 0.17, 0.068)), EQ.STEEL)
		out["muzzle"] = Vector3(0, 0.22, 0.068)
		out["span"] = [-0.04, 0.22]
	elif item == "plasma_pistol":
		var co := _m(ms, "gun.coil")
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0.05)), Vector3(0.034, 0.12, 0.04), EQ.GUNMETAL)
		m.lathe([Vector2(0.0, -0.04), Vector2(0.03, -0.04), Vector2(0.036, 0.0), Vector2(0.036, 0.1), Vector2(0.028, 0.12),
			Vector2(0.014, 0.18), Vector2(0.0, 0.185)], 18, Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0.08)), EQ.BRONZE_DARK)
		for y in [0.02, 0.05, 0.08]:
			co.tube_loop(18, func(u: float) -> Vector3:
				var a := u * TAU
				return Vector3(cos(a) * 0.038, y, 0.08 + sin(a) * 0.038), 0.005, EQ.GLOW_ORANGE)
		for k in 3:   # (the coil's three spokes: its turn shows)
			var a := k * TAU / 3.0
			co.box(Transform3D(Basis(Vector3(0, 1, 0), a), Vector3(cos(a) * 0.04, 0.05, 0.08 - sin(a) * 0.04)), Vector3(0.008, 0.07, 0.008), EQ.GLOW_ORANGE)
		out["muzzle"] = Vector3(0, 0.19, 0.08)
		out["span"] = [-0.06, 0.19]
	else:
		# The marksman rifle: grip and receiver (the root), the stock (folds), the magazine, the long barrel with its
		# brake, the scope on its mount.
		var st := _m(ms, "gun.stock")
		var mg := _m(ms, "gun.mag")
		var br := _m(ms, "gun.barrel")
		var sc := _m(ms, "gun.scope")
		m.box(Transform3D(grip_b, Vector3(0, -0.02, -0.025)), Vector3(0.03, 0.036, 0.1), EQ.POLYMER)
		st.box(Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(4.0)), Vector3(0, -0.24, 0.035)), Vector3(0.036, 0.3, 0.07), EQ.POLYMER)
		st.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.39, 0.03)), Vector3(0.04, 0.02, 0.1), EQ.LEATHER)
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0.06)), Vector3(0.04, 0.34, 0.06), EQ.GUNMETAL)
		mg.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.16, 0.012)), Vector3(0.026, 0.07, 0.06), EQ.STEEL)   # the magazine
		br.lathe([Vector2(0.0, 0.0), Vector2(0.013, 0.0), Vector2(0.011, 0.68), Vector2(0.0, 0.68)], 12,
			Transform3D(Basis.IDENTITY, Vector3(0, 0.27, 0.065)), EQ.STEEL)
		br.lathe([Vector2(0.0, 0.0), Vector2(0.019, 0.0), Vector2(0.019, 0.07), Vector2(0.0, 0.07)], 12,
			Transform3D(Basis.IDENTITY, Vector3(0, 0.95, 0.065)), EQ.GUNMETAL)
		sc.lathe([Vector2(0.0, -0.02), Vector2(0.026, -0.02), Vector2(0.022, 0.02), Vector2(0.022, 0.26), Vector2(0.027, 0.3), Vector2(0.0, 0.3)], 16,
			Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0.135)), EQ.GUNMETAL)
		sc.lathe([Vector2(0.0, 0.0), Vector2(0.02, 0.0), Vector2(0.0, 0.004)], 14, Transform3D(Basis.IDENTITY, Vector3(0, 0.282, 0.135)), EQ.GLOW_GREEN)
		sc.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0.1)), Vector3(0.012, 0.03, 0.025), EQ.GUNMETAL)
		for sx in [-1.0, 1.0]:
			m.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.0205, 0.12, 0.06)), Vector3(0.002, 0.18, 0.008), EQ.GLOW_GREEN)
		out["muzzle"] = Vector3(0, 1.03, 0.065)
		out["span"] = [-0.4, 1.02]


# --- The double axe ----------------------------------------------------------------------------------------

## Quadratic Bezier point.
static func _bez(a: Vector2, c: Vector2, b: Vector2, t: float) -> Vector2:
	return a.lerp(c, t).lerp(c.lerp(b, t), t)


static func _labrys(out: Dictionary, ms: Dictionary, item: String) -> void:
	var m := _m(ms, ROOT)
	var hd := _m(ms, "gun.head")
	var storm := item == "storm_labrys"
	var haft: Array = EQ.BLUE_STEEL if storm else EQ.ASH_WOOD
	m.lathe([Vector2(0.0, -0.36), Vector2(0.024, -0.36), Vector2(0.026, -0.33), Vector2(0.017, -0.31), Vector2(0.017, 0.8),
		Vector2(0.012, 0.84), Vector2(0.0, 0.85)], 12, Transform3D.IDENTITY, haft)
	m.lathe([Vector2(0.0, -0.1), Vector2(0.021, -0.1), Vector2(0.021, 0.12), Vector2(0.0, 0.12)], 12, Transform3D.IDENTITY, EQ.LEATHER)
	hd.lathe([Vector2(0.0, 0.55), Vector2(0.032, 0.55), Vector2(0.034, 0.58), Vector2(0.03, 0.72), Vector2(0.034, 0.75), Vector2(0.0, 0.76)], 14,
		Transform3D.IDENTITY, EQ.GOLD if storm else EQ.BRONZE_DARK)
	# The two crescent blades, either side of the socket (along Z), thin at their edges.
	var blade: Array = EQ.BLUE_STEEL if storm else EQ.BRONZE
	var mid := BLADE_MID
	var half := BLADE_HALF
	var reach := BLADE_OUT
	var bulge := BLADE_BULGE
	for sz in [-1.0, 1.0]:
		# (y along the haft, z out from it): from the socket a concave sweep up to the upper horn, the edge's wide
		# arc round to the lower horn, a concave sweep back to the socket - the butterfly crescent.
		var poly := PackedVector2Array()
		var n := 10
		var root_top := Vector2(mid + 0.055, 0.03)
		var root_bot := Vector2(mid - 0.055, 0.03)
		var horn_top := Vector2(mid + half, reach)
		var horn_bot := Vector2(mid - half, reach)
		for i in n + 1:   # socket -> upper horn (concave: a quadratic curve hugging the haft first)
			var t := float(i) / n
			poly.append(_bez(root_top, Vector2(mid + 0.07, reach * 0.7), horn_top, t))
		for i in range(1, n):   # the edge, bulging out
			var a := lerpf(0.5, -0.5, float(i) / n) * PI * 0.9
			poly.append(Vector2(mid + sin(a) * half * 1.02, reach + cos(a) * bulge - bulge * cos(0.45 * PI)))
		for i in n + 1:   # lower horn -> socket
			var t := float(i) / n
			poly.append(_bez(horn_bot, Vector2(mid - 0.07, reach * 0.7), root_bot, t))
		for k in poly.size():
			poly[k] = Vector2(poly[k].x, poly[k].y * sz)
		hd.blade(poly, func(p: Vector2) -> float: return lerpf(0.018, 0.003, clampf((absf(p.y) - 0.03) / (reach + bulge * 0.5), 0.0, 1.0)), blade)
		if storm:   # (lightning in its edge: a glowing inlay along the arc, both faces)
			var pts := []
			for i in 13:
				var a := lerpf(0.42, -0.42, i / 12.0) * PI
				pts.append(Vector2(mid + sin(a) * half * 0.9, (reach * 0.92 + cos(a) * bulge * 0.8 - bulge * 0.8 * cos(0.42 * PI)) * sz))
			for sx in [-1.0, 1.0]:
				hd.tube_path(pts.map(func(p: Vector2) -> Vector3: return Vector3(sx * 0.0072, p.x, p.y)), 0.004, EQ.GLOW_STORM)
	out["span"] = [-0.36, 0.85]


# --- The spear ----------------------------------------------------------------------------------------------

static func _spear(out: Dictionary, ms: Dictionary, item: String) -> void:
	var m := _m(ms, ROOT)
	var hd := _m(ms, "gun.head")
	var lightning := item == "lightning_spear"
	m.lathe([Vector2(0.0, -0.75), Vector2(0.016, -0.75), Vector2(0.016, 1.0), Vector2(0.0, 1.0)], 10, Transform3D.IDENTITY,
		EQ.GUNMETAL if lightning else EQ.ASH_WOOD)
	m.lathe([Vector2(0.0, -0.12), Vector2(0.02, -0.12), Vector2(0.02, 0.14), Vector2(0.0, 0.14)], 10, Transform3D.IDENTITY, EQ.LEATHER)
	m.lathe([Vector2(0.0, -0.96), Vector2(0.006, -0.96), Vector2(0.02, -0.78), Vector2(0.02, -0.73), Vector2(0.0, -0.73)], 10,
		Transform3D.IDENTITY, EQ.GOLD if lightning else EQ.BRONZE_DARK)   # the butt spike
	hd.lathe([Vector2(0.0, 0.96), Vector2(0.021, 0.96), Vector2(0.019, 1.08), Vector2(0.012, 1.11), Vector2(0.0, 1.11)], 10,
		Transform3D.IDENTITY, EQ.GOLD if lightning else EQ.BRONZE_DARK)   # the socket
	# The leaf-shaped head (in the YZ plane, its midrib thick, its edges thin).
	var poly := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var t := float(i) / n
		poly.append(Vector2(lerpf(1.07, 1.46, t), 0.055 * sin(pow(t, 0.7) * PI) * (1.0 - t * 0.25)))
	for i in range(n, -1, -1):
		var t := float(i) / n
		poly.append(Vector2(lerpf(1.07, 1.46, t), -0.055 * sin(pow(t, 0.7) * PI) * (1.0 - t * 0.25)))
	hd.blade(poly, func(p: Vector2) -> float: return lerpf(0.02, 0.003, clampf(absf(p.y) / 0.05, 0.0, 1.0)), EQ.BLUE_STEEL if lightning else EQ.BRONZE)
	if lightning:
		for sx in [-1.0, 1.0]:
			hd.tube_path([Vector3(sx * 0.0105, 1.1, 0.0), Vector3(sx * 0.0105, 1.38, 0.0)], 0.004, EQ.GLOW_STORM)
		for y in [0.75, 0.83, 0.91]:
			m.tube_loop(12, func(u: float) -> Vector3:
				var a := u * TAU
				return Vector3(cos(a) * 0.02, y, sin(a) * 0.02), 0.004, EQ.GLOW_STORM)
	out["span"] = [-0.96, 1.46]
