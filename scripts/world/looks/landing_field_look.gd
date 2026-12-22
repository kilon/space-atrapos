class_name LandingFieldLook
extends RefCounted
## A town's landing pads' look (CosmosLandingField puts them in and flies their
## traffic): each pad a slab of the empire's paint with its iron kerb, the hazard band
## round it and a line of the accent, the roundel (its emblem) in its middle, a chevron
## at its nose end, lamps round its edges and in housings at its corners; the field's
## control tower (its glazed cab lit by night, its beacon). One mesh in EmpireKit's zones,
## one of lamps (the town shader's lamp slot), and their solids. Where the pads go:
## CosmosLandingField.pads_of / tower_of (the town's layout).
## Edited live in Morpheas (Talos): this file is the "Landing fields" entry's source.


## Its properties (AssetProps: Morpheas's sliders - their defaults the field as the game lays it).
## As ECurve quad cages (station_ec.gd - track S2, always): each pad, beacon and the tower a layer of its own
## (the output's "ecm"); the lamps' quads recorded too (`lamps()`); solids, joints the same data.
const SEC := preload("res://scripts/world/models/station_ec.gd")
const PROPS := [
	["Field", [
		["field_spread", 1.0, 0.6, 1.8, "How far apart the pads stand (x their own), spread from the field's middle."],
		["tower_x", 0.0, -30.0, 30.0, "The control tower moved along the field (m)."],
		["tower_z", 0.0, -30.0, 30.0, "The control tower moved across the field (m)."],
	]],
	["Paint", [
		["kerb_paint", 0, ["iron (the design's own)", "steel", "gold", "the empire's paint"], "What the pads' kerbs are made of."],
	]],
	["Lights", [
		["lights", 0, ["the design's own", "none"], "The field's lamps: its pads' edge lights, its beacons, the tower's lit windows - or none."],
	]],
]

## Its parts (AssetParts): the pads, the beacons round them, the control tower.
const PARTS := [
	["pads", "Pads", "Landing pads", [
		["Deck", [
			["deck_length", 1.0, 0.5, 1.6, "Each pad's length, out from the town (x its own)."],
			["deck_width", 1.0, 0.5, 1.6, "Each pad's width (x its own)."],
			["deck_raise", 0.0, -0.3, 1.5, "The decks' tops raised over their own height (m)."],
			["kerb_out", 1.0, 0.0, 4.0, "How far the iron kerb reaches out round each deck (x its own)."],
			["kerb_height", 1.0, 0.3, 4.0, "How tall the kerb stands (x its own)."],
			["deck_paint", 0, ["the empire's paint", "the accent", "iron", "steel"], "What the decks are painted."],
		]],
		["Markings", [
			["hazard_width", 1.0, 0.2, 3.0, "How wide the hazard band round each deck is (x its own)."],
			["hazard_inset", 1.0, 0.3, 3.0, "How far in from the deck's edge the hazard band runs (x its own)."],
			["hazard_paint", 0, ["hazard bands", "the accent", "gold", "the empire's paint"], "What the hazard band round each deck is painted."],
			["accent_width", 1.0, 0.2, 4.0, "How wide the accent line inside the band is (x its own)."],
			["accent_inset", 1.0, 0.5, 2.0, "How far in the accent line runs (x its own)."],
			["roundel_size", 1.0, 0.2, 1.8, "The roundel's size in each deck's middle (x its own)."],
			["roundel_segments", 28, 6, 64, "How round the roundel is: its sides."],
			["chevrons", 1, 0, 4, "How many chevrons point the way out at each deck's nose end."],
			["chevron_size", 1.0, 0.3, 2.5, "The chevrons' size (x their own)."],
			["chevron_inset", 1.0, 0.4, 3.0, "How far in from the nose end the chevrons start (x their own)."],
		]],
		["Edge lights", [
			["edge_light_width", 1.0, 0.3, 4.0, "How wide the glowing line round each deck is (x its own)."],
			["edge_light_inset", 1.0, 0.3, 6.0, "How far in from the edge the glowing line runs (x its own)."],
		]],
	]],
	["beacons", "Beacons", "Landing beacons", [
		["Housing", [
			["housing_size", 1.0, 0.4, 3.0, "The beacons' housings' size across (x their own)."],
			["housing_height", 1.0, 0.4, 4.0, "How tall the housings stand (x their own)."],
			["housing_out", 1.0, 0.0, 4.0, "How far out from the decks' corners they stand (x their own)."],
			["housing_turn", 0.0, 0.0, 45.0, "The housings turned on the ground (degrees)."],
			["housing_shape", 0, ["box", "drum"], "The housings' shape."],
			["housing_paint", 0, ["iron", "steel", "the empire's paint", "the accent", "gold"], "What the housings are made of."],
			["footing", 0.0, 0.0, 0.6, "A footing slab under each housing (m thick; 0 none)."],
		]],
		["Placing", [
			["corner_beacons", 0, ["all four corners", "the far ones", "the near ones"], "Which of each pad's corners have a beacon."],
			["side_beacons", 0, 0, 4, "Beacons along each pad's long sides too."],
		]],
		["Lamp", [
			["lamp_size", 1.0, 0.3, 3.0, "The beacons' lamps' size across (x their own)."],
			["lamp_height", 1.0, 0.3, 4.0, "How tall the lamps are (x their own)."],
			["mast", 0.0, 0.0, 3.0, "Each lamp raised on a mast this tall (m; 0 on its housing)."],
			["lamp_shift", 0.0, -1.0, 1.0, "The lamps moved along their housings, out from the town or in (m)."],
			["lamp_tiers", 1, 1, 3, "Lamps stacked one over another on each beacon."],
			["hood", 0, ["none", "a cap", "a cage"], "Over each lamp: nothing, a cap, or a cage of posts under a cap."],
		]],
	]],
	["tower", "Control tower", "Control towers", [
		["Base", [
			["plinth_size", 1.0, 0.5, 2.0, "The tower's plinth's size across (x its own)."],
			["plinth_height", 1.0, 0.3, 4.0, "How tall the plinth stands (x its own)."],
			["shaft_width", 1.0, 0.5, 2.0, "The shaft's width (x its own)."],
			["shaft_height", 1.0, 0.4, 3.0, "How tall the shaft is (x its own): everything over it raised with it."],
			["shaft_turn", 0.0, 0.0, 45.0, "The shaft turned (degrees)."],
			["shaft_paint", 0, ["the empire's paint", "iron", "steel", "the accent"], "What the shaft is painted."],
			["tower_roundel", 1.0, 0.2, 2.0, "The roundels on its shaft (x their own)."],
			["roundel_height", 1.0, 0.3, 1.6, "How high up the shaft the roundels are (x their own)."],
		]],
		["Cab", [
			["cab_size", 1.0, 0.6, 2.0, "The glazed cab's size across (x its own): its floor, windows, posts and roof."],
			["cab_height", 1.0, 0.5, 2.5, "How tall the cab's windows are (x their own)."],
			["cab_posts", 1.0, 0.3, 3.0, "How thick the cab's corner posts are (x their own)."],
			["roof_overhang", 1.0, 0.0, 4.0, "How far the roof reaches out over the cab (x its own)."],
			["roof_thickness", 1.0, 0.3, 4.0, "How thick the roof is (x its own)."],
			["gold_band", 1.0, 0.2, 4.0, "How thick the gold band on the roof is (x its own)."],
		]],
		["Mast", [
			["mast_height", 1.0, 0.1, 3.0, "How tall the mast on the roof is (x its own)."],
			["mast_thickness", 1.0, 0.3, 3.0, "How thick the mast is (x its own)."],
			["beacon_size", 1.0, 0.3, 3.0, "The beacon on top's size (x its own)."],
		]],
	]],
]


## A town's pads: params {site (CosmosTown.sites' record: kind, seed, r, empire), props (its properties' values -
## AssetProps.values; none: the game's), split (its parts kept apart)} (any thread).
static func build(_seed: int, params: Dictionary) -> Dictionary:
	return make(params["site"], params.get("props", {}), bool(params.get("split", false)))


## A town's pads, made (a worker): {deck: mesh arrays (EmpireKit's zones), lamps: mesh arrays
## (the town shader's lamp slot), solids: [AABB]} - town-local. `v`: its properties' values ({} the
## game's: its own); `split`: also {parts: {id: [deck arrays, lamps arrays]}, joints} (AssetParts).
static func make(site: Dictionary, v := {}, split := false) -> Dictionary:
	var m := SEC.mesher("field")
	var L := lamps()
	var ms := {}   # (split: each part's own - a pad, a beacon, the tower: "<kind>#<n>")
	var ls := {}
	var g := func(k: String, d: Variant) -> Variant: return v.get(k, d)
	var dark := int(g.call("lights", 0)) == 1   # (no lamps: their faces kept aside, never drawn)
	var L0 := L
	var use := func(id: String) -> Array:
		if not split:
			SEC.part(m, id)
			SEC.part(L.get_meta("ec", false), id)
			return [m, L if not dark else _Lamps.new()]
		if not ms.has(id):
			ms[id] = EmpireKit.Mesher.new()
			ls[id] = _Lamps.new()
		return [ms[id], ls[id] if not dark else _Lamps.new()]
	var solids: Array = []
	var joints: Array = []
	var sub := func(id: String, parent: String, at: Vector3, dir: Vector3) -> Array:   # (split: a piece of its own on `parent`)
		if split and not ms.has(id):
			joints.append([parent, id, at, dir, Vector3(1, 0, 0) if absf(dir.y) > 0.9 else Vector3.UP])
		return use.call(id)
	var pads := CosmosLandingField.pads_of(site)
	var cen := Vector3.ZERO
	for p in pads:
		cen += (p["at"] as Vector3) / pads.size()
	var spread := float(g.call("field_spread", 1.0))
	var DZ: int = [EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.IRON, EmpireKit.STEEL][int(g.call("deck_paint", 0))]
	var KZ: int = [EmpireKit.IRON, EmpireKit.STEEL, EmpireKit.GOLD, EmpireKit.MAIN][int(g.call("kerb_paint", 0))]
	var HZ: int = [EmpireKit.HAZARD, EmpireKit.ACCENT, EmpireKit.GOLD, EmpireKit.MAIN][int(g.call("hazard_paint", 0))]
	var BZ: int = [EmpireKit.IRON, EmpireKit.STEEL, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.GOLD][int(g.call("housing_paint", 0))]
	var nb := 0
	for p in pads:
		var pid := "pads#%d" % int(p["id"])
		var c: Vector3 = p["at"]
		c += (c - cen) * (spread - 1.0)
		var sz: Vector2 = p["size"]
		sz *= Vector2(float(g.call("deck_length", 1.0)), float(g.call("deck_width", 1.0)))
		var hx := sz.x * 0.5
		var hz := sz.y * 0.5
		var mL: Array = use.call(pid)
		var pm: EmpireKit.Mesher = mL[0]
		var pL = mL[1]
		# The deck: a slab of the empire's paint, its kerb dark iron.
		var dr := float(g.call("deck_raise", 0.0))
		pm.boxat(Vector3(sz.x, CosmosLandingField.DECK + 0.4 + dr, sz.y), Vector3(c.x, (CosmosLandingField.DECK - 0.4) * 0.5 + dr * 0.5, c.z), DZ)
		var ko := 0.6 * float(g.call("kerb_out", 1.0))
		pm.boxat(Vector3(sz.x + ko, 0.3 * float(g.call("kerb_height", 1.0)), sz.y + ko), Vector3(c.x, -0.12, c.z), KZ)
		var y := CosmosLandingField.DECK + 0.012 + dr
		var top := Vector3(c.x, y, c.z)
		var hm: EmpireKit.Mesher = sub.call(pid + "-hazard", pid, top, Vector3.UP)[0]   # (split: its markings, its lights pieces of their own)
		var am: EmpireKit.Mesher = sub.call(pid + "-lines", pid, top, Vector3.UP)[0]
		var rm: EmpireKit.Mesher = sub.call(pid + "-roundel", pid, top, Vector3.UP)[0]
		var cm: EmpireKit.Mesher = sub.call(pid + "-chevrons", pid, top + Vector3(hx - 4.6, 0, 0), Vector3.UP)[0]
		var eL = sub.call(pid + "-lights", pid, top, Vector3.UP)[1]
		# The hazard band round it, a line of the accent inside it.
		var hw := float(g.call("hazard_width", 1.0))
		var hi := 1.1 * float(g.call("hazard_inset", 1.0))
		var aw := float(g.call("accent_width", 1.0))
		var ai := 2.6 * float(g.call("accent_inset", 1.0))
		for e in 4:
			var along_x := e < 2
			var sd := -1.0 if e % 2 == 0 else 1.0
			if along_x:
				_strip(hm, Vector3(c.x, y, c.z + sd * (hz - hi)), Vector2(sz.x - 1.2, 1.0 * hw), HZ)
				_strip(am, Vector3(c.x, y, c.z + sd * (hz - ai)), Vector2(sz.x - 4.2, 0.35 * aw), EmpireKit.ACCENT)
			else:
				_strip(hm, Vector3(c.x + sd * (hx - hi), y, c.z), Vector2(1.0 * hw, sz.y - 4.2), HZ)
				_strip(am, Vector3(c.x + sd * (hx - ai), y, c.z), Vector2(0.35 * aw, sz.y - 4.9), EmpireKit.ACCENT)
		_deck_marks(pm, Vector3(c.x, y - 0.006, c.z), hx, hz)
		_kerb_dress(pm, c, hx, hz, CosmosLandingField.DECK + dr)
		# The roundel (its emblem) in its middle; a chevron at its nose end (the town's x: out).
		rm.disc(Vector3(c.x, y + 0.006, c.z), Vector3.UP, Vector3(-1, 0, 0), minf(hx, hz) * 0.42 * float(g.call("roundel_size", 1.0)), EmpireKit.ROUNDEL, int(g.call("roundel_segments", 28)))
		var cs := float(g.call("chevron_size", 1.0))
		for j in int(g.call("chevrons", 1)):
			var nose := c.x + hx - 4.6 * float(g.call("chevron_inset", 1.0)) - j * 3.2 * cs
			for sd in [-1.0, 1.0]:
				var a := Vector3(nose, y + 0.004, c.z)
				var b := Vector3(nose - 2.6 * cs, y + 0.004, c.z + sd * 3.0 * cs)
				var dir := (b - a).normalized()
				var side := Vector3(-dir.z, 0, dir.x) * 0.45 * cs
				cm.quad(a - side, b - side, b + side, a + side, EmpireKit.ACCENT, Vector3(c.x, -1.0, c.z))
		# Its lamps: a glowing line just in from each edge, a lamp in housings at its corners and along its sides.
		var lw := 0.22 * float(g.call("edge_light_width", 1.0))
		var li := 0.3 * float(g.call("edge_light_inset", 1.0))
		for e in 4:
			var along_x := e < 2
			var sd := -1.0 if e % 2 == 0 else 1.0
			if along_x:
				eL.strip(Vector3(c.x, y + 0.004, c.z + sd * (hz - li)), Vector2(sz.x - 0.6, lw))
			else:
				eL.strip(Vector3(c.x + sd * (hx - li), y + 0.004, c.z), Vector2(lw, sz.y - 0.6))
		var ho := 0.7 * float(g.call("housing_out", 1.0))
		var spots: Array = []
		for ex in [-1.0, 1.0]:
			for ez in [-1.0, 1.0]:
				if int(g.call("corner_beacons", 0)) == (1 if ex < 0.0 else 2):
					continue
				spots.append(Vector3(c.x + ex * (hx + ho), 0.0, c.z + ez * (hz + ho)))
		var ns := int(g.call("side_beacons", 0))
		for k in ns:
			for ez in [-1.0, 1.0]:
				spots.append(Vector3(c.x + hx * (-1.0 + 2.0 * (k + 1) / (ns + 1)), 0.0, c.z + ez * (hz + ho)))
		for q: Vector3 in spots:
			nb += 1
			var bL: Array = use.call("beacons#%d" % nb)
			joints.append([pid, "beacons#%d" % nb, q, Vector3.UP, Vector3(1, 0, 0)])
			_beacon(bL[0], bL[1], q, g, BZ)
		solids.append(AABB(Vector3(c.x - hx, -0.4, c.z - hz), Vector3(sz.x, CosmosLandingField.DECK + 0.4, sz.y)))
	var tw = CosmosLandingField.tower_of(site) if str(site.get("kind", "")) != "city" else null   # (a city's: its spaceport's - spaceport_look.gd)
	if tw != null:
		var at := (tw as Vector3) + Vector3(float(g.call("tower_x", 0.0)), 0.0, float(g.call("tower_z", 0.0)))
		var tL: Array = use.call("tower")
		_tower(tL[0], tL[1], at, solids, g, sub if split else Callable())
	var out := {"deck": m.arrays(), "lamps": L0.arrays(), "solids": solids}   # (arrays: their meshes made on the main thread - meshes made on workers race in the renderer)
	if SEC.is_rec(m):
		out["ecm"] = SEC.model("Landing field", [m, L0.get_meta("ec", false)])
	if split:   # (each part's own: {id: [deck arrays, lamps arrays]}, where each beacon stands on its pad)
		out["parts"] = {}
		for k in ms:
			var none := []   # (a piece only of lamps: no deck faces)
			none.resize(Mesh.ARRAY_MAX)
			none[Mesh.ARRAY_VERTEX] = PackedVector3Array()
			out["parts"][k] = [(ms[k] as EmpireKit.Mesher).arrays() if not str(k).ends_with("-lights") else none, (ls[k] as _Lamps).arrays()]
		out["joints"] = joints
	return out


## A beacon on `q` (its foot): its housing (iron, or as `g` - its properties - make it), its lamp on it.
static func _beacon(m: EmpireKit.Mesher, L, q: Vector3, g: Callable, zone: int) -> void:
	var hs := float(g.call("housing_size", 1.0))
	var hh := float(g.call("housing_height", 1.0))
	var ft := float(g.call("footing", 0.0))
	var yaw := deg_to_rad(float(g.call("housing_turn", 0.0)))
	if ft > 0.0:
		m.boxat(Vector3(1.1 * hs, ft, 1.1 * hs), q + Vector3(0, ft * 0.5, 0), EmpireKit.IRON, yaw)
	if int(g.call("housing_shape", 0)) == 1:
		m.cyl(q + Vector3(0, ft, 0), q + Vector3(0, ft + 0.36 * hh, 0), 0.38 * hs, 0.34 * hs, zone, 12)
	else:
		m.boxat(Vector3(0.7 * hs, 0.36 * hh, 0.7 * hs), q + Vector3(0, 0.18 * hh + ft, 0), zone, yaw)
	var top := 0.36 * hh + ft
	var ms := float(g.call("mast", 0.0))
	if ms > 0.0:
		m.cyl(q + Vector3(0, top, 0), q + Vector3(0, top + ms, 0), 0.06, 0.05, EmpireKit.STEEL, 8)
	var ls := float(g.call("lamp_size", 1.0))
	var lh := float(g.call("lamp_height", 1.0))
	var lq := q + Vector3(float(g.call("lamp_shift", 0.0)), top + ms, 0)
	var n := int(g.call("lamp_tiers", 1))
	for t in n:
		L.box(lq + Vector3(0, t * 0.3 * lh, 0), Vector3(0.42 * ls, 0.2 * lh, 0.42 * ls))
	# (2026-12-22: a skirt round its foot, a gold collar under the lamp, four fins holding it)
	m.boxat(Vector3(1.0 * hs, 0.12 * hh, 1.0 * hs), q + Vector3(0, ft + 0.06 * hh, 0), EmpireKit.STEEL, yaw)
	m.boxat(Vector3(0.56 * ls, 0.05, 0.56 * ls), lq + Vector3(0, -0.085 * lh, 0), EmpireKit.GOLD, yaw)
	for i in 4:
		var fb := Basis(Vector3.UP, yaw + PI * 0.25 + i * PI * 0.5)
		m.box(Vector3(0.07 * ls, 0.42 * lh, 0.16 * ls), Transform3D(fb, lq + Vector3(0, 0.05 * lh, 0) + fb * Vector3(0, 0, 0.35 * ls)), EmpireKit.STEEL)
	var hood := int(g.call("hood", 0))
	if hood > 0:
		var cap := lq + Vector3(0, (n - 1) * 0.3 * lh + 0.1 * lh + 0.12, 0)
		m.boxat(Vector3(0.6 * ls, 0.06, 0.6 * ls), cap, EmpireKit.STEEL)
		if hood == 2:
			for ex in [-1.0, 1.0]:
				for ez in [-1.0, 1.0]:
					m.boxat(Vector3(0.04, cap.y - lq.y, 0.04), Vector3(lq.x + ex * 0.27 * ls, (cap.y + lq.y) * 0.5, lq.z + ez * 0.27 * ls), EmpireKit.STEEL)


## A deck's plates and markings (2026-12-22), under its bands and roundel: the seams between its plates, a ring round
## the roundel broken into arcs, ticks round it each 30 degrees, brackets where a ship's legs come down.
static func _deck_marks(m: EmpireKit.Mesher, top: Vector3, hx: float, hz: float) -> void:
	var nx := maxi(int(hx * 2.0 / 6.5), 2)
	var nz := maxi(int(hz * 2.0 / 6.5), 2)
	for i in range(1, nx):
		_strip(m, top + Vector3(-hx + hx * 2.0 * i / nx, 0, 0), Vector2(0.09, hz * 2.0 - 0.8), EmpireKit.IRON)
	for i in range(1, nz):
		_strip(m, top + Vector3(0, -0.001, -hz + hz * 2.0 * i / nz), Vector2(hx * 2.0 - 0.8, 0.09), EmpireKit.IRON)
	var r := minf(hx, hz)
	var arc := func(r0: float, r1: float, a0: float, a1: float, zone: int, n: int, up: float) -> void:
		for k in n:
			var p0 := Vector3(cos(lerpf(a0, a1, float(k) / n)), 0, sin(lerpf(a0, a1, float(k) / n)))
			var p1 := Vector3(cos(lerpf(a0, a1, float(k + 1) / n)), 0, sin(lerpf(a0, a1, float(k + 1) / n)))
			var t := top + Vector3(0, up, 0)
			m.quad(t + p0 * r0, t + p0 * r1, t + p1 * r1, t + p1 * r0, zone, t - Vector3.UP)
	for q in 4:
		var a := q * PI * 0.5 + PI * 0.25
		arc.call(r * 0.5, r * 0.545, a - 0.62, a + 0.62, EmpireKit.GOLD, 7, 0.004)
		arc.call(r * 0.56, r * 0.64, a - 0.3, a + 0.3, EmpireKit.ACCENT, 4, 0.004)
	for k in 12:
		if k % 3 != 0:
			var a := TAU * k / 12.0
			arc.call(r * 0.66, r * 0.71, a - 0.012, a + 0.012, EmpireKit.IRON, 1, 0.004)
	for ex: float in [-1.0, 1.0]:   # (the brackets: an L each corner of where it stands)
		for ez: float in [-1.0, 1.0]:
			var c := top + Vector3(ex * hx * 0.62, 0.003, ez * hz * 0.62)
			_strip(m, c - Vector3(ex * 0.9, 0, 0), Vector2(1.8, 0.24), EmpireKit.ACCENT)
			_strip(m, c - Vector3(0, 0, ez * 1.02), Vector2(0.24, 1.56), EmpireKit.ACCENT)


## Round a deck's edge (2026-12-22): a steel lip each side, buttresses against its flanks, a gold foot at each corner.
static func _kerb_dress(m: EmpireKit.Mesher, c: Vector3, hx: float, hz: float, top: float) -> void:
	for sd: float in [-1.0, 1.0]:
		m.boxat(Vector3(hx * 2.0 - 1.0, 0.1, 0.16), Vector3(c.x, top - 0.07, c.z + sd * (hz + 0.05)), EmpireKit.STEEL)
		m.boxat(Vector3(0.16, 0.1, hz * 2.0 - 1.0), Vector3(c.x + sd * (hx + 0.05), top - 0.07, c.z), EmpireKit.STEEL)
		for se: float in [-1.0, 1.0]:
			m.boxat(Vector3(0.9, top + 0.38, 0.9), Vector3(c.x + sd * (hx - 0.33), (top - 0.4) * 0.5 - 0.01, c.z + se * (hz - 0.33)), EmpireKit.GOLD)
		var n := maxi(int(hx * 2.0 / 5.0), 2)
		for i in n:
			m.boxat(Vector3(0.5, top + 0.3, 0.3), Vector3(c.x - hx + hx * 2.0 * (i + 0.5) / n, (top - 0.4) * 0.5 - 0.03, c.z + sd * (hz + 0.08)), EmpireKit.ACCENT)


## The tower's dress (2026-12-22): a stepped foot, a column at each corner of its shaft - tapering down, a black and gold
## head - a line of light up its faces, struts out under the cab, a brow over its windows, a dish and aerials on the roof.
static func _tower_dress(m: EmpireKit.Mesher, L, at: Vector3, sw: float, sh: float, cs: float, d0: float, d1: float, dc: float, dr: float) -> void:
	var h0 := 0.8 + d0
	var h1 := 8.9 + d1
	m.boxat(Vector3(5.2 * sw, 0.5, 5.2 * sw), at + Vector3(0, h0 + 0.2, 0), EmpireKit.STEEL)
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			var p := at + Vector3(ex * 2.0 * sw, 0, ez * 2.0 * sw)
			m.cyl(p + Vector3(0, h0 + 0.4, 0), p + Vector3(0, h1 - 0.9, 0), 0.27, 0.36, EmpireKit.ACCENT, 14, false)
			m.cyl(p + Vector3(0, h1 - 0.9, 0), p + Vector3(0, h1 - 0.55, 0), 0.4, 0.54, EmpireKit.IRON, 14)
			m.boxat(Vector3(1.14, 0.2, 1.14), p + Vector3(0, h1 - 0.45, 0), EmpireKit.GOLD)
			m.cyl(p + Vector3(0, h1 - 0.3, 0), at + Vector3(ex * 3.1 * cs, 9.5 + d1, ez * 3.1 * cs), 0.16, 0.12, EmpireKit.STEEL, 8)
	for k in 4:
		var b := Basis(Vector3.UP, k * PI * 0.5)
		if k % 2 == 0:   # (the faces with no roundel: slats, a line of light between them)
			for i in 6:
				m.box(Vector3(1.9 * sw, 0.16, 0.2), Transform3D(b, at + b * Vector3(0, lerpf(h0 + 1.4, h1 - 1.6, i / 5.0), 2.0 * sw)), EmpireKit.STEEL)
			L.box(at + b * Vector3(0, (h0 + h1) * 0.5, 2.0 * sw + 0.06), Vector3(0.16, h1 - h0 - 2.6, 0.16))
		m.box(Vector3(7.4 * cs, 0.12, 0.7), Transform3D(b * Basis(Vector3.RIGHT, 0.3), at + b * Vector3(0, 12.42 + dc, 3.75 * cs)), EmpireKit.MAIN)
		m.box(Vector3(0.14, 2.0 + dc - d1 - 0.8, 0.12), Transform3D(b, at + b * Vector3(0, 11.4 + (d1 + dc) * 0.5 - 0.1, 3.18 * cs)), EmpireKit.STEEL)
	var rt := at + Vector3(0, 13.14 + dr, 0)
	m.cyl(rt + Vector3(0, -0.1, 0), rt + Vector3(0, 0.5, 0), 1.25, 0.9, EmpireKit.IRON, 16)
	var dq := rt + Vector3(2.1 * cs, 0, -1.9 * cs)   # (the dish, tipped up and out)
	var dir := Vector3(0.5, 0.75, -0.45).normalized()
	m.cyl(dq - Vector3(0, 0.1, 0), dq + Vector3(0, 0.75, 0), 0.16, 0.12, EmpireKit.STEEL, 10)
	m.cyl(dq + Vector3(0, 0.7, 0), dq + Vector3(0, 0.7, 0) + dir * 0.42, 0.22, 1.05, EmpireKit.MAIN, 18, false)
	m.disc(dq + Vector3(0, 0.7, 0) + dir * 0.3, dir, Vector3.UP, 0.76, EmpireKit.STEEL, 18)
	m.cyl(dq + Vector3(0, 0.7, 0) + dir * 0.3, dq + Vector3(0, 0.7, 0) + dir * 1.05, 0.05, 0.09, EmpireKit.GOLD, 8)
	for i in 3:
		var a := rt + Vector3(-2.3 * cs, -0.1, (-1.6 + i * 1.6) * cs)
		m.cyl(a, a + Vector3(0, 1.5 + 0.7 * i, 0), 0.05, 0.03, EmpireKit.STEEL, 6)


## A flat band on the deck (its middle, its size x by z), facing up.
static func _strip(m: EmpireKit.Mesher, mid: Vector3, size: Vector2, zone: int) -> void:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	m.quad(mid + Vector3(-hx, 0, -hz), mid + Vector3(hx, 0, -hz), mid + Vector3(hx, 0, hz), mid + Vector3(-hx, 0, hz), zone, mid - Vector3.UP)


## The field's control tower at `at` (its foot): a plinth, a shaft (the roundel on it),
## the glazed cab (lit by night), its roof, the mast and its beacon. `g`: its properties (each
## height a change on the one under it: none moved, every piece where it was).
static func _tower(m: EmpireKit.Mesher, L, at: Vector3, solids: Array, g := func(_k, d): return d, sub := Callable()) -> void:
	var tl := [m, L]   # (split: what's drawn next a piece of its own - _to)
	var k := func(key: String) -> float: return float(g.call(key, 1.0))
	var ps: float = k.call("plinth_size")
	var ph: float = k.call("plinth_height")
	var sw: float = k.call("shaft_width")
	var sh: float = k.call("shaft_height")
	var cs: float = k.call("cab_size")
	var ch: float = k.call("cab_height")
	var ro := 1.2 * (float(k.call("roof_overhang")) - 1.0)
	var rt: float = k.call("roof_thickness")
	var gb: float = k.call("gold_band")
	var mh: float = k.call("mast_height")
	var mt: float = k.call("mast_thickness")
	var bs: float = k.call("beacon_size")
	var d0 := 0.8 * (ph - 1.0)                 # (the plinth's top moved)
	var d1 := d0 + 8.6 * (sh - 1.0)            # (the shaft's)
	var dc := d1 + 2.8 * (ch - 1.0)            # (the cab's)
	var dr := dc + 0.45 * (rt - 1.0) + 0.12 * (gb - 1.0)   # (the roof's)
	var SZ: int = [EmpireKit.MAIN, EmpireKit.IRON, EmpireKit.STEEL, EmpireKit.ACCENT][int(g.call("shaft_paint", 0))]
	m.boxat(Vector3(6.4 * ps, 0.8 * ph, 6.4 * ps), at + Vector3(0, 0.4 * ph, 0), EmpireKit.IRON)
	m.boxat(Vector3(4.0 * sw, 8.6 * sh, 4.0 * sw), at + Vector3(0, 0.8 + 4.3 + (d0 + 4.3 * (sh - 1.0)), 0), SZ, deg_to_rad(float(g.call("shaft_turn", 0.0))))
	m.boxat(Vector3(4.3 * sw, 0.5, 4.3 * sw), at + Vector3(0, 9.15 + d1, 0), EmpireKit.ACCENT)
	for sd in [-1.0, 1.0]:   # (the roundel toward the field and away)
		tl = _to(sub, tl, at, "tower-roundel%d" % (2 if sd > 0.0 else 1), "tower", Vector3(sd * 2.0, 5.2, 0), Vector3(sd, 0, 0))
		m = tl[0]
		L = tl[1]
		m.disc(at + Vector3(sd * (2.02 + 2.0 * (sw - 1.0)), 5.2 + d0 + 4.4 * (sh * float(k.call("roundel_height")) - 1.0), 0), Vector3(sd, 0, 0), Vector3.UP, 1.5 * float(k.call("tower_roundel")), EmpireKit.ROUNDEL, 24)
	tl = _to(sub, tl, at, "tower-cab", "tower", Vector3(0, 9.4 + d1, 0))
	m = tl[0]
	L = tl[1]
	m.boxat(Vector3(7.0 * cs, 0.4, 7.0 * cs), at + Vector3(0, 9.6 + d1, 0), EmpireKit.IRON)   # (the cab's floor)
	var cp: float = k.call("cab_posts")
	var pn := 0
	for ex in [-1.0, 1.0]:
		for ez in [-1.0, 1.0]:
			pn += 1
			tl = _to(sub, tl, at, "tower-post%d" % pn, "tower-cab", Vector3(ex * 3.3 * cs, 9.8 + d1, ez * 3.3 * cs))
			m = tl[0]
			L = tl[1]
			m.boxat(Vector3(0.35 * cp, 2.8 * ch, 0.35 * cp), at + Vector3(ex * 3.3 * cs, 11.2 + d1 + 1.4 * (ch - 1.0), ez * 3.3 * cs), EmpireKit.STEEL)
	tl = _to(sub, tl, at, "tower-cab", "tower", Vector3(0, 9.4 + d1, 0))
	m = tl[0]
	L = tl[1]
	m.boxat(Vector3(6.4 * cs, 0.6, 6.4 * cs), at + Vector3(0, 10.1 + d1, 0), EmpireKit.MAIN)   # (under its windows)
	L.box(at + Vector3(0, 11.4 + d1 + 1.0 * (ch - 1.0), 0), Vector3(6.3 * cs, 2.0 * ch, 6.3 * cs))   # (its windows: lit within by night)
	tl = _to(sub, tl, at, "tower-roof", "tower-cab", Vector3(0, 12.6 + dc, 0))
	m = tl[0]
	L = tl[1]
	m.boxat(Vector3(7.6 * cs + ro, 0.45 * rt, 7.6 * cs + ro), at + Vector3(0, 12.8 + dc + 0.225 * (rt - 1.0), 0), EmpireKit.ACCENT)   # (its roof)
	m.boxat(Vector3(7.8 * cs + ro, 0.12 * gb, 7.8 * cs + ro), at + Vector3(0, 13.08 + dc + 0.45 * (rt - 1.0) + 0.06 * (gb - 1.0), 0), EmpireKit.GOLD)
	tl = _to(sub, tl, at, "tower-mast", "tower-roof", Vector3(0, 13.1 + dr, 0))
	m = tl[0]
	L = tl[1]
	m.cyl(at + Vector3(0, 13.1 + dr, 0), at + Vector3(0, 17.0 + dr + 3.9 * (mh - 1.0), 0), 0.14 * mt, 0.1 * mt, EmpireKit.STEEL, 8)
	tl = _to(sub, tl, at, "tower-beacon", "tower-mast", Vector3(0, 16.9 + dr + 3.9 * (mh - 1.0), 0))
	m = tl[0]
	L = tl[1]
	m.boxat(Vector3(0.6 * bs, 0.6 * bs, 0.6 * bs), at + Vector3(0, 17.2 + dr + 3.9 * (mh - 1.0) + 0.3 * (bs - 1.0), 0), EmpireKit.LAMP)   # (its beacon: always lit)
	_tower_dress(m, L, at, sw, sh, cs, d0, d1, dc, dr)
	solids.append(AABB(at - Vector3(3.2, 0, 3.2), Vector3(6.4, 0.8, 6.4)))
	solids.append(AABB(at + Vector3(-2.0, 0.8, -2.0), Vector3(4.0, 12.4, 4.0)))
	solids.append(AABB(at + Vector3(-3.8, 9.4, -3.8), Vector3(7.6, 3.7, 7.6)))


## (Split) The tower's piece `id` on `parent` at `p` (from its foot `at`), out along `dir`: [its mesher, its lamps] -
## `tl` (the ones it had) when not split.
static func _to(sub: Callable, tl: Array, at: Vector3, id: String, parent: String, p: Vector3, dir := Vector3.UP) -> Array:
	return sub.call(id, parent, at + p, dir) if sub.is_valid() else tl


## The lamps' faces (the town shader's slot 14 - lit by night - its flame unmoved: no rise).
## A lamps' recorder (`_Lamps`): with the cages on (SEC), its quads recorded as ECurve faces too (its meta "ec": a Rec,
## lamp layers "part:<id>") - its arrays then the cages' meshed.
static func lamps(ec: Variant = null) -> _Lamps:
	var l := _Lamps.new()
	if ec == null or bool(ec):
		l.set_meta("ec", SEC.mesher("lamps", false, true))
	return l


class _Lamps:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		var ec: Variant = get_meta("ec", false)
		if ec is Object:
			(ec as EmpireKit.Mesher).quad_n(a, b, c, d, n, n, n, n, EmpireKit.LAMP)
		var base := verts.size()
		verts.append_array([a, b, c, d])
		for k in 4:
			norms.append(n)
		if (b - a).cross(c - a).dot(n) > 0.0:   # (Godot's front faces wind clockwise)
			idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

	func strip(mid: Vector3, size: Vector2) -> void:
		var hx := size.x * 0.5
		var hz := size.y * 0.5
		quad(mid + Vector3(-hx, 0, -hz), mid + Vector3(hx, 0, -hz), mid + Vector3(hx, 0, hz), mid + Vector3(-hx, 0, hz), Vector3.UP)

	func box(mid: Vector3, size: Vector3) -> void:
		var h := size * 0.5
		var p := [mid + Vector3(-h.x, -h.y, -h.z), mid + Vector3(h.x, -h.y, -h.z), mid + Vector3(h.x, -h.y, h.z), mid + Vector3(-h.x, -h.y, h.z),
			mid + Vector3(-h.x, h.y, -h.z), mid + Vector3(h.x, h.y, -h.z), mid + Vector3(h.x, h.y, h.z), mid + Vector3(-h.x, h.y, h.z)]
		quad(p[4], p[5], p[6], p[7], Vector3.UP)
		quad(p[0], p[1], p[5], p[4], Vector3.FORWARD)
		quad(p[2], p[3], p[7], p[6], Vector3.BACK)
		quad(p[1], p[2], p[6], p[5], Vector3.RIGHT)
		quad(p[3], p[0], p[4], p[7], Vector3.LEFT)

	func mesh() -> ArrayMesh:
		var mm := ArrayMesh.new()
		mm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
		return mm

	func arrays() -> Array:
		var arr := []
		var ec: Variant = get_meta("ec", false)
		if ec is Object:   # (cages: the same quads, meshed - their lamp colour as below, no index)
			arr = (ec as EmpireKit.Mesher).arrays().duplicate()
		if ec is Object and arr.size() == Mesh.ARRAY_MAX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array and not (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			var cs := PackedColorArray()
			cs.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
			cs.fill(Color(14.0 / 255.0, 0.0, 0.0))
			arr[Mesh.ARRAY_COLOR] = cs
			return arr
		arr = []   # (the plain build: its own quads)
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		var cols := PackedColorArray()
		cols.resize(verts.size())
		cols.fill(Color(14.0 / 255.0, 0.0, 0.0))   # (slot 14, its rise 0: lit by night where it stands)
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_INDEX] = idx
		return arr
