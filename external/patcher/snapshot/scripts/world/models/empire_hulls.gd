class_name EmpireHulls
extends RefCounted
## The empires' ships (the 3D game's other ships: traders, patrols, raiders), each empire's from its
## reference sheet (external/images/<empire>_ships_1.png) in its look (EmpireKit: colours, emblem, frieze),
## built with the ships' kit (ShipKit) at their true size:
##   Athens - marble and navy, scythe wings curving forward, the owl; the big ones carry a temple's colonnade;
##   Sparta - an iron frame under cream and crimson plates, the lambda on an eight-sided shield, swept wings,
##     guns along its sides;
##   Minoa - cream and red, twin prow horns, the double axe's blades for wings;
##   Mycenae - blocks of stone banded in gold, boar's tusks at the bow, a gold dome with the rosette;
##   Ionia - marble and lapis, an Ionic column across the hull, volutes at the tips of its curling wings;
##   the Cyclades - one smooth piece of white marble, a curled prow, oars of ribs, the spiral;
##   the Sea Peoples - dark iron and red, scythes, bone spikes, a tattered sail, the skull;
##   and the independents' plain grey hulls.
## A design is small (fighters, patrols, raiders) or big (the traders), in two variants. Every one is a ship
## you could board: a smooth armoured hull, its engines, its lights; a doorway in its stern whose door lets
## down as a boarding ramp (a narrow boarding stair on the small ones), landing legs that swing out of their
## bays, wings that fold up for the ground - the moving parts posed by ShipRig - and room inside for its
## rooms (TraderInteriorLook fits them in its fuselage, a boarding bay at the door).
## Each is made on a worker (`warm`) once a size and shared by every ship that wears it: in flight one mesh
## (+ its glass), landed its body and its parts. Its fuselage follows a hand-drawn outline when Morpheas
## gives one (the guide "outline": the ship seen from above, metres at its nominal size - each section's
## half width read off it; none: as always). Recipes registered as layers of "ship" (Recipes.apply) go on
## every design made.

const SMALL := 13.0            # the half length (m) Morpheas shows a small design at - a big one
const BIG := 40.0
const VARIANTS := 2
const BIG_KINDS := ["trader", "freighter", "hauler"]

static var _cache := {}        # key -> {task, out: [the design - ShipKit.finish's], meshes...}


static func _key(emp: String, big: bool, v: int, reach := -1.0) -> String:
	if reach < 0.0:
		reach = BIG if big else SMALL
	return "%s|%d|%d|%d" % [emp, int(big), v, roundi(reach * 10.0)]


static func _emp(empire: String) -> String:
	return empire if EmpireKit.LOOKS.has(empire) else ""


## Starts the builds of an empire's ships (and the raiders', the independents') on workers: the kinds
## that fly most (its patrols, its traders) - the others when one's about to launch (`ready`).
static func warm(empires: Array) -> void:
	for e in empires:
		var emp := _emp(str(e))
		for kind in (["pirate"] if emp == "pirates" else ["patrol", "trader"]):
			for v in VARIANTS:
				var reach := CosmosHull.size_of(kind, emp) * 11.0
				if OS.has_feature("web"):
					_later.append([emp, kind in BIG_KINDS, v, reach])   # (a browser: one at a time once the game's in - pump; a dozen at once held its main thread back)
				else:
					_start(emp, kind in BIG_KINDS, v, reach)


static var _later: Array = []
static var _pumped := -1


## (A browser; Cosmos, a few times a second once it's built) The next queued design
## started when the last is done - unless something has asked for it already.
static func pump() -> void:
	if _pumped >= 0 and not Jobs.done(_pumped):
		return
	_pumped = -1
	while not _later.is_empty():
		var q: Array = _later.pop_front()
		if _cache.has(_key(q[0], q[1], q[2], q[3])):
			continue
		_pumped = int(_start(q[0], q[1], q[2], q[3])["task"])
		return


static func _start(emp: String, big: bool, v: int, reach: float) -> Dictionary:
	var k := _key(emp, big, v, reach)
	if _cache.has(k):
		return _cache[k]
	var entry := {"task": -1, "out": [], "full": null}
	_cache[k] = entry
	var out: Array = entry["out"]
	entry["task"] = Jobs.add(func(): out.append(_made(emp, big, v, reach)), false, "ship design")
	return entry


## (A worker) A design with the recipes registered as layers of "ship" applied (none: as built).
static func _made(emp: String, big: bool, v: int, reach: float) -> Dictionary:
	var dz := design(emp, big, v, reach)
	if Recipes.has_layers("ship"):
		var a := _layered([dz["full"], dz["glass"]], emp, big, v)
		var b := _layered([dz["core"], dz["glass"]], emp, big, v)
		dz["full"] = a[0]
		dz["core"] = b[0]
		dz["glass"] = a[1]
		dz["extra"] = a[2]
	return dz


## A design ([hull, glass]) with the recipes registered as layers of "ship" applied (Recipes.apply - none:
## as built): the hull and its glass back as they were named, the parts the layers add after them
## ([arrays, material]...).
static func _layered(b: Array, emp: String, big: bool, v: int) -> Array:
	if not Recipes.has_layers("ship"):
		return b
	var parts := Recipes.apply("ship", [{"arrays": b[0], "material": "hull:" + emp, "name": "Hull"}, {"arrays": b[1], "material": "glass", "name": "Glass"}],
		v, {"emp": emp, "big": big})
	var hull: Array = []
	var glass: Array = []
	var extra: Array = []
	for p in parts:
		match str(p.get("path", "")):
			"Hull":
				hull.append(p)
			"Glass":
				glass.append(p)
			_:
				extra.append([Recipes.arrays_of([p]), p.get("material", "plain")])
	var none := []
	none.resize(Mesh.ARRAY_MAX)
	none[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	var h: Array = Recipes.arrays_of(hull) if not hull.is_empty() else b[0]   # (the hull hidden by a layer: kept - a ship has a body)
	return [h, Recipes.arrays_of(glass) if not glass.is_empty() else none, extra]


## A design's meshes (waited for if it isn't made): its cache entry - "full" (the ship as it flies), "core"
## (its body without what moves), "glass", "parts" ([{name, mesh, at, parent, moves}]), "extra" (a layer's
## parts: [mesh, material]), "lay", "box".
static func _meshes(emp: String, big: bool, v: int, reach: float) -> Dictionary:
	var e := _start(emp, big, v, reach)
	if int(e["task"]) >= 0:
		Jobs.wait(int(e["task"]))
		e["task"] = -1
	if e["full"] == null:
		var dz: Dictionary = e["out"][0]
		var solid_id := "ship:" + _key(emp, big, v, reach)
		var extra: Array = []
		for x in dz.get("extra", []):   # (a layer's parts: their meshes and materials)
			if (x[0][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			var xm := ArrayMesh.new()
			xm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, x[0])
			extra.append([xm, MorpheasAdapters.material(x[1])])
		e["extra"] = extra
		for key in ["full", "core"]:
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dz[key])
			m.set_meta("verts", dz["solid"])       # (its shape as it stands landed: CosmosHullGrid's solid)
			m.set_meta("shell", dz["shell"])       # (its fuselage's skin: the rooms inside it - CosmosNpcInterior)
			m.set_meta("solid_id", solid_id)       # (one solid for both: the grid's made once)
			e[key] = m
		LodKit.later(e["full"], [dz["full"]], 0, true)   # (its levels of detail, morphing - LodKit, LodMorph)
		LodKit.later(e["core"], [dz["core"]], 0, true)   # (landed too: a port's ships, a field's, seen from far)
		e["glass"] = null
		if not (dz["glass"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			var g := ArrayMesh.new()
			g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dz["glass"])
			g.set_meta("hull_verts", dz["glass"][Mesh.ARRAY_VERTEX])   # (its canopy solid too: CosmosHullGrid)
			e["glass"] = g
		var parts: Array = []
		for p: Dictionary in dz["parts"]:
			var pm: ArrayMesh = null
			if not (p["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				pm = ArrayMesh.new()
				pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p["arrays"])
			parts.append({"name": p["name"], "mesh": pm, "at": p["at"], "parent": p["parent"], "moves": p["moves"]})
		e["parts"] = parts
		e["lay"] = dz["lay"]
		e["box"] = dz["box"]
		e["S"] = dz["S"]
	return e


## True once every design a ship of `empire` and `kind` could wear is made
## (else their builds are started): a ship is launched when its hull is ready,
## not waited for.
static func ready(empire: String, kind: String, reach := -1.0) -> bool:
	var emp := _emp(empire)
	var big := kind in BIG_KINDS
	if reach < 0.0:
		reach = CosmosHull.size_of(kind, empire) * 11.0
	var ok := true
	for v in VARIANTS:
		var e := _start(emp, big, v, reach)
		if int(e["task"]) >= 0 and not Jobs.done(int(e["task"])):
			ok = false
	return ok


## Every build done (tests, leaving the game: no task left running).
static func finish() -> void:
	for k in _cache:
		if int(_cache[k]["task"]) >= 0:
			Jobs.wait(int(_cache[k]["task"]))
			_cache[k]["task"] = -1


## A ship of `empire` ("pirates": a raider's) into `root`, `reach` its half length (m): the nozzles'
## places, for their glows. Its holder ("Hull") carries its rig (ShipRig: its legs, ramp and wings posed).
static func place(root: Node3D, empire: String, kind: String, reach: float, seed: int) -> Array:
	var emp := _emp(empire)
	var big := kind in BIG_KINDS
	var v := absi(seed) % VARIANTS
	var e := _meshes(emp, big, v, reach)
	var holder := Node3D.new()
	holder.name = "Hull"
	root.add_child(holder)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = e["full"]
	body.material_override = EmpireKit.mat("hull", emp)
	holder.add_child(body)
	LodDriver.bind(body)   # (its levels' slide measured from its box)
	if e["glass"] != null:
		var gl := MeshInstance3D.new()
		gl.name = "Glass"
		gl.mesh = e["glass"]
		gl.material_override = EmpireKit.glass()
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(gl)
	for x in e["extra"]:   # (the parts a generator layer added - Recipes)
		var xi := MeshInstance3D.new()
		xi.name = "Layer%d" % holder.get_child_count()
		xi.mesh = x[0]
		xi.material_override = x[1]
		holder.add_child(xi)
	ShipRig.attach(holder, body, e)
	var out: Array = []
	for en: Array in e["lay"]["engines"]:
		out.append(Vector3(en[0], en[1], en[2]))
	return out


## The engines of a ship placed by `place` under `root`: [[x, y, z, radius]...] (its space, m).
static func engines_of(root: Node3D) -> Array:
	var holder := root.get_node_or_null("Hull")
	var rig: Dictionary = holder.get_meta("rig", {}) if holder else {}
	return rig.get("lay", {}).get("engines", [])


# --- The builds ----------------------------------------------------------------------

## [hull arrays, glass arrays] of a design at its nominal size (as it flies: one mesh).
static func build(emp: String, big: bool, v: int) -> Array:
	var dz := design(emp, big, v, BIG if big else SMALL)
	return [dz["full"], dz["glass"]]


## A design, `reach` its half length (m): ShipKit.finish's - its meshes' arrays as it flies and landed, its
## moving parts, its layout.
static func design(emp: String, big: bool, v: int, reach: float) -> Dictionary:
	var d := ShipKit.Design.new()
	d.S = reach
	d.emp = emp
	d.big = big
	d.v = v
	match emp:
		"athens": _athens(d)
		"sparta": _sparta(d)
		"minoa": _minoa(d)
		"mycenae": _mycenae(d)
		"ionia": _ionia(d)
		"cyclades": _cyclades(d)
		"pirates": _pirates(d)
		_: _plain(d)
	return ShipKit.finish(d)


# --- What every design shares -----------------------------------------------------------------------

## `t` round a section folded onto one flank: 0 the top .. 0.5 the keel.
static func _tf(t: float) -> float:
	return t if t <= 0.5 else 1.0 - t


## A small ship's sections (unit space): `w`, `hh` scale its width and height, `et` / `eb` how square its
## upper and lower halves are, `nose` how far its cabin starts behind its tip.
static func _small(w := 1.0, hh := 1.0, et := 3.2, eb := 3.0) -> Array:
	return _outlined(false, [[-1.0, 0.012 * w, 0.0, -0.022 * hh, -0.01, 2.2, 2.2], [-0.9, 0.042 * w, 0.03 * hh, -0.05 * hh, -0.01, 2.4, 2.4],
		[-0.7, 0.088 * w, 0.088 * hh, -0.092 * hh, 0.0, et, eb], [-0.42, 0.126 * w, 0.134 * hh, -0.114 * hh, 0.01, et, eb],
		[0.1, 0.142 * w, 0.138 * hh, -0.118 * hh, 0.01, et, eb], [0.55, 0.13 * w, 0.132 * hh, -0.114 * hh, 0.01, et, eb],
		[0.8, 0.1 * w, 0.12 * hh, -0.108 * hh, 0.01, et, eb]])


## A big ship's.
static func _big(w := 1.0, hh := 1.0, et := 3.2, eb := 3.0) -> Array:
	return _outlined(true, [[-1.0, 0.02 * w, 0.01 * hh, -0.03 * hh, -0.01, 2.2, 2.2], [-0.9, 0.08 * w, 0.062 * hh, -0.072 * hh, -0.01, 2.6, 2.6],
		[-0.72, 0.15 * w, 0.116 * hh, -0.106 * hh, 0.0, et, eb], [-0.4, 0.2 * w, 0.15 * hh, -0.126 * hh, 0.01, et, eb],
		[0.3, 0.22 * w, 0.156 * hh, -0.13 * hh, 0.01, et, eb], [0.62, 0.2 * w, 0.142 * hh, -0.126 * hh, 0.01, et, eb],
		[0.8, 0.16 * w, 0.128 * hh, -0.116 * hh, 0.01, et, eb]])


## The sections' half widths from a hand-drawn outline (Morpheas's guide "outline": the ship from above, in
## metres at its nominal size - the curve's widest point across at each section's z). No outline (the game,
## always): the sections as they are.
static func _outlined(big: bool, secs: Array) -> Array:
	var g := MorpheasGuides.curve("outline")
	if g.is_empty():
		return secs
	var s := BIG if big else SMALL
	var pts: PackedVector3Array = g.get("points", PackedVector3Array())
	for sec: Array in secs:
		var z := float(sec[0]) * s
		var hw := -1.0
		for i in range(1, pts.size()):
			var a := pts[i - 1]
			var b := pts[i]
			if (a.z - z) * (b.z - z) <= 0.0 and absf(b.z - a.z) > 1e-6:
				hw = maxf(hw, absf(lerpf(a.x, b.x, (z - a.z) / (b.z - a.z))))
		if hw > 0.0:
			sec[1] = maxf(hw / s, 0.002)
	return secs


## The stern's doorway for sections `secs`: [half width, height, sill] (m) - a narrow one on a small ship
## (its boarding stair), a loading door on a big one; never more than its transom can hold.
static func _door(d: ShipKit.Design, secs: Array) -> Array:
	var t: Array = secs[secs.size() - 1]
	var hw: float = float(t[1]) * d.S
	var top: float = float(t[2]) * d.S
	var bot: float = float(t[3]) * d.S
	var dw := clampf(0.62 if not d.big else clampf(d.S * 0.045, 1.3, 2.3), 0.5, maxf(hw - 0.45, 0.5))
	var sill := bot + 0.32
	var dh := clampf(2.15 if not d.big else 2.7, 1.9, maxf(top - sill - 0.42, 1.9))
	return [dw, dh, sill]


## A paint scheme: the zone of the skin at (z, t) - `top`, `upper`, `side`, `lower`, `keel` by how far round
## from the top; `bands`: [[z from, z to, zone, t to (how far down it goes; 0.5: all round)]...] over them;
## `canopy`: [z from, z to, ring steps half wide] glass.
static func _paint(n: int, top: int, upper: int, side: int, lower: int, keel: int, bands := [], canopy := []) -> Callable:
	return func(z: float, t: float, _y: float) -> int:
		var f := _tf(t)
		if not canopy.is_empty() and z > float(canopy[0]) and z < float(canopy[1]) and f < float(canopy[2]) / n:
			return -2
		for b: Array in bands:
			if z >= float(b[0]) and z < float(b[1]) and f < (float(b[3]) if b.size() > 3 else 0.42):
				return b[2]
		if f < 0.075:
			return top
		if f < 0.2:
			return upper
		if f < 0.32:
			return side
		if f < 0.43:
			return lower
		return keel


## The canopy's frame and the cockpit under its glass (glass by the paint scheme: z0..z1 in unit space,
## `k` ring steps half wide): ribs round it and along it; a dark tub, the pilots' seats, a lit console.
static func _canopy(d: ShipKit.Design, h: ShipKit.Hull, z0: float, z1: float, k: int, seats := 1) -> void:
	var a := z0 * d.S
	var b := z1 * d.S
	var tw := float(k) / h.n
	var w := clampf(d.S * 0.006, 0.07, 0.16)
	for z in [a, (a + b) * 0.5, b]:
		ShipKit.band(d, h, z - w * 0.5, z + w * 0.5, EmpireKit.STEEL, 0.04, 0.0, tw + 0.004)
	ShipKit.strip(d, h, tw, a, b, w, EmpireKit.STEEL, 3, 1.0, 0.04)
	ShipKit.strip(d, h, 0.0, a, b, w * 0.8, EmpireKit.STEEL, 3, 1.0, 0.04, false)
	# The tub: its floor well under the glass, seats facing the nose, the console before them.
	var zm := (a + b) * 0.5
	var floor := h.top(zm) - 1.3
	var hw := h.hw_at(zm, floor + 0.5) - 0.12
	var m := d.core
	m.boxat(Vector3(hw * 2.0, 0.08, (b - a) * 0.96), Vector3(0, floor, zm), EmpireKit.IRON)
	var xs := [0.0] if seats <= 1 or hw < 1.1 else [-hw * 0.45, hw * 0.45]
	for x: float in xs:
		var at := Vector3(x, floor, lerpf(a, b, 0.62))
		m.boxat(Vector3(0.56, 0.3, 0.6), at + Vector3(0, 0.3, 0), EmpireKit.STEEL)
		m.boxat(Vector3(0.5, 0.12, 0.54), at + Vector3(0, 0.5, 0), EmpireKit.LEATHER)
		m.box(Vector3(0.52, 0.86, 0.14), Transform3D(Basis(Vector3.RIGHT, 0.14), at + Vector3(0, 0.92, 0.3)), EmpireKit.LEATHER)
		m.boxat(Vector3(0.36, 0.2, 0.16), at + Vector3(0, 1.4, 0.36), EmpireKit.CLOTH)
	m.box(Vector3(hw * 1.7, 0.5, 0.5), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, floor + 0.62, lerpf(a, b, 0.24))), EmpireKit.IRON)
	m.panel(Vector3(0, floor + 0.8, lerpf(a, b, 0.24) + 0.2), Vector3(hw * 0.7, 0, 0), Vector3(0, -0.16, 0.12), EmpireKit.SCREEN, Vector3(0, 0.7, 0.7))
	ShipKit.lamp(m, Vector3(0, floor + 0.5, lerpf(a, b, 0.3) + 0.4), 0.04)


## What makes it a working ship: the doorway's ramp, its landing legs, manoeuvring thrusters, running
## lights (red to port, green to starboard, a white strobe on its back, a red beacon under it), an aerial -
## on a big one rows of lit windows, a radar. `door`: the doorway the fuselage was made with (_door).
static func _fit(d: ShipKit.Design, h: ShipKit.Hull, door: Array, opts := {}) -> void:
	var S := d.S
	var m := d.core
	d.lay["ground"] = h.keel() - (1.25 if not d.big else clampf(S * 0.045, 1.7, 3.2))
	ShipKit.ramp(d, h.z1(), door[2], door[0], door[1], not d.big)
	# Its legs: one under the nose, a pair aft (a big ship: two pairs).
	var r := clampf(S * 0.0085, 0.11, 0.55)
	var legs: Array = opts.get("legs", [[0.0, -0.56], [0.62, 0.42]] if not d.big else [[0.0, -0.6], [0.6, -0.12], [0.6, 0.5]])
	for l: Array in legs:
		var z: float = float(l[1]) * S
		if float(l[0]) == 0.0:
			ShipKit.leg(d, h, 0.0, z, r, -1.0)
		else:
			for sx in [-1.0, 1.0]:
				ShipKit.leg(d, h, sx * h.hw(z) * float(l[0]) * 0.72, z, r, -1.0)
	# Thrusters at the bow and the stern, both flanks; vents; a hatch on its back.
	var q := clampf(S * 0.02, 0.26, 0.9)
	for z in [-0.6 * S, 0.62 * S]:
		ShipKit.rcs(d, h, z, 0.19, q)
		ShipKit.rcs(d, h, z, 0.36, q)
	ShipKit.vent(d, h, 0.42 * S, 0.3, clampf(S * 0.07, 0.8, 3.0), clampf(S * 0.03, 0.4, 1.4))
	if bool(opts.get("hatch", true)):
		ShipKit.hatch(d, h, -0.18 * S, 0.0, clampf(S * 0.05, 0.7, 1.6), clampf(S * 0.045, 0.6, 1.4), EmpireKit.STEEL, false)
	# A conduit along each shoulder (its housings, a pipe over them); a sensor's blister under the chin, its light.
	if bool(opts.get("conduit", true)):
		var cw := clampf(S * 0.012, 0.12, 0.5)
		var cn := clampi(int(S * 0.7 / 2.2), 4, 26)
		ShipKit.strip(d, h, 0.135, -0.34 * S, 0.5 * S, cw, EmpireKit.STEEL, cn, 0.86, cw * 0.4)
		ShipKit.strip(d, h, 0.135, -0.34 * S, 0.5 * S, cw * 0.4, EmpireKit.IRON, 1, 1.0, cw * 0.62)
	var chin := h.pt(-0.74 * S, 0.5)
	ShipKit.dome(m, chin + Vector3(0, 0.02, 0), clampf(S * 0.016, 0.18, 0.7), EmpireKit.IRON, Vector3.DOWN, 0.7, 10)
	ShipKit.lamp(m, chin - Vector3(0, clampf(S * 0.016, 0.18, 0.7) * 0.75, 0), clampf(S * 0.004, 0.04, 0.14), EmpireKit.LAMP_WHITE)
	# Lights.
	var lz := 0.2 * S
	var ls := clampf(S * 0.006, 0.07, 0.22)
	ShipKit.lamp(m, h.pt(lz, 0.75) + Vector3(-ls, 0, 0), ls, EmpireKit.LAMP_RED)
	ShipKit.lamp(m, h.pt(lz, 0.25) + Vector3(ls, 0, 0), ls, EmpireKit.LAMP_GREEN)
	ShipKit.lamp(m, h.pt(0.5 * S, 0.0) + Vector3(0, ls, 0), ls, EmpireKit.LAMP_WHITE, 0.3)
	ShipKit.lamp(m, h.pt(-0.1 * S, 0.5) - Vector3(0, ls, 0), ls, EmpireKit.LAMP_RED, 0.8)
	ShipKit.mast(m, h.pt(-0.3 * S, 0.04), Vector3(0.1, 1, 0.25), clampf(S * 0.09, 0.9, 4.0), clampf(S * 0.004, 0.035, 0.12), EmpireKit.LAMP_RED, 0.55)
	if d.big:
		# (decks of lit windows along its flanks - as many as it's tall; a radar on its back)
		var zmid := 0.0
		var decks := clampi(int((h.top(zmid) - h.bot(zmid) - 2.0) / 3.2), 1, 7)
		for k in decks:
			var y := h.bot(zmid) + 2.4 + k * 3.2
			if bool(opts.get("windows", true)):
				ShipKit.windows(d, h, y, -0.66 * S, float(opts.get("windows_to", 0.3)) * S, 3.0, 1.3, 0.55)
		ShipKit.radar(d, h.pt(float(opts.get("radar", 0.34)) * S, 0.0), clampf(S * 0.03, 0.7, 2.2))


## The lamps along its flanks: a dashed line in the empire's colour.
static func _lamps(d: ShipKit.Design, h: ShipKit.Hull, z0: float, z1: float, y_t := 0.27) -> void:
	var n := clampi(int((z1 - z0) * d.S / 2.6), 3, 24)
	ShipKit.strip(d, h, y_t, z0 * d.S, z1 * d.S, clampf(d.S * 0.006, 0.08, 0.2), EmpireKit.LAMP, n, 0.55, 0.03)


## Wings: `paths` - [[path (the right wing's, the ship's space), zone, edge, inlay?]...] - on both sides.
## `fold` > 0: they fold up that far (rad) about `hinge` (a point on the right wing's root) as the legs go
## down - parts of their own; else part of the body.
static func _wings(d: ShipKit.Design, paths: Array, fold := 0.0, hinge := Vector3.ZERO) -> void:
	for side in [1.0, -1.0]:
		var m := d.core
		var back := Transform3D.IDENTITY
		if fold > 0.0:
			var at := Vector3(hinge.x * side, hinge.y, hinge.z)
			var p := d.part("Wing" + ("R" if side > 0.0 else "L"), Transform3D(Basis.IDENTITY, at), [["gear", 0.0, 0.55, "rot", Vector3(0, 0, fold * side)]])
			m = p["skin"]
			back = Transform3D(Basis.IDENTITY, -at)
		for w: Array in paths:
			var path: Array = w[0] if side > 0.0 else ShipKit.mirrored(w[0])
			ShipKit.blade(m, ShipKit.moved(path, back), w[1], w[2], w[3] if w.size() > 3 else [])
		# (a running light at the first one's tip: red to port, green to starboard)
		var tip: Array = (paths[0][0] as Array)[-1]
		var tp: Vector3 = tip[0]
		ShipKit.lamp(m, back * Vector3(tp.x * side, tp.y, tp.z), clampf(d.S * 0.005, 0.06, 0.2), EmpireKit.LAMP_GREEN if side > 0.0 else EmpireKit.LAMP_RED)


# --- Athens -----------------------------------------------------------------------------------------

static func _athens(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	if d.big:
		var secs := _big(1.0, 1.0, 3.4, 3.0)
		var door := _door(d, secs)
		var h := ShipKit.fuselage(d, secs, _paint(ShipKit.RING, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.IRON,
			[[-0.74, -0.7, EmpireKit.GOLD], [0.56, 0.6, EmpireKit.GOLD], [-0.9, -0.74, EmpireKit.ACCENT, 0.2]], [-0.9, -0.76, 4]), {"door": door, "cuts": [-0.9, -0.76, -0.74, -0.7, 0.56, 0.6]})
		_canopy(d, h, -0.9, -0.76, 4, 2)
		ShipKit.plates(d, h, -0.66 * S, 0.5 * S, 0.21, 0.31, clampi(int(S / 3.4), 5, 16), 1, func(i: int, _r: int) -> int: return EmpireKit.MAIN if i % 3 != 1 else -1, 0.08)
		ShipKit.plates(d, h, -0.66 * S, 0.5 * S, 0.34, 0.44, clampi(int(S / 4.2), 4, 14), 1, func(i: int, _r: int) -> int: return EmpireKit.ACCENT if i % 4 == 0 else EmpireKit.MAIN, 0.07)
		# A temple amidships: its colonnade down both sides, the entablature and its frieze, a navy roof.
		var top := h.top(0.0)
		var hw := 0.2 * S if d.v == 0 else 0.16 * S
		var tl := 0.74 * S
		var th := clampf(S * 0.11, 2.6, 9.0)
		var cols := clampi(int(tl / maxf(th * 0.5, 1.6)), 6, 14)
		m.boxat(Vector3(hw * 2.0 + 0.6, 0.5, tl + 0.6), Vector3(0, top + 0.1, 0.0), EmpireKit.MAIN)
		m.boxat(Vector3(hw * 2.0 + 0.3, 0.3, tl + 0.3), Vector3(0, top + 0.45, 0.0), EmpireKit.MAIN)
		m.boxat(Vector3(hw * 1.3, th, tl * 0.84), Vector3(0, top + 0.6 + th * 0.5, 0.0), EmpireKit.MAIN)
		for sx in [-1.0, 1.0]:
			for k in cols:
				var z := (-0.5 + (k + 0.5) / cols) * tl
				var cr := th * 0.075
				_column(m, Vector3(sx * (hw - cr * 1.4), top + 0.6, z), th, cr)
			m.panel(Vector3(sx * (hw + 0.02), top + 0.6 + th + th * 0.13, 0.0), Vector3(0, 0, tl * 0.5), Vector3(0, -th * 0.09, 0), EmpireKit.FRIEZE, Vector3(sx, 0, 0), float(cols * 2) / 40.0)
			ShipKit.windows(d, h, top - 1.4, -0.3 * S, 0.3 * S, 3.2, 1.4, 0.6)
		m.boxat(Vector3(hw * 2.0, th * 0.26, tl + 0.2), Vector3(0, top + 0.6 + th + th * 0.13, 0.0), EmpireKit.MAIN)
		m.boxat(Vector3(hw * 2.0 + 0.4, th * 0.05, tl + 0.5), Vector3(0, top + 0.6 + th * 1.285, 0.0), EmpireKit.GOLD)
		var ry := top + 0.6 + th * 1.31
		var rise := hw * 0.32
		for sx in [-1.0, 1.0]:
			m.box(Vector3(sqrt(hw * hw + rise * rise) + 0.2, 0.16, tl + 0.5), Transform3D(Basis(Vector3(0, 0, 1), -sx * atan2(rise, hw)), Vector3(sx * hw * 0.5, ry + rise * 0.5, 0.0)), EmpireKit.ACCENT)
		m.boxat(Vector3(0.3, 0.24, tl + 0.7), Vector3(0, ry + rise + 0.05, 0.0), EmpireKit.GOLD)
		for sz in [-1.0, 1.0]:
			m.slab(PackedVector2Array([Vector2(-hw, 0), Vector2(hw, 0), Vector2(0, rise)]),
				Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, sz), Vector3(0, 1, 0)), Vector3(0, ry, sz * (tl * 0.5 + 0.1))), 0.2, EmpireKit.MAIN, EmpireKit.GOLD)
			m.disc(Vector3(0, ry + rise * 0.38, sz * (tl * 0.5 + 0.22)), Vector3(0, 0, sz), Vector3.UP, rise * 0.3, EmpireKit.ROUNDEL, 20)
		# Scythes aft, curving forward; three engines round the doorway.
		var y := -0.02 * S
		var c := Vector3(0.0, y, 0.3 * S)
		_wings(d, [[ShipKit.arc(c, 0.5 * S, 1.45, -0.5, 0.22 * S, 0.035 * S, 14, 0.7), EmpireKit.ACCENT, EmpireKit.GOLD, [EmpireKit.MAIN, 0.05, 0.6, 0.45, 0.03]]], 0.5, Vector3(0.2 * S, y, 0.5 * S))
		for sx in [-1.0, 1.0]:
			ShipKit.nacelle(d, sx * 0.3 * S, 0.0, 0.4 * S, 1.0 * S, 0.085 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
			ShipKit.pylon(m, Vector3(sx * 0.18 * S, 0, 0.62 * S), Vector3(sx * 0.3 * S, 0, 0.62 * S), 0.2 * S, 0.05 * S, EmpireKit.MAIN, EmpireKit.GOLD)
		ShipKit.nacelle(d, 0.0, 0.2 * S, 0.44 * S, 1.0 * S, 0.075 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
		ShipKit.pylon(m, Vector3(0, 0.1 * S, 0.66 * S), Vector3(0, 0.2 * S, 0.66 * S), 0.2 * S, 0.04 * S, EmpireKit.MAIN, EmpireKit.GOLD)
		ShipKit.roundel(d, h, -0.56 * S, 0.0, 0.07 * S, EmpireKit.GOLD, false)
		ShipKit.roundel(d, h, -0.52 * S, 0.27, 0.055 * S)
		_lamps(d, h, -0.6, 0.5, 0.36)
		_fit(d, h, door, {"hatch": false, "radar": -0.66, "windows_to": 0.5})
	else:
		var secs := _small(1.0, 1.0, 3.2, 3.0)
		var door := _door(d, secs)
		var h := ShipKit.fuselage(d, secs, _paint(ShipKit.RING, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.IRON,
			[[-0.36, -0.32, EmpireKit.GOLD], [0.5, 0.54, EmpireKit.GOLD]], [-0.74, -0.42, 3]), {"door": door, "cuts": [-0.74, -0.42, -0.36, -0.32, 0.5, 0.54]})
		_canopy(d, h, -0.74, -0.42, 3)
		ShipKit.plates(d, h, -0.3 * S, 0.48 * S, 0.2, 0.31, 5, 1, func(i: int, _r: int) -> int: return EmpireKit.MAIN if i != 2 else -1, 0.05)
		ShipKit.plates(d, h, -0.6 * S, 0.5 * S, 0.34, 0.44, 6, 1, func(i: int, _r: int) -> int: return EmpireKit.ACCENT if i % 3 == 0 else EmpireKit.MAIN, 0.045)
		var y := 0.0
		if d.v == 0:   # (scythes curving forward)
			var c := Vector3(0.02 * S, y, -0.12 * S)
			_wings(d, [[ShipKit.arc(c, 0.56 * S, 1.62, -0.95, 0.26 * S, 0.034 * S, 16, 0.75), EmpireKit.ACCENT, EmpireKit.GOLD, [EmpireKit.MAIN, 0.04, 0.55, 0.42, 0.02]]], 0.6, Vector3(0.13 * S, y, 0.4 * S))
		else:          # (a delta, the meander along its trailing edge)
			_wings(d, [[ShipKit.wing(Vector3(0.1 * S, y, -0.34 * S), Vector3(0.1 * S, y, 0.52 * S), Vector3(0.62 * S, y + 0.03 * S, 0.44 * S), Vector3(0.6 * S, y + 0.03 * S, 0.62 * S), 0.04 * S, 0.012 * S, 6),
				EmpireKit.ACCENT, EmpireKit.GOLD, [EmpireKit.MAIN, 0.0, 0.62, 0.5, 0.02]]], 0.55, Vector3(0.14 * S, y, 0.2 * S))
			for sx in [-1.0, 1.0]:
				m.panel(Vector3(sx * 0.34 * S, y + 0.045 * S, 0.5 * S), Vector3(0.2 * S, 0.012 * S * sx, 0.03 * S * sx), Vector3(0, 0, 0.03 * S), EmpireKit.FRIEZE, Vector3.UP, 6.0 / 40.0)
		# (twin fins, canted; the engines at the wings' roots)
		for sx in [-1.0, 1.0]:
			ShipKit.blade(m, ShipKit.wing(Vector3(sx * 0.07 * S, 0.11 * S, 0.36 * S), Vector3(sx * 0.07 * S, 0.11 * S, 0.74 * S), Vector3(sx * 0.15 * S, 0.3 * S, 0.66 * S), Vector3(sx * 0.15 * S, 0.3 * S, 0.8 * S), 0.022 * S, 0.008 * S, 3), EmpireKit.ACCENT, EmpireKit.GOLD)
			ShipKit.nacelle(d, sx * 0.2 * S, -0.01 * S, 0.34 * S, 1.0 * S, 0.068 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
		if d.v == 1:
			ShipKit.nacelle(d, 0.0, 0.17 * S, 0.44 * S, 1.0 * S, 0.055 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
			ShipKit.pylon(m, Vector3(0, 0.1 * S, 0.62 * S), Vector3(0, 0.17 * S, 0.62 * S), 0.16 * S, 0.03 * S, EmpireKit.MAIN, EmpireKit.GOLD)
		ShipKit.roundel(d, h, 0.14 * S, 0.0, 0.085 * S, EmpireKit.GOLD, false)
		ShipKit.roundel(d, h, 0.14 * S, 0.27, 0.055 * S)
		_lamps(d, h, -0.5, 0.45)
		_fit(d, h, door, {"hatch": false})


## A column: a base, a fluted shaft tapering up, its capital.
static func _column(m: EmpireKit.Mesher, at: Vector3, ht: float, r: float) -> void:
	m.cyl(at, at + Vector3(0, ht * 0.05, 0), r * 1.35, r * 1.2, EmpireKit.MAIN, 10)
	m.cyl(at + Vector3(0, ht * 0.05, 0), at + Vector3(0, ht * 0.92, 0), r, r * 0.84, EmpireKit.MAIN, 10, false)
	m.cyl(at + Vector3(0, ht * 0.92, 0), at + Vector3(0, ht * 0.96, 0), r * 0.9, r * 1.3, EmpireKit.GOLD, 10)
	m.boxat(Vector3(r * 2.8, ht * 0.04, r * 2.8), at + Vector3(0, ht * 0.98, 0), EmpireKit.MAIN)


# --- Sparta -----------------------------------------------------------------------------------------

static func _sparta(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	var secs := _big(0.92, 0.95, 6.0, 5.0) if d.big else _small(0.95, 1.0, 6.0, 5.0)
	var door := _door(d, secs)
	var can := [-0.9, -0.76, 2] if d.big else [-0.72, -0.44, 2]
	# Armour in alternate plates of cream and crimson over an iron frame; faceted.
	var paint := func(z: float, t: float, _y: float) -> int:
		var f := _tf(t)
		if z > float(can[0]) and z < float(can[1]) and f < 2.0 / 16.0:
			return -2
		var seg := int(floor((z + 1.0) * 5.0))
		if f > 0.44:
			return EmpireKit.IRON
		if f < 0.19:
			return EmpireKit.ACCENT if seg % 2 == 0 else EmpireKit.MAIN
		if f < 0.31:
			return EmpireKit.IRON if seg % 2 == 0 else EmpireKit.ACCENT
		return EmpireKit.MAIN if seg % 2 == 0 else EmpireKit.IRON
	var h := ShipKit.fuselage(d, secs, paint, {"door": door, "ring": 16, "flat": true, "cuts": [can[0], can[1]]})
	_canopy(d, h, can[0], can[1], 2, 2 if d.big else 1)
	ShipKit.plates(d, h, -0.62 * S, 0.56 * S, 0.2, 0.3, clampi(int(S / 2.4), 5, 18), 1, func(i: int, _r: int) -> int: return [EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.IRON][i % 3] if i % 5 != 3 else -1, clampf(S * 0.006, 0.07, 0.2))
	ShipKit.plates(d, h, -0.5 * S, 0.5 * S, 0.33, 0.42, clampi(int(S / 3.0), 4, 14), 1, func(i: int, _r: int) -> int: return EmpireKit.IRON if i % 2 == 0 else EmpireKit.MAIN, clampf(S * 0.005, 0.06, 0.16))
	# The shield on its back: eight-sided, the lambda on it.
	var top := h.top(0.15 * S)
	var sr := (0.2 if d.big else 0.15) * S
	var oct := PackedVector2Array()
	for k in 8:
		oct.append(Vector2(cos(TAU * (k + 0.5) / 8.0), sin(TAU * (k + 0.5) / 8.0)) * sr + Vector2(0, 0.15 * S))
	m.slab(oct, Transform3D(Basis.IDENTITY, Vector3(0, top + 0.012 * S, 0)), 0.03 * S, EmpireKit.ACCENT, EmpireKit.GOLD)
	m.disc(Vector3(0, top + 0.028 * S, 0.15 * S), Vector3.UP, Vector3.FORWARD, sr * 0.8, EmpireKit.ROUNDEL, 32)
	if d.big:
		# A long deck forward of the shield: hazard lines, crimson magazines racked along its flanks.
		var dt := h.top(-0.4 * S)
		m.boxat(Vector3(0.3 * S, 0.4, 0.5 * S), Vector3(0, dt + 0.1, -0.4 * S), EmpireKit.IRON)
		m.boxat(Vector3(0.3 * S, 0.06, 0.03 * S), Vector3(0, dt + 0.32, -0.63 * S), EmpireKit.HAZARD)
		m.boxat(Vector3(0.02 * S, 0.06, 0.44 * S), Vector3(0, dt + 0.32, -0.4 * S), EmpireKit.GOLD)
		var cs := Vector3(clampf(S * 0.07, 2.4, 3.2), clampf(S * 0.07, 2.4, 3.0), clampf(S * 0.16, 5.0, 7.0))
		var n := maxi(int(0.8 * S / (cs.z * 1.06)), 2)
		for sx in [-1.0, 1.0]:
			ShipKit.containers(m, Vector3(sx * 0.215 * S, -cs.y * (1.0 if d.v == 0 else 0.5), -0.44 * S), sx, n, 1 + d.v, cs, [EmpireKit.ACCENT, EmpireKit.IRON, EmpireKit.MAIN])
		_wings(d, [[ShipKit.wing(Vector3(0.15 * S, 0, 0.42 * S), Vector3(0.15 * S, 0, 0.76 * S), Vector3(0.48 * S, 0, 0.66 * S), Vector3(0.48 * S, 0, 0.84 * S), 0.04 * S, 0.02 * S, 4),
			EmpireKit.ACCENT, EmpireKit.MAIN, [EmpireKit.MAIN, 0.1, 0.8, 0.4, 0.03]]])
		for x in [-0.27, -0.09, 0.09, 0.27]:
			var up := 0.0 if absf(x) > 0.2 else 0.19
			ShipKit.nacelle(d, x * S, up * S, 0.46 * S, 1.0 * S, 0.075 * S, EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.STEEL})
			if up > 0.0:
				ShipKit.pylon(m, Vector3(x * S, 0.1 * S, 0.66 * S), Vector3(x * S, up * S, 0.66 * S), 0.18 * S, 0.04 * S, EmpireKit.IRON, EmpireKit.STEEL)
	else:
		_wings(d, [[ShipKit.wing(Vector3(0.1 * S, 0, 0.0), Vector3(0.1 * S, 0, 0.58 * S), Vector3(0.46 * S, -0.02 * S, 0.5 * S), Vector3(0.46 * S, -0.02 * S, 0.74 * S), 0.045 * S, 0.02 * S, 5),
			EmpireKit.ACCENT, EmpireKit.MAIN, [EmpireKit.MAIN, 0.12, 0.85, 0.42, 0.02]]], 0.7, Vector3(0.14 * S, 0, 0.3 * S))
		if d.v == 1:   # (canards)
			_wings(d, [[ShipKit.wing(Vector3(0.07 * S, 0.02 * S, -0.56 * S), Vector3(0.07 * S, 0.02 * S, -0.3 * S), Vector3(0.28 * S, 0.02 * S, -0.34 * S), Vector3(0.28 * S, 0.02 * S, -0.24 * S), 0.022 * S, 0.01 * S, 3),
				EmpireKit.MAIN, EmpireKit.ACCENT]])
			for sx in [-1.0, 1.0]:
				ShipKit.blade(m, ShipKit.wing(Vector3(sx * 0.08 * S, 0.11 * S, 0.4 * S), Vector3(sx * 0.08 * S, 0.11 * S, 0.76 * S), Vector3(sx * 0.1 * S, 0.3 * S, 0.68 * S), Vector3(sx * 0.1 * S, 0.3 * S, 0.8 * S), 0.02 * S, 0.01 * S, 3), EmpireKit.ACCENT, EmpireKit.IRON)
		for x in ([-0.2, 0.2] if d.v == 0 else [-0.21, 0.21]):
			ShipKit.nacelle(d, x * S, 0.0, 0.36 * S, 1.0 * S, 0.07 * S, EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.STEEL})
		ShipKit.nacelle(d, 0.0, 0.18 * S, 0.44 * S, 1.0 * S, 0.06 * S, EmpireKit.IRON, EmpireKit.ACCENT, {"hoop": EmpireKit.STEEL})
		ShipKit.pylon(m, Vector3(0, 0.1 * S, 0.62 * S), Vector3(0, 0.18 * S, 0.62 * S), 0.16 * S, 0.03 * S, EmpireKit.IRON, EmpireKit.STEEL)
	# The guns: housings on the flanks, barrels forward.
	var gr := clampf(S * 0.011, 0.1, 0.4)
	for sx in [-1.0, 1.0]:
		for k in (2 if not d.big else 3):
			var z := (0.1 + k * 0.14) * S if not d.big else (-0.56 + k * 0.1) * S
			var x: float = sx * (h.hw_at(z, 0.04 * S) + gr * 2.2)
			ShipKit.gun(m, Vector3(x, 0.04 * S, z), clampf(S * 0.32, 2.5, 9.0), gr)
	_lamps(d, h, -0.5, 0.4, 0.3)
	_fit(d, h, door)


# --- Minoa ------------------------------------------------------------------------------------------

static func _minoa(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	var secs := _big(1.0, 1.0, 3.0, 2.8) if d.big else _small(1.0, 1.0, 3.0, 2.8)
	var door := _door(d, secs)
	var can := [-0.9, -0.76, 4] if d.big else [-0.72, -0.42, 3]
	var h := ShipKit.fuselage(d, secs, _paint(ShipKit.RING, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.ACCENT2, EmpireKit.IRON,
		[[0.46, 0.52, EmpireKit.ACCENT], [-0.38, -0.34, EmpireKit.GOLD]], can), {"door": door, "cuts": [can[0], can[1], 0.46, 0.52, -0.38, -0.34]})
	_canopy(d, h, can[0], can[1], can[2], 2 if d.big else 1)
	ShipKit.plates(d, h, -0.3 * S, 0.44 * S, 0.2, 0.31, clampi(int(S / 2.6), 5, 16), 1, func(i: int, _r: int) -> int: return (EmpireKit.MAIN if i % 4 != 2 else EmpireKit.ACCENT) if i % 5 != 4 else -1, clampf(S * 0.004, 0.05, 0.14))
	ShipKit.plates(d, h, -0.6 * S, 0.5 * S, 0.34, 0.44, clampi(int(S / 3.2), 4, 14), 1, func(i: int, _r: int) -> int: return EmpireKit.ACCENT2 if i % 3 == 1 else EmpireKit.MAIN, clampf(S * 0.004, 0.045, 0.12))
	# The prow's horns: two prongs forward of the bow, tipped in red.
	for sx in [-1.0, 1.0]:
		var pts: Array = []
		for i in 7:
			var f := i / 6.0
			pts.append(Vector3(sx * lerpf(0.105, 0.05, f * f) * S, lerpf(0.0, 0.05, f * f) * S, lerpf(-0.44, -1.08, f) * S))
		for i in 6:
			m.cyl(pts[i], pts[i + 1], lerpf(0.032, 0.004, i / 6.0) * S, lerpf(0.032, 0.004, (i + 1) / 6.0) * S, EmpireKit.MAIN if i < 4 else EmpireKit.ACCENT, 10, false)
		m.cyl(pts[0] + Vector3(0, 0, 0.01 * S), pts[0] - Vector3(0, 0, 0.02 * S), 0.038 * S, 0.038 * S, EmpireKit.GOLD, 10)
	var y := 0.0
	if d.big:
		# A hauler: the double axe fore and aft of its hold - a crescent each side - its holds racked under them.
		var c := Vector3(-0.04 * S, y, 0.16 * S)
		_wings(d, [[ShipKit.arc(c, 0.52 * S, 1.0, -1.0, 0.24 * S, 0.04 * S, 16, 0.7, true), EmpireKit.MAIN, EmpireKit.ACCENT, [EmpireKit.ACCENT2, 0.2, 0.8, 0.4, 0.03]]], 0.45, Vector3(0.22 * S, y, 0.16 * S))
		var cs := Vector3(clampf(S * 0.07, 2.4, 3.2), clampf(S * 0.07, 2.4, 3.0), clampf(S * 0.16, 5.0, 7.0))
		var n := maxi(int(0.5 * S / (cs.z * 1.06)), 1)
		if d.v == 1:
			for sx in [-1.0, 1.0]:
				ShipKit.containers(m, Vector3(sx * 0.225 * S, -cs.y * 0.5, -0.1 * S), sx, n, 1, cs, [EmpireKit.ACCENT, EmpireKit.ACCENT2, EmpireKit.MAIN])
		for sx in [-1.0, 1.0]:
			ShipKit.nacelle(d, sx * 0.28 * S, -0.02 * S, 0.44 * S, 1.0 * S, 0.085 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
			ShipKit.nacelle(d, sx * 0.25 * S, 0.17 * S, 0.5 * S, 1.0 * S, 0.07 * S, EmpireKit.MAIN, EmpireKit.ACCENT2)
			ShipKit.pylon(m, Vector3(sx * 0.17 * S, 0.02 * S, 0.66 * S), Vector3(sx * 0.28 * S, -0.02 * S, 0.66 * S), 0.2 * S, 0.05 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
			ShipKit.pylon(m, Vector3(sx * 0.14 * S, 0.1 * S, 0.7 * S), Vector3(sx * 0.25 * S, 0.17 * S, 0.7 * S), 0.18 * S, 0.04 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
		ShipKit.roundel(d, h, -0.1 * S, 0.0, 0.1 * S, EmpireKit.GOLD, false)
	else:
		if d.v == 0:   # (the double axe: a crescent blade each side)
			var c := Vector3(-0.04 * S, y, 0.12 * S)
			_wings(d, [[ShipKit.arc(c, 0.5 * S, 1.15, -1.15, 0.28 * S, 0.036 * S, 16, 0.7, true), EmpireKit.MAIN, EmpireKit.ACCENT, [EmpireKit.ACCENT2, 0.2, 0.8, 0.4, 0.02]]], 0.6, Vector3(0.16 * S, y, 0.12 * S))
		else:          # (swept blades, red tips)
			_wings(d, [[ShipKit.wing(Vector3(0.1 * S, y, -0.1 * S), Vector3(0.1 * S, y, 0.52 * S), Vector3(0.6 * S, y + 0.03 * S, 0.38 * S), Vector3(0.62 * S, y + 0.03 * S, 0.6 * S), 0.04 * S, 0.014 * S, 6),
				EmpireKit.MAIN, EmpireKit.ACCENT, [EmpireKit.ACCENT, 0.7, 1.0, 0.6, 0.02]]], 0.55, Vector3(0.14 * S, y, 0.2 * S))
		for sx in [-1.0, 1.0]:
			ShipKit.nacelle(d, sx * 0.2 * S, 0.0, 0.36 * S, 1.0 * S, 0.07 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
			# (a fin over each engine, raked back: the bull's horns again, astern)
			ShipKit.blade(m, ShipKit.wing(Vector3(sx * 0.2 * S, 0.06 * S, 0.5 * S), Vector3(sx * 0.2 * S, 0.06 * S, 0.84 * S), Vector3(sx * 0.25 * S, 0.27 * S, 0.84 * S), Vector3(sx * 0.25 * S, 0.27 * S, 0.94 * S), 0.022 * S, 0.008 * S, 4), EmpireKit.ACCENT, EmpireKit.GOLD)
		if d.v == 1:
			ShipKit.nacelle(d, 0.0, 0.18 * S, 0.44 * S, 1.0 * S, 0.055 * S, EmpireKit.MAIN, EmpireKit.ACCENT2)
			ShipKit.pylon(m, Vector3(0, 0.1 * S, 0.62 * S), Vector3(0, 0.18 * S, 0.62 * S), 0.16 * S, 0.03 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
		ShipKit.roundel(d, h, 0.12 * S, 0.0, 0.095 * S, EmpireKit.GOLD, false)
	ShipKit.roundel(d, h, 0.14 * S, 0.27, (0.06 if d.big else 0.055) * S)
	_lamps(d, h, -0.5, 0.4)
	_fit(d, h, door, {"hatch": d.big})


# --- Mycenae ----------------------------------------------------------------------------------------

static func _mycenae(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	var secs := _big(1.1, 1.08, 9.0, 8.0) if d.big else _small(1.12, 1.06, 9.0, 8.0)
	var door := _door(d, secs)
	var can := [-0.9, -0.78, 2] if d.big else [-0.74, -0.5, 2]
	var bands: Array = []
	for z in ([-0.56, -0.12, 0.4] if not d.big else [-0.64, -0.3, 0.06, 0.42]):
		bands.append([z - 0.02, z + 0.02, EmpireKit.GOLD, 0.5])
	var h := ShipKit.fuselage(d, secs, _paint(16, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.IRON, bands, can),
		{"door": door, "ring": 16, "flat": true, "cuts": [can[0], can[1]] + bands.map(func(b): return b[0]) + bands.map(func(b): return b[1])})
	_canopy(d, h, can[0], can[1], 2, 2 if d.big else 1)
	for b: Array in bands:   # (the gold bands stand proud of the stone)
		ShipKit.band(d, h, float(b[0]) * S, float(b[1]) * S, EmpireKit.GOLD, clampf(S * 0.006, 0.06, 0.25))
	ShipKit.plates(d, h, -0.5 * S, 0.38 * S, 0.2, 0.31, clampi(int(S / 3.0), 4, 14), 2, func(i: int, r: int) -> int: return EmpireKit.MAIN if (i + r) % 3 != 0 else -1, clampf(S * 0.007, 0.08, 0.3))
	var w := h.hw(0.1 * S)
	var top := h.top(0.1 * S)
	# Stepped blocks of stone for wings, each capped in gold or red; the boar's tusks at the bow.
	for sx in [-1.0, 1.0]:
		for k in 3:
			var x: float = sx * (w + (0.05 + k * 0.105) * S)
			m.boxat(Vector3(0.11 * S, (0.11 - k * 0.024) * S, (0.38 - k * 0.075) * S), Vector3(x, 0.0, (0.3 + k * 0.04) * S), EmpireKit.MAIN)
			m.boxat(Vector3(0.115 * S, 0.014 * S, (0.39 - k * 0.075) * S), Vector3(x, (0.062 - k * 0.012) * S, (0.3 + k * 0.04) * S), EmpireKit.GOLD if k % 2 == 0 else EmpireKit.ACCENT)
			m.boxat(Vector3(0.1 * S, 0.01 * S, 0.02 * S), Vector3(x, 0.0, (0.3 + k * 0.04 - (0.19 - k * 0.037)) * S - 0.02), EmpireKit.LAMP)
		var pts: Array = []
		for i in 9:
			var a := lerpf(0.3, 2.0, i / 8.0)
			pts.append(Vector3(sx * (w + (0.02 + 0.2 * sin(a)) * S), 0.01 * S, (-0.3 - 0.45 * (1.0 - cos(a))) * S))
		for i in 8:
			m.cyl(pts[i], pts[i + 1], lerpf(0.04, 0.006, i / 8.0) * S, lerpf(0.04, 0.006, (i + 1) / 8.0) * S, EmpireKit.LEATHER, 10, false)
		m.cyl(pts[0] - Vector3(0, 0, 0.01 * S), pts[0] + Vector3(0, 0, 0.03 * S), 0.047 * S, 0.047 * S, EmpireKit.GOLD, 10)
	# The gold dome amidships, the rosette on its crown; the rosette on its flanks.
	var dr := (0.15 if d.big else 0.105) * S
	var dz := 0.12 * S
	m.cyl(Vector3(0, top - 0.02 * S, dz), Vector3(0, top + 0.012 * S, dz), dr * 1.12, dr * 1.12, EmpireKit.MAIN, 24)
	ShipKit.dome(m, Vector3(0, top + 0.01 * S, dz), dr, EmpireKit.GOLD, Vector3.UP, 0.72, 20)
	m.disc(Vector3(0, top + 0.01 * S + dr * 0.722, dz), Vector3.UP, Vector3.FORWARD, dr * 0.36, EmpireKit.ROUNDEL, 24)
	ShipKit.roundel(d, h, -0.3 * S, 0.27, (0.05 if not d.big else 0.07) * S)
	if d.big:
		# A citadel's hall on its back, aft of the dome: a megaron's block, its roof stepped; its holds in the flanks.
		var hl := 0.26 * S
		var hz := 0.44 * S
		var ht := clampf(S * 0.09, 2.6, 8.0)
		var ty := h.top(hz)
		m.boxat(Vector3(0.26 * S, ht, hl), Vector3(0, ty + ht * 0.5 - 0.2, hz), EmpireKit.MAIN)
		m.boxat(Vector3(0.28 * S, ht * 0.1, hl + 0.4), Vector3(0, ty + ht - 0.2, hz), EmpireKit.GOLD)
		m.boxat(Vector3(0.2 * S, ht * 0.24, hl * 0.8), Vector3(0, ty + ht * 1.12 - 0.2, hz), EmpireKit.MAIN)
		m.boxat(Vector3(0.21 * S, ht * 0.05, hl * 0.82), Vector3(0, ty + ht * 1.26 - 0.2, hz), EmpireKit.ACCENT)
		for sx in [-1.0, 1.0]:
			m.panel(Vector3(sx * (0.13 * S + 0.02), ty + ht * 0.72, hz), Vector3(0, 0, hl * 0.46), Vector3(0, -ht * 0.1, 0), EmpireKit.FRIEZE, Vector3(sx, 0, 0), 8.0 / 40.0)
		var cs := Vector3(clampf(S * 0.07, 2.4, 3.2), clampf(S * 0.07, 2.4, 3.0), clampf(S * 0.16, 5.0, 7.0))
		if d.v == 1:
			for sx in [-1.0, 1.0]:
				ShipKit.containers(m, Vector3(sx * (h.hw(-0.3 * S) + 0.1), -cs.y * 0.5, -0.5 * S), sx, maxi(int(0.4 * S / (cs.z * 1.06)), 1), 1, cs, [EmpireKit.MAIN, EmpireKit.ACCENT])
		for x in [-0.25, 0.0, 0.25]:
			var up := 0.0 if x != 0.0 else 0.21
			ShipKit.nacelle(d, x * S, up * S, 0.46 * S, 1.0 * S, 0.085 * S, EmpireKit.MAIN, EmpireKit.GOLD, {"hoop": EmpireKit.ACCENT, "fins": 4})
			if x == 0.0:
				ShipKit.pylon(m, Vector3(0, 0.11 * S, 0.7 * S), Vector3(0, up * S, 0.7 * S), 0.16 * S, 0.05 * S, EmpireKit.MAIN, EmpireKit.GOLD)
	else:
		for x in [-0.185, 0.185]:
			ShipKit.nacelle(d, x * S, 0.0, 0.38 * S, 1.0 * S, 0.08 * S, EmpireKit.MAIN, EmpireKit.GOLD, {"hoop": EmpireKit.ACCENT, "fins": 4})
		if d.v == 1:   # (a keep astern: a block over the doorway, a third engine in it)
			m.boxat(Vector3(0.16 * S, 0.1 * S, 0.2 * S), Vector3(0, top + 0.03 * S, 0.62 * S), EmpireKit.MAIN)
			m.boxat(Vector3(0.17 * S, 0.012 * S, 0.21 * S), Vector3(0, top + 0.082 * S, 0.62 * S), EmpireKit.GOLD)
			ShipKit.nacelle(d, 0.0, top + 0.03 * S, 0.5 * S, 1.0 * S, 0.055 * S, EmpireKit.MAIN, EmpireKit.GOLD, {"hoop": EmpireKit.ACCENT, "fins": 4})
	_lamps(d, h, -0.5, 0.5, 0.33)
	_fit(d, h, door, {"hatch": false, "radar": -0.5})


# --- Ionia ------------------------------------------------------------------------------------------

static func _ionia(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	var secs := _big(0.95, 1.0, 2.8, 2.8) if d.big else _small(0.96, 1.0, 2.8, 2.8)
	var door := _door(d, secs)
	var can := [-0.9, -0.76, 4] if d.big else [-0.74, -0.42, 3]
	var h := ShipKit.fuselage(d, secs, _paint(ShipKit.RING, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.IRON,
		[[-0.38, -0.34, EmpireKit.GOLD], [0.54, 0.58, EmpireKit.GOLD]], can), {"door": door, "cuts": [can[0], can[1], -0.38, -0.34, 0.54, 0.58]})
	_canopy(d, h, can[0], can[1], can[2], 2 if d.big else 1)
	ShipKit.plates(d, h, -0.3 * S, 0.5 * S, 0.2, 0.31, clampi(int(S / 2.8), 5, 16), 1, func(i: int, _r: int) -> int: return EmpireKit.MAIN if i % 4 != 3 else -1, clampf(S * 0.004, 0.045, 0.14))
	# The column across the hull, fluted, a volute at each end.
	var cz := 0.3 * S
	var half := (0.44 if not d.big else 0.5) * S
	var cr := 0.036 * S
	m.cyl(Vector3(-half, 0.0, cz), Vector3(half, 0.0, cz), cr, cr, EmpireKit.MAIN, 16)
	for k in 8:   # (its flutes: ribs along it)
		var a := TAU * k / 8.0
		m.cyl(Vector3(-half * 0.92, sin(a) * cr, cz + cos(a) * cr), Vector3(half * 0.92, sin(a) * cr, cz + cos(a) * cr), cr * 0.12, cr * 0.12, EmpireKit.STEEL, 4, false)
	for sx in [-1.0, 1.0]:
		for k in 3:
			m.cyl(Vector3(sx * (half - (0.02 + k * 0.03) * S), 0.0, cz), Vector3(sx * (half - (0.03 + k * 0.03) * S), 0.0, cz), cr * 1.16, cr * 1.16, EmpireKit.GOLD, 16)
		m.cyl(Vector3(sx * half, -0.03 * S, cz), Vector3(sx * half, 0.03 * S, cz), 0.085 * S, 0.085 * S, EmpireKit.MAIN, 28)
		for sy in [-1.0, 1.0]:
			for q: Array in [[0.078, EmpireKit.GOLD, 0.031], [0.058, EmpireKit.MAIN, 0.0325], [0.036, EmpireKit.GOLD, 0.034], [0.016, EmpireKit.ACCENT, 0.0355]]:
				m.disc(Vector3(sx * half, sy * float(q[2]) * S, cz), Vector3(0, sy, 0), Vector3.FORWARD, float(q[0]) * S, q[1], 24)
		ShipKit.lamp(m, Vector3(sx * (half + 0.09 * S), 0, cz), clampf(S * 0.006, 0.07, 0.2), EmpireKit.LAMP_RED if sx < 0.0 else EmpireKit.LAMP_GREEN)
	# Curling wings: lapis crescents, forward from the column (the second kind, the traders: and back).
	var c := Vector3(0.06 * S, 0.004 * S, -0.1 * S)
	var ws: Array = [[ShipKit.arc(c, 0.4 * S, 1.55, -0.85, 0.22 * S, 0.03 * S, 16, 0.75), EmpireKit.ACCENT, EmpireKit.GOLD, [EmpireKit.MAIN, 0.05, 0.55, 0.42, 0.02]]]
	if d.v == 1 or d.big:
		ws.append([ShipKit.arc(Vector3(0.1 * S, -0.004 * S, 0.45 * S), 0.36 * S, -1.4, 0.7, 0.17 * S, 0.026 * S, 12, 0.75), EmpireKit.ACCENT, EmpireKit.GOLD])
	_wings(d, ws)
	if d.big:
		var cs := Vector3(clampf(S * 0.07, 2.4, 3.2), clampf(S * 0.07, 2.4, 3.0), clampf(S * 0.16, 5.0, 7.0))
		for sx in [-1.0, 1.0]:
			ShipKit.containers(m, Vector3(sx * (h.hw(-0.3 * S) + 0.1), -cs.y * 0.5, -0.5 * S), sx, maxi(int(0.36 * S / (cs.z * 1.06)), 1), 1 + d.v, cs, [EmpireKit.MAIN, EmpireKit.ACCENT])
			ShipKit.nacelle(d, sx * 0.27 * S, 0.0, 0.46 * S, 1.0 * S, 0.085 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
		ShipKit.nacelle(d, 0.0, 0.2 * S, 0.46 * S, 1.0 * S, 0.075 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
		ShipKit.pylon(m, Vector3(0, 0.1 * S, 0.68 * S), Vector3(0, 0.2 * S, 0.68 * S), 0.18 * S, 0.04 * S, EmpireKit.MAIN, EmpireKit.GOLD)
	else:
		for x in [-0.19, 0.19]:
			ShipKit.nacelle(d, x * S, 0.0, 0.42 * S, 1.0 * S, 0.066 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
		ShipKit.nacelle(d, 0.0, 0.175 * S, 0.46 * S, 1.0 * S, 0.055 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
		ShipKit.pylon(m, Vector3(0, 0.1 * S, 0.64 * S), Vector3(0, 0.175 * S, 0.64 * S), 0.16 * S, 0.03 * S, EmpireKit.MAIN, EmpireKit.GOLD)
	ShipKit.roundel(d, h, -0.04 * S, 0.0, (0.085 if not d.big else 0.12) * S, EmpireKit.GOLD, false)
	ShipKit.roundel(d, h, -0.04 * S, 0.27, 0.05 * S)
	_lamps(d, h, -0.5, 0.2)
	_fit(d, h, door, {"hatch": false, "radar": 0.56})


# --- The Cyclades -----------------------------------------------------------------------------------

static func _cyclades(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	# One smooth piece: an oval hull, fuller for the traders.
	var k := 1.3 if d.big else 1.08
	var secs := [[-1.0, 0.006, 0.006, -0.006, 0.0, 2.0, 2.0], [-0.86, 0.05 * k, 0.04 * k, -0.04 * k, 0.0, 2.0, 2.0], [-0.55, 0.105 * k, 0.1 * k, -0.085 * k, 0.005, 2.3, 2.2],
		[-0.1, 0.14 * k, 0.134 * k, -0.11 * k, 0.01, 2.6, 2.3], [0.35, 0.146 * k, 0.136 * k, -0.112 * k, 0.01, 2.7, 2.4], [0.62, 0.126 * k, 0.128 * k, -0.108 * k, 0.01, 2.8, 2.6],
		[0.8, 0.098 * k, 0.12 * k, -0.104 * k, 0.01, 3.0, 3.0]]
	secs = _outlined(d.big, secs)
	var door := _door(d, secs)
	var can := [-0.64, -0.36, 3]
	var paint := func(z: float, t: float, _y: float) -> int:
		var f := _tf(t)
		if z > float(can[0]) and z < float(can[1]) and f < 3.0 / 32.0:
			return -2
		if f > 0.4 and z > -0.3 and z < 0.4:
			return EmpireKit.ACCENT   # (the belly)
		return EmpireKit.MAIN
	var h := ShipKit.fuselage(d, secs, paint, {"door": door, "ring": 32, "cuts": [can[0], can[1]]})
	_canopy(d, h, can[0], can[1], 3, 2 if d.big else 1)
	# A blue line along each flank, a terracotta one over it.
	ShipKit.strip(d, h, 0.255, -0.72 * S, 0.66 * S, clampf(S * 0.012, 0.12, 0.5), EmpireKit.ACCENT, 14, 1.0, 0.025)
	ShipKit.strip(d, h, 0.215, -0.7 * S, 0.64 * S, clampf(S * 0.007, 0.08, 0.3), EmpireKit.ACCENT2, 14, 1.0, 0.025)
	# The prow: curled up and back over the bow.
	var pts: Array = []
	for i in 13:
		var a := lerpf(-0.4, 3.6, i / 12.0)
		pts.append(Vector3(0, (0.05 + 0.08 * (1.0 - cos(a)) * (1.0 - i * 0.024)) * S, (-0.93 + 0.08 * sin(a) * (1.0 - i * 0.034)) * S))
	for i in 12:
		m.cyl(pts[i], pts[i + 1], lerpf(0.026, 0.008, i / 12.0) * S, lerpf(0.026, 0.008, (i + 1) / 12.0) * S, EmpireKit.MAIN, 10, false)
	ShipKit.dome(m, pts[12], 0.012 * S, EmpireKit.ACCENT2, Vector3(0, 0, 1), 1.0, 8)
	# Its oars: ribs out from the flanks, swept back - folding up for the ground.
	var ribs := 5 if not d.big else 6
	var ws: Array = []
	for r in ribs:
		var z := (-0.42 + r * (0.2 if not d.big else 0.18)) * S
		var len := (0.3 + 0.1 * sin(PI * (r + 0.5) / ribs)) * (1.0 if d.v == 0 else 0.8)
		ws.append([ShipKit.arc(Vector3(0.1 * k * S, -0.01 * S, z + 0.34 * S), 0.34 * S, -1.5, -1.5 + len * 2.4, 0.075 * S, 0.016 * S, 9, 0.8), EmpireKit.MAIN, EmpireKit.ACCENT if r % 2 == 0 else EmpireKit.ACCENT2])
	_wings(d, ws, 0.75, Vector3(0.12 * k * S, -0.01 * S, 0.0))
	# The spiral on its back.
	ShipKit.roundel(d, h, 0.12 * S, 0.0, 0.105 * k * S, EmpireKit.MAIN, false)
	for x in [-0.115, 0.115]:
		ShipKit.nacelle(d, x * k * S, 0.19 * k * S, 0.5 * S, 1.0 * S, 0.058 * k * S, EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.ACCENT2, "fins": 0})
		ShipKit.pylon(m, Vector3(x * 0.7 * k * S, 0.1 * k * S, 0.7 * S), Vector3(x * k * S, 0.19 * k * S, 0.7 * S), 0.2 * S, 0.03 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
	if d.big or d.v == 1:
		ShipKit.nacelle(d, 0.0, 0.25 * k * S, 0.56 * S, 1.0 * S, 0.05 * k * S, EmpireKit.MAIN, EmpireKit.ACCENT2, {"hoop": EmpireKit.ACCENT, "fins": 0})
		ShipKit.pylon(m, Vector3(0, 0.11 * k * S, 0.72 * S), Vector3(0, 0.25 * k * S, 0.72 * S), 0.16 * S, 0.026 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
	_fit(d, h, door, {"hatch": false, "radar": -0.2, "windows_to": 0.5})


# --- The Sea Peoples --------------------------------------------------------------------------------

static func _pirates(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	var secs := _big(1.0, 0.96, 5.0, 4.0) if d.big else _small(1.0, 1.0, 5.0, 4.0)
	var door := _door(d, secs)
	var can := [-0.9, -0.78, 2] if d.big else [-0.72, -0.48, 2]
	var paint := func(z: float, t: float, _y: float) -> int:
		var f := _tf(t)
		if z > float(can[0]) and z < float(can[1]) and f < 2.0 / 14.0:
			return -2
		var seg := int(floor((z + 1.0) * 4.0))
		if f > 0.43:
			return EmpireKit.IRON
		if f < 0.2:
			return EmpireKit.ACCENT if seg in [2, 5] else EmpireKit.MAIN
		return EmpireKit.MAIN if (seg + int(f * 14.0)) % 3 else EmpireKit.IRON
	var h := ShipKit.fuselage(d, secs, paint, {"door": door, "ring": 14, "flat": true, "cuts": [can[0], can[1]]})
	_canopy(d, h, can[0], can[1], 2, 1)
	# Patched armour: plates bolted on anyhow, some missing.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + d.v
	ShipKit.plates(d, h, -0.6 * S, 0.56 * S, 0.14, 0.42, clampi(int(S / 2.2), 6, 20), 3, func(_i: int, _r: int) -> int:
		var q := rng.randf()
		return -1 if q < 0.42 else (EmpireKit.IRON if q < 0.7 else (EmpireKit.MAIN if q < 0.9 else EmpireKit.ACCENT)), clampf(S * 0.006, 0.07, 0.22), true, 0.1)
	var top := h.top(0.1 * S)
	# Scythes forward, bone at their edges; a second pair back on the raiders' other kind.
	var ws: Array = [[ShipKit.arc(Vector3(0.0, 0.0, -0.1 * S), 0.52 * S, 1.6, -1.05, 0.26 * S, 0.034 * S, 16, 0.7), EmpireKit.ACCENT, EmpireKit.ACCENT2, [EmpireKit.IRON, 0.04, 0.6, 0.4, 0.02]]]
	if d.v == 1 or d.big:
		ws.append([ShipKit.arc(Vector3(0.05 * S, -0.004 * S, 0.5 * S), 0.38 * S, -1.5, 0.9, 0.19 * S, 0.028 * S, 12, 0.7), EmpireKit.ACCENT, EmpireKit.ACCENT2])
	_wings(d, ws, 0.5 if not d.big else 0.0, Vector3(0.14 * S, 0, 0.36 * S))
	# Bone: a ram at the bow, spikes down the spine and off the flanks.
	m.cyl(Vector3(0, -0.01 * S, -0.86 * S), Vector3(0, -0.03 * S, -1.16 * S), 0.034 * S, 0.002 * S, EmpireKit.ACCENT2, 8)
	for i in 5:
		var z := (-0.5 + i * 0.24) * S
		var s := h.sec(z)
		m.cyl(Vector3(0, float(s["top"]) - 0.01 * S, z), Vector3(0, float(s["top"]) + (0.09 + 0.02 * (i % 2)) * S, z + 0.06 * S), 0.022 * S, 0.002 * S, EmpireKit.ACCENT2, 6)
		for sx in [-1.0, 1.0]:
			m.cyl(Vector3(sx * (float(s["hw"]) - 0.01 * S), -0.02 * S, z), Vector3(sx * (float(s["hw"]) + 0.1 * S), -0.05 * S, z + 0.08 * S), 0.018 * S, 0.002 * S, EmpireKit.ACCENT2, 6)
	# A tattered red sail on a mast aft, the skull on it; the skull on the hull.
	var mast_z := 0.42 * S
	m.cyl(Vector3(0, top - 0.01 * S, mast_z), Vector3(0, top + 0.42 * S, mast_z + 0.05 * S), 0.012 * S, 0.008 * S, EmpireKit.IRON, 8)
	m.cyl(Vector3(0, top + 0.4 * S, mast_z + 0.04 * S), Vector3(0, top + 0.39 * S, mast_z + 0.42 * S), 0.007 * S, 0.005 * S, EmpireKit.IRON, 6)
	var sail := PackedVector2Array([Vector2(0.0, 0.4), Vector2(0.36, 0.38), Vector2(0.4, 0.16), Vector2(0.33, 0.2), Vector2(0.3, 0.08), Vector2(0.24, 0.17),
		Vector2(0.19, 0.05), Vector2(0.13, 0.15), Vector2(0.07, 0.07), Vector2(0.0, 0.14)])
	for i in sail.size():
		sail[i] *= S
	m.slab(sail, Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(0, top, mast_z + 0.03 * S)), 0.008 * S, EmpireKit.ACCENT, EmpireKit.ACCENT)
	for sx in [-1.0, 1.0]:
		m.disc(Vector3(sx * 0.0055 * S, top + 0.28 * S, mast_z + 0.2 * S), Vector3(sx, 0, 0), Vector3.UP, 0.085 * S, EmpireKit.ROUNDEL, 24)
	ShipKit.roundel(d, h, -0.05 * S, 0.0, (0.085 if not d.big else 0.12) * S, EmpireKit.IRON, false)
	ShipKit.roundel(d, h, -0.05 * S, 0.27, 0.05 * S, EmpireKit.IRON)
	if d.big:
		var cs := Vector3(clampf(S * 0.07, 2.4, 3.2), clampf(S * 0.07, 2.4, 3.0), clampf(S * 0.16, 5.0, 7.0))
		for sx in [-1.0, 1.0]:
			ShipKit.containers(m, Vector3(sx * (h.hw(-0.3 * S) + 0.1), -cs.y * 0.5, -0.5 * S), sx, maxi(int(0.4 * S / (cs.z * 1.06)), 1), 1, cs, [EmpireKit.IRON, EmpireKit.ACCENT, EmpireKit.MAIN])
		for x in [-0.27, -0.09, 0.09, 0.27]:
			var up := 0.0 if absf(x) > 0.2 else 0.19
			ShipKit.nacelle(d, x * S, up * S, 0.46 * S, 1.0 * S, 0.075 * S, EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.ACCENT2})
			if up > 0.0:
				ShipKit.pylon(m, Vector3(x * S, 0.1 * S, 0.66 * S), Vector3(x * S, up * S, 0.66 * S), 0.18 * S, 0.04 * S, EmpireKit.IRON, EmpireKit.ACCENT2)
	else:
		for x in [-0.2, 0.2]:
			ShipKit.nacelle(d, x * S, 0.0, 0.36 * S, 1.0 * S, 0.07 * S, EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.ACCENT2})
		ShipKit.nacelle(d, 0.0, 0.18 * S, 0.5 * S, 1.0 * S, 0.06 * S, EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.ACCENT2})
		ShipKit.pylon(m, Vector3(0, 0.1 * S, 0.66 * S), Vector3(0, 0.18 * S, 0.66 * S), 0.14 * S, 0.03 * S, EmpireKit.IRON, EmpireKit.ACCENT2)
		for sx in [-1.0, 1.0]:   # (a gun under each scythe's root)
			ShipKit.gun(m, Vector3(sx * (h.hw_at(-0.1 * S, -0.03 * S) + 0.4), -0.03 * S, -0.1 * S), clampf(S * 0.3, 2.5, 6.0), clampf(S * 0.011, 0.1, 0.3))
	_lamps(d, h, -0.5, 0.4, 0.31)
	_fit(d, h, door, {"hatch": false, "radar": -0.3})


# --- The independents -------------------------------------------------------------------------------

static func _plain(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	var secs := _big(1.0, 1.0, 4.5, 4.0) if d.big else _small(1.0, 1.0, 4.5, 4.0)
	var door := _door(d, secs)
	var can := [-0.9, -0.76, 4] if d.big else [-0.72, -0.44, 3]
	var h := ShipKit.fuselage(d, secs, _paint(ShipKit.RING, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.IRON, EmpireKit.IRON,
		[[-0.34, -0.26, EmpireKit.ACCENT, 0.5], [0.5, 0.54, EmpireKit.ACCENT]], can), {"door": door, "cuts": [can[0], can[1], -0.34, -0.26, 0.5, 0.54]})
	_canopy(d, h, can[0], can[1], can[2], 2 if d.big else 1)
	ShipKit.plates(d, h, -0.2 * S, 0.46 * S, 0.2, 0.31, clampi(int(S / 2.8), 5, 16), 1, func(i: int, _r: int) -> int: return EmpireKit.MAIN if i % 3 != 2 else -1, clampf(S * 0.004, 0.045, 0.14))
	var top := h.top(0.1 * S)
	if d.big:
		var cs := Vector3(clampf(S * 0.07, 2.4, 3.2), clampf(S * 0.07, 2.4, 3.0), clampf(S * 0.16, 5.0, 7.0))
		var n := maxi(int(0.86 * S / (cs.z * 1.06)), 2)
		for sx in [-1.0, 1.0]:
			ShipKit.containers(m, Vector3(sx * (0.215 * S), -cs.y * (1.0 if d.v == 1 else 0.5), -0.46 * S), sx, n, 1 + d.v, cs, [EmpireKit.MAIN, EmpireKit.IRON, EmpireKit.ACCENT, EmpireKit.ACCENT2])
		_wings(d, [[ShipKit.wing(Vector3(0.16 * S, 0, 0.46 * S), Vector3(0.16 * S, 0, 0.78 * S), Vector3(0.46 * S, 0, 0.62 * S), Vector3(0.46 * S, 0, 0.8 * S), 0.04 * S, 0.02 * S, 4), EmpireKit.MAIN, EmpireKit.ACCENT]])
		for sx in [-1.0, 1.0]:
			ShipKit.nacelle(d, sx * 0.3 * S, 0.0, 0.46 * S, 1.0 * S, 0.085 * S, EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.STEEL})
		ShipKit.nacelle(d, 0.0, 0.2 * S, 0.46 * S, 1.0 * S, 0.075 * S, EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.STEEL})
		ShipKit.pylon(m, Vector3(0, 0.1 * S, 0.68 * S), Vector3(0, 0.2 * S, 0.68 * S), 0.18 * S, 0.04 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
	else:
		_wings(d, [[ShipKit.wing(Vector3(0.1 * S, 0, (-0.05 - 0.1 * d.v) * S), Vector3(0.1 * S, 0, 0.55 * S), Vector3(0.5 * S, 0.03 * S, 0.4 * S), Vector3(0.5 * S, 0.03 * S, 0.62 * S), 0.04 * S, 0.014 * S, 5),
			EmpireKit.MAIN, EmpireKit.ACCENT, [EmpireKit.ACCENT, 0.75, 1.0, 0.6, 0.02]]], 0.55, Vector3(0.14 * S, 0, 0.25 * S))
		for sx in [-1.0, 1.0]:
			ShipKit.blade(m, ShipKit.wing(Vector3(sx * 0.07 * S, 0.11 * S, 0.4 * S), Vector3(sx * 0.07 * S, 0.11 * S, 0.76 * S), Vector3(sx * 0.16 * S, 0.3 * S, 0.66 * S), Vector3(sx * 0.16 * S, 0.3 * S, 0.8 * S), 0.022 * S, 0.01 * S, 3), EmpireKit.ACCENT, EmpireKit.MAIN)
			ShipKit.nacelle(d, sx * 0.2 * S, 0.0, 0.36 * S, 1.0 * S, 0.07 * S, EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.STEEL})
		if d.v == 1:
			ShipKit.nacelle(d, 0.0, 0.18 * S, 0.46 * S, 1.0 * S, 0.055 * S, EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.STEEL})
			ShipKit.pylon(m, Vector3(0, 0.1 * S, 0.64 * S), Vector3(0, 0.18 * S, 0.64 * S), 0.16 * S, 0.03 * S, EmpireKit.MAIN, EmpireKit.ACCENT)
	ShipKit.roundel(d, h, 0.1 * S, 0.0, 0.07 * S, EmpireKit.STEEL, false)
	ShipKit.roundel(d, h, 0.1 * S, 0.27, 0.045 * S, EmpireKit.STEEL)
	_lamps(d, h, -0.5, 0.5)
	_fit(d, h, door)
