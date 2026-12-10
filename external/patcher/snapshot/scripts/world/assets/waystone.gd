extends RefCounted
## Waystone: a carved boundary stele - a stepped plinth, a tapering shaft in banded
## courses, a capital and a lamp on top - in an empire's look (EmpireKit: its stone,
## its paint, its lamps). A procedural asset of Morpheas (CustomAssets): build() runs
## on a worker and returns plain mesh arrays, no nodes. Its properties (PROPS, each
## part's in PARTS) shape it; at their defaults it's the stone as it always was. In
## Morpheas (params "_split") it comes in its parts - plinth, shaft, capital, lamp, and
## each piece a property adds its own (a foot "plinth#foot0", a horn "capital#horn1", a
## lamp's finial "lamp#finial"...) - each its own surface, with the joint where it sits.

const PARAMS := {
	"height": [7.0, 2.0, 24.0],
	"courses": [5, 1, 14],
	"sides": [8, 3, 24],
	"lean": [0.04, 0.0, 0.3],
	"empire": ["minoa", ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "pirates"]],
}

## (ECurves - props_ec.gd: off until approved) Its ECM's layers: the plinth the body, every other part its own.
const PEC := "res://scripts/world/models/props_ec.gd"
const LAYERS := [["body", "Plinth"], ["part:*", "Parts"]]

const ZONES := {"iron": EmpireKit.IRON, "main": EmpireKit.MAIN, "gold": EmpireKit.GOLD, "accent": EmpireKit.ACCENT, "lamp": EmpireKit.LAMP}

## The whole stone's properties (AssetProps).
const PROPS := [
	["Whole stone", [
		["stone_height", 1.0, 0.5, 2.0, "The whole stone's height (x its own): its shaft longer or shorter."],
		["girth", 1.0, 0.5, 2.0, "The whole stone's girth (x its own): plinth, shaft, capital and lamp all wider."],
		["lean_turn", 0.0, -180.0, 180.0, "Which way it leans, turned round (degrees)."],
		["lean_amount", 1.0, 0.0, 4.0, "How far it leans (x its own lean)."],
		["facets", 0, -5, 12, "Sides added to every round piece (fewer: a cruder, faceted stone)."],
	]],
	["Paint", [
		["paint_scheme", 0, ["the empire's own", "plain stone", "gilded bands", "dark iron"], "Its paint: the empire's bands, plain stone, gilded bands, or all dark iron."],
	]],
]

## Its parts (AssetParts): [id, label, the Parts browser's category, its own properties].
const PARTS := [
	["plinth", "Plinth", "Stone plinths", [
		["Blocks", [
			["plinth_width", 1.0, 0.4, 2.5, "The plinth's width across (x its own)."],
			["plinth_depth", 1.0, 0.4, 2.5, "The plinth's depth, front to back (x its own)."],
			["base_height", 0.35, 0.1, 1.5, "The bottom block's height (m)."],
			["step_height", 0.4, 0.1, 1.5, "Each step's height above it (m)."],
			["step_width", 1.0, 0.4, 1.5, "The steps' width (x their own): narrower or as wide as the base."],
			["plinth_steps", 2, 1, 5, "How many blocks the plinth is stacked from, the base among them."],
			["plinth_shape", 0, ["square", "round", "octagonal"], "The blocks' shape: square, round or eight-sided."],
		]],
		["Placing", [
			["plinth_turn", 0.0, -45.0, 45.0, "The whole plinth turned round its middle (degrees)."],
			["step_turn", 0.0, -45.0, 45.0, "The steps turned on the base, each a little more (degrees)."],
			["step_shift_x", 0.0, -0.5, 0.5, "The steps moved sideways on the base (as much of its width)."],
			["step_shift_z", 0.0, -0.5, 0.5, "The steps moved forward or back on the base (as much of its depth)."],
		]],
		["Details", [
			["base_zone", 0, ["iron", "main", "gold", "accent"], "The bottom block's finish: dark iron, stone, gold or the accent paint."],
			["step_zone", 0, ["main", "iron", "gold", "accent"], "The steps' finish: stone, dark iron, gold or the accent paint."],
			["plinth_rim", 0.0, 0.0, 0.3, "A raised rim round the base's top edge (its width, m): none at 0."],
			["plinth_feet", 0, 0, 8, "Corner blocks set round the base (a footing): how many."],
		]],
	], ["foot"]],
	["shaft", "Shaft", "Stone shafts", [
		["Courses", [
			["shaft_length", 1.0, 0.3, 2.5, "The shaft's length (x its own)."],
			["shaft_girth", 1.0, 0.4, 2.5, "The shaft's thickness (x its own)."],
			["shaft_taper", 0.7, 0.2, 1.5, "Its top's width against its foot's: under 1 tapering, over 1 flaring."],
			["courses_added", 0, -4, 8, "Courses added to (or taken from) the stone's own."],
			["course_swell", 0.0, -0.4, 0.4, "The middle courses fuller (over 0) or pinched (under 0): an entasis."],
			["course_jitter", 0.0, 0.0, 0.25, "Each course's width a little off its neighbours': a hand-cut, weathered shaft."],
			["shaft_sides", 0, -5, 16, "Sides added to the shaft's courses."],
		]],
		["Bands", [
			["course_stone", 0.86, 0.4, 0.98, "How much of each course is stone (the rest its painted band)."],
			["band_flare", 1.04, 1.0, 1.4, "The bands' width against the stone's: proud of it."],
			["band_every", 1, 1, 4, "A band after every course (1), every second (2)..."],
			["band_zone", 0, ["accent", "gold", "iron", "main"], "The bands' finish: the accent paint, gold, dark iron or plain stone."],
			["stone_zone", 0, ["main", "iron", "accent", "gold"], "The courses' finish: stone, dark iron, the accent paint or gold."],
		]],
		["Carving", [
			["shaft_flutes", 0, 0, 24, "Ribs carved down the shaft: how many round it."],
			["foot_collar", 0.0, 0.0, 0.4, "A collar round the shaft's foot (its height, m): none at 0."],
			["shaft_neck", 0.0, 0.0, 0.8, "A narrow neck between the shaft and its capital (its height, m)."],
		]],
	], ["collar", "flutes", "neck"]],
	["capital", "Capital", "Stone capitals", [
		["Capital", [
			["cap_width", 1.0, 0.4, 2.5, "The capital's width across (x its own)."],
			["cap_depth", 1.0, 0.4, 2.5, "The capital's depth, front to back (x its own)."],
			["cap_height", 0.35, 0.1, 1.2, "The capital's height (m)."],
			["cap_shape", 0, ["square", "round", "octagonal"], "The capital's shape: a square block, a drum or eight-sided."],
			["cap_tiers", 1, 1, 4, "Blocks stacked in the capital, each smaller than the one under it."],
			["cap_zone", 0, ["gold", "main", "iron", "accent"], "The capital's finish: gold, stone, dark iron or the accent paint."],
		]],
		["Capital placing", [
			["cap_turn", 0.0, -45.0, 45.0, "The capital turned on the shaft (degrees)."],
			["cap_tilt", 0.0, -20.0, 20.0, "The capital tipped forward or back (degrees)."],
			["cap_shift_x", 0.0, -0.4, 0.4, "The capital moved sideways on the shaft (m)."],
			["cap_shift_z", 0.0, -0.4, 0.4, "The capital moved forward or back on the shaft (m)."],
		]],
		["Capital ornament", [
			["cap_horns", 0, 0, 4, "Horns of consecration on its corners: how many."],
			["cap_lip", 0.0, 0.0, 0.2, "A thin slab on top, wider than the capital (its thickness, m)."],
			["cap_plate", 0.0, 0.0, 0.2, "A dark iron plate under the capital (its thickness, m)."],
			["cap_volutes", 0, ["none", "scrolls"], "Scrolls rolled at its two sides."],
			["cap_beads", 0, 0, 16, "Beads round its edge: how many."],
		]],
	], ["horn", "volute", "beads"]],
	["lamp", "Lamp", "Stone lamps", [
		["Lamp", [
			["lamp_height", 0.5, 0.1, 2.0, "The lamp's height (m)."],
			["lamp_radius", 1.0, 0.3, 3.0, "The lamp's width (x its own)."],
			["lamp_top", 0.714, 0.0, 1.6, "Its top's width against its foot's: a cone at 0, a cup over 1."],
			["lamp_shape", 0, ["round", "square", "faceted"], "The lamp's shape: round, a square lantern or a coarse faceted one."],
			["lamp_sides", 0, -4, 16, "Sides added to a round lamp."],
			["lamp_count", 1, 1, 5, "Lamps on the capital: one in the middle, the others round it."],
		]],
		["Lamp light", [
			["lamp_zone", 0, ["lamp", "gold", "accent"], "What it is: a lit lamp, a gold finial or a painted knob."],
			["lamp_tone", 0.0, 0.0, 1.0, "The light's colour: the empire's own (0), red, green, white, blue (1)."],
		]],
		["Lamp fittings", [
			["lamp_cage", 0, 0, 8, "Posts caging the lamp: how many."],
			["lamp_finial", 0.0, 0.0, 1.0, "A spike on the lamp's top (its height, m)."],
			["lamp_ring", 0.0, 0.0, 0.3, "A ring round the lamp's foot (how far it reaches out, m)."],
			["lamp_socket", 0.0, 0.0, 0.4, "A socket the lamp stands in (its height, m): the lamp raised on it."],
			["lamp_shift_x", 0.0, -0.4, 0.4, "The lamp moved sideways on the capital (m)."],
			["lamp_shift_z", 0.0, -0.4, 0.4, "The lamp moved forward or back on the capital (m)."],
			["lamp_tilt", 0.0, -30.0, 30.0, "The lamp tipped over to one side (degrees)."],
		]],
	], ["socket", "finial", "ring", "cage", "2", "3", "4", "5"]],
]


## Every property's value: the defaults, then what `params` sets (the game sets none: the stone as it was).
static func values(params: Dictionary) -> Dictionary:
	var v := {}
	var cats: Array = PROPS.duplicate()
	for pt: Array in PARTS:
		cats.append_array(pt[3])
	for c: Array in cats:
		for d: Array in c[1]:
			v[str(d[0])] = params.get(str(d[0]), d[1])
	return v


static func build(seed: int, params: Dictionary) -> Dictionary:
	var v := values(params)
	var split := bool(params.get("_split", false))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var jit := RandomNumberGenerator.new()   # (the properties' own randomness: the stone's draws untouched)
	jit.seed = seed + 7919
	var PE: GDScript = load(PEC)
	var ec: bool = PE.call("use_ec")   # (ECurve cages - props_ec.gd: a recorder a part, always - each its layer)
	var one: EmpireKit.Mesher = PE.call("mesher")
	var ms := {}   # part id -> its Mesher (split: each its own; else all one)
	var order: Array = []
	var M := func(id: String) -> EmpireKit.Mesher:
		if not ms.has(id):
			ms[id] = PE.call("mesher") if split or ec else one
			order.append(id)
		return ms[id]
	var joints: Array = []
	var back := Vector3.BACK
	var scheme := int(v["paint_scheme"])
	var zone := func(name: String) -> int:
		if scheme == 3 and name != "lamp":
			return EmpireKit.IRON
		if scheme == 1 and name == "accent":
			return EmpireKit.MAIN
		if scheme == 2 and name == "accent":
			return EmpireKit.GOLD
		return ZONES[name]
	var h: float = params["height"] * rng.randf_range(0.85, 1.15)
	var r := 0.55 + h * 0.05
	if v["stone_height"] != 1.0:
		h *= float(v["stone_height"])
	if v["girth"] != 1.0:
		r *= float(v["girth"])
	var sides: int = maxi(3, int(params["sides"]) + int(v["facets"]))
	# The plinth: its blocks stacked.
	var pm: EmpireKit.Mesher = M.call("plinth")
	var steps := int(v["plinth_steps"])
	var bh := float(v["base_height"])
	var sh := float(v["step_height"])
	var pw := float(v["plinth_width"])
	var pd := float(v["plinth_depth"])
	var pturn := Basis(Vector3.UP, deg_to_rad(float(v["plinth_turn"])))
	_block(pm, Vector3(r * 4.2 * pw, bh, r * 4.2 * pd), Transform3D(pturn, Vector3(0, bh * 0.5, 0)), zone.call(["iron", "main", "gold", "accent"][int(v["base_zone"])]), int(v["plinth_shape"]), sides)
	var top_y := bh
	for k in range(1, steps):
		var wk := r * (3.2 - 1.0 * (k - 1)) * float(v["step_width"])
		var at := Vector3(float(v["step_shift_x"]) * r * 4.2 * pw, top_y + sh * 0.5, float(v["step_shift_z"]) * r * 4.2 * pd)
		var b := pturn * Basis(Vector3.UP, deg_to_rad(float(v["step_turn"]) * k))
		_block(pm, Vector3(wk * pw, sh, wk * pd), Transform3D(b, pturn * at), zone.call(["main", "iron", "gold", "accent"][int(v["step_zone"])]), int(v["plinth_shape"]), sides)
		top_y += sh
	if v["plinth_rim"] > 0.0:
		var rw := float(v["plinth_rim"])
		var ex := Vector3(r * 4.2 * pw, 0.0, r * 4.2 * pd) * 0.5
		for s in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var long := Vector3(absf(s.z), 0, absf(s.x)) * ex * 2.0
			var size := Vector3(rw, rw * 0.6, rw) + long
			pm.box(size, Transform3D(pturn, pturn * (s * (ex - Vector3(rw, 0, rw) * 0.5) + Vector3(0, bh + rw * 0.3, 0))), zone.call("gold"))
	for i in int(v["plinth_feet"]):
		var a := TAU * (i + 0.5) / int(v["plinth_feet"])
		var p := Vector3(cos(a) * r * 2.1 * pw, bh * 0.35, sin(a) * r * 2.1 * pd)
		(M.call("plinth#foot%d" % i) as EmpireKit.Mesher).box(Vector3(r * 0.6, bh * 0.7, r * 0.6), Transform3D(pturn, pturn * p), zone.call("iron"))
		joints.append(["plinth", "plinth#foot%d" % i, pturn * p, pturn * Vector3(cos(a), 0, sin(a)), Vector3.UP])
	# The shaft: courses that taper and lean a little, a painted band between each.
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * float(params["lean"])
	if v["lean_turn"] != 0.0:
		lean = lean.rotated(Vector3.UP, deg_to_rad(float(v["lean_turn"])))
	if v["lean_amount"] != 1.0:
		lean *= float(v["lean_amount"])
	var smesh: EmpireKit.Mesher = M.call("shaft")
	var axis := (Vector3.UP + lean).normalized()   # (the shaft's: what sits on it sits along it)
	var n: int = maxi(1, int(params["courses"]) + int(v["courses_added"]))
	var y := top_y
	var foot := Vector3(0, y, 0) + lean * y
	var step := (h - 1.6) / n * float(v["shaft_length"])
	var rs := r * float(v["shaft_girth"])
	var taper := float(v["shaft_taper"])
	var ssides := maxi(3, sides + int(v["shaft_sides"]))
	var swell := float(v["course_swell"])
	var cut := float(v["course_stone"])
	var flare := float(v["band_flare"])
	var stone_z: int = zone.call(["main", "iron", "accent", "gold"][int(v["stone_zone"])])
	var band_z: int = zone.call(["accent", "gold", "iron", "main"][int(v["band_zone"])])
	if v["foot_collar"] > 0.0:
		(M.call("shaft#collar") as EmpireKit.Mesher).cyl(foot, foot + Vector3(0, float(v["foot_collar"]), 0), rs * 1.2, rs * 1.12, band_z, ssides)
		joints.append(["plinth", "shaft#collar", foot, axis, back])
	for i in n:
		var r0 := lerpf(rs, rs * taper, float(i) / n)
		var r1 := lerpf(rs, rs * taper, float(i + 1) / n)
		if swell != 0.0:
			r0 *= 1.0 + swell * sin(PI * float(i) / n)
			r1 *= 1.0 + swell * sin(PI * float(i + 1) / n)
		if v["course_jitter"] > 0.0:
			var j := 1.0 + jit.randf_range(-1.0, 1.0) * float(v["course_jitter"])
			r0 *= j
			r1 *= j
		var a := Vector3(0, y, 0) + lean * y
		var b := Vector3(0, y + step * cut, 0) + lean * (y + step)
		var c := Vector3(0, y + step, 0) + lean * (y + step)
		if (i + 1) % int(v["band_every"]) == 0:
			smesh.cyl(a, b, r0, r1, stone_z, ssides)
			smesh.cyl(b, c, r1 * flare, r1 * flare, band_z, ssides)
		else:
			smesh.cyl(a, c, r0, r1, stone_z, ssides)
		y += step
	var r_top := lerpf(rs, rs * taper, 1.0)
	for f in int(v["shaft_flutes"]):
		var an := TAU * f / int(v["shaft_flutes"])
		var off := Vector3(cos(an), 0, sin(an))
		var p0 := foot + off * rs
		var p1 := Vector3(0, y, 0) + lean * y + off * r_top
		(M.call("shaft#flutes") as EmpireKit.Mesher).cyl(p0, p1, rs * 0.07, r_top * 0.07, stone_z, 4)
	if int(v["shaft_flutes"]) > 0:
		joints.append(["shaft", "shaft#flutes", foot, axis, back])
	if v["shaft_neck"] > 0.0:
		var n0 := Vector3(0, y, 0) + lean * y
		(M.call("shaft#neck") as EmpireKit.Mesher).cyl(n0, n0 + Vector3(0, float(v["shaft_neck"]), 0), r_top * 0.6, r_top * 0.6, stone_z, ssides)
		joints.append(["shaft", "shaft#neck", n0, axis, back])
		y += float(v["shaft_neck"])
	# The capital and its lamp.
	var top := Vector3(0, y, 0) + lean * y
	var cm: EmpireKit.Mesher = M.call("capital")
	var ch := float(v["cap_height"])
	var cb := Basis(Vector3.UP, deg_to_rad(float(v["cap_turn"]))) * Basis(Vector3.RIGHT, deg_to_rad(float(v["cap_tilt"])))
	var cat := top + Vector3(float(v["cap_shift_x"]), 0, float(v["cap_shift_z"]))
	var cw := r * 2.0 * float(v["cap_width"])
	var cd := r * 2.0 * float(v["cap_depth"])
	var cap_z: int = zone.call(["gold", "main", "iron", "accent"][int(v["cap_zone"])])
	var cy := 0.0
	if v["cap_plate"] > 0.0:
		var t := float(v["cap_plate"])
		cm.box(Vector3(cw * 0.8, t, cd * 0.8), Transform3D(cb, cat + cb * Vector3(0, t * 0.5, 0)), zone.call("iron"))
		cy += t
	for k in int(v["cap_tiers"]):
		var s := 1.0 - 0.18 * k
		_block(cm, Vector3(cw * s, ch, cd * s), Transform3D(cb, cat + cb * Vector3(0, cy + ch * 0.5 + (0.005 if k == 0 else 0.0), 0)), cap_z, int(v["cap_shape"]), sides)
		cy += ch
	if v["cap_lip"] > 0.0:
		var t := float(v["cap_lip"])
		cm.box(Vector3(cw * 1.15, t, cd * 1.15), Transform3D(cb, cat + cb * Vector3(0, cy + t * 0.5, 0)), cap_z)
		cy += t
	for i in int(v["cap_horns"]):
		var sx := -1.0 if i % 2 == 0 else 1.0
		var sz := -1.0 if i < 2 else 1.0
		var hp := cat + cb * Vector3(sx * cw * 0.38, cy, sz * cd * 0.38)
		(M.call("capital#horn%d" % i) as EmpireKit.Mesher).cyl(hp, hp + cb * Vector3(sx * 0.08, ch * 1.2, 0), r * 0.12, r * 0.05, cap_z, 6)
		joints.append(["capital", "capital#horn%d" % i, hp, cb * Vector3.UP, cb * back])
	if v["cap_volutes"] == 1:
		for sx in [-1.0, 1.0]:
			var vp := cat + cb * Vector3(sx * cw * 0.5, cy - ch * 0.5, 0)
			var vid := "capital#volute_" + ("l" if sx < 0.0 else "r")
			(M.call(vid) as EmpireKit.Mesher).cyl(vp - cb * Vector3(0, 0, cd * 0.45), vp + cb * Vector3(0, 0, cd * 0.45), ch * 0.55, ch * 0.55, cap_z, 10)
			joints.append(["capital", vid, vp, cb * Vector3(sx, 0, 0), Vector3.UP])
	for i in int(v["cap_beads"]):
		var an := TAU * i / int(v["cap_beads"])
		var bp := cat + cb * Vector3(cos(an) * cw * 0.5, cy - ch * 0.5, sin(an) * cd * 0.5)
		(M.call("capital#beads") as EmpireKit.Mesher).box(Vector3.ONE * r * 0.12, Transform3D(cb, bp), zone.call("gold"))
	if int(v["cap_beads"]) > 0:
		joints.append(["capital", "capital#beads", cat + cb * Vector3(0, cy - ch * 0.5, 0), cb * Vector3.UP, cb * back])
	var la := cat + cb * Vector3(0, cy, 0)
	var lamp_on := "capital"
	if v["lamp_socket"] > 0.0:
		var t := float(v["lamp_socket"])
		(M.call("lamp#socket") as EmpireKit.Mesher).cyl(la, la + cb * Vector3(0, t, 0), r * 0.45, r * 0.4, zone.call("iron"), sides)
		joints.append(["capital", "lamp#socket", la, cb * axis, cb * back])
		la += cb * Vector3(0, t, 0)
		lamp_on = "lamp#socket"
	var lb := cb * Basis(Vector3.FORWARD, deg_to_rad(float(v["lamp_tilt"])))
	var lr := r * 0.35 * float(v["lamp_radius"])
	var lt := r * 0.25 * float(v["lamp_radius"]) if v["lamp_top"] == 0.714 else lr * float(v["lamp_top"])   # (0.714: its own 0.25 / 0.35)
	var lh := float(v["lamp_height"])
	var lsides := maxi(3, sides + int(v["lamp_sides"]))
	if int(v["lamp_shape"]) == 2:
		lsides = maxi(3, lsides / 2)
	var lamp_z: int = zone.call(["lamp", "gold", "accent"][int(v["lamp_zone"])])
	var tone := float(v["lamp_tone"])
	var lm := func(id: String) -> EmpireKit.Mesher:   # (a lamp's pieces: in the lamp's tone)
		var m: EmpireKit.Mesher = M.call(id)
		m.tone = tone
		return m
	var spots: Array = [Vector3(float(v["lamp_shift_x"]), 0, float(v["lamp_shift_z"]))]
	for i in int(v["lamp_count"]) - 1:
		var an := TAU * i / (int(v["lamp_count"]) - 1)
		spots.append(spots[0] + Vector3(cos(an), 0, sin(an)) * cw * 0.32)
	for i in spots.size():
		var base: Vector3 = la + cb * (spots[i] as Vector3)
		var s := 1.0 if i == 0 else 0.6
		var lid := "lamp" if i == 0 else "lamp#%d" % (i + 1)
		if int(v["lamp_shape"]) == 1:
			(lm.call(lid) as EmpireKit.Mesher).box(Vector3(lr * 2.0, lh, lr * 2.0) * s, Transform3D(lb, base + lb * Vector3(0, lh * 0.5 * s, 0)), lamp_z)
		else:
			(lm.call(lid) as EmpireKit.Mesher).cyl(base, base + lb * Vector3(0, lh * s, 0), lr * s, lt * s, lamp_z, lsides)
		joints.append([lamp_on, lid, base, lb * axis, lb * back])
	var lamp_top := la + cb * (spots[0] as Vector3) + lb * Vector3(0, lh, 0)
	if v["lamp_finial"] > 0.0:
		(lm.call("lamp#finial") as EmpireKit.Mesher).cyl(lamp_top, lamp_top + lb * Vector3(0, float(v["lamp_finial"]), 0), lr * 0.25, 0.0, zone.call("gold"), 6)
		joints.append(["lamp", "lamp#finial", lamp_top, lb * Vector3.UP, lb * back])
	if v["lamp_ring"] > 0.0:
		var rb := la + cb * (spots[0] as Vector3)
		(lm.call("lamp#ring") as EmpireKit.Mesher).cyl(rb, rb + lb * Vector3(0, 0.05, 0), lr + float(v["lamp_ring"]), lr + float(v["lamp_ring"]), zone.call("gold"), lsides)
		joints.append(["lamp", "lamp#ring", rb, lb * Vector3.UP, lb * back])
	for i in int(v["lamp_cage"]):
		var an := TAU * i / int(v["lamp_cage"])
		var pp := la + cb * (spots[0] as Vector3) + lb * Vector3(cos(an) * lr * 1.25, 0, sin(an) * lr * 1.25)
		(lm.call("lamp#cage") as EmpireKit.Mesher).cyl(pp, pp + lb * Vector3(0, lh, 0), r * 0.03, r * 0.03, zone.call("iron"), 4)
	if int(v["lamp_cage"]) > 0:
		joints.append(["lamp", "lamp#cage", la + cb * (spots[0] as Vector3), lb * Vector3.UP, lb * back])
	one.tone = 0.0
	var mat := "hull:" + str(params["empire"])
	var out := {"size": h}
	if ec:
		var es: Array = []
		for id: String in order:
			es.append(["body" if id == "plinth" else "part:" + id, id.capitalize(), ms[id], {"part": "" if id == "plinth" else id}])
		out["model"] = PE.call("model", "waystone", es)
		if not split:
			PE.call("prime", order.map(func(id): return ms[id]))
			out["surfaces"] = [{"arrays": PE.call("concat", order.map(func(id): return (ms[id] as EmpireKit.Mesher).arrays())), "material": mat}]
			return out
	if not split:
		out["surfaces"] = [{"arrays": one.arrays(), "material": mat}]
		return out
	out["surfaces"] = []
	for id: String in order:
		var arr: Array = (ms[id] as EmpireKit.Mesher).arrays()
		if arr.size() == Mesh.ARRAY_MAX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array and not (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			out["surfaces"].append({"arrays": arr, "material": mat, "part": id})
	# (the capital along the shaft's axis: it sits on the shaft's leaning top)
	joints.push_front(["shaft", "capital", top, cb * axis, cb * back])
	joints.push_front(["plinth", "shaft", foot, axis, back])
	out["joints"] = joints
	return out


## A block of the stone: a box (square), a drum (round, `sides` round) or eight-sided - `size` across, `xf` its middle.
static func _block(m: EmpireKit.Mesher, size: Vector3, xf: Transform3D, zone: int, shape: int, sides: int) -> void:
	if shape == 0:
		m.box(size, xf, zone)
		return
	var seg := sides if shape == 1 else 8
	var half := xf.basis * Vector3(0, size.y * 0.5, 0)
	var wide := Basis.from_scale(Vector3(size.x / maxf(size.z, 0.001), 1.0, 1.0))
	# (an ellipse when width and depth differ: the drum's points stretched along x)
	var a := xf.origin - half
	var b := xf.origin + half
	if m.has_method("ec_cap"):   # (an ECurve recorder: the drum's rings as quads, its ends grid-filled)
		_drum_ec(m, Transform3D(xf.basis * wide, (a + b) * 0.5), size, zone, seg)
		return
	var tmp := EmpireKit.Mesher.new()
	tmp.cyl(Vector3(0, -size.y * 0.5, 0), Vector3(0, size.y * 0.5, 0), size.z * 0.5, size.z * 0.5, zone, seg)
	var arr: Array = tmp.arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var to := Transform3D(xf.basis * wide, (a + b) * 0.5)
	var nb := to.basis.inverse().transposed()
	for i in vs.size():
		m.st.set_color(cs[i])
		m.st.set_normal((nb * ns[i]).normalized())
		m.st.set_uv(Vector2.ZERO)
		m.st.add_vertex(to * vs[i])


## (ECurves) `_block`'s drum on a recorder: `seg` round (`size.z` across before `to` stretches it), its ends filled.
static func _drum_ec(m: EmpireKit.Mesher, to: Transform3D, size: Vector3, zone: int, seg: int) -> void:
	m.call("ec_group")
	var lo: Array = []
	var hi: Array = []
	for i in seg:
		var t := TAU * i / seg
		var d := Vector3(cos(t), 0, sin(t)) * size.z * 0.5
		lo.append(to * (d - Vector3(0, size.y * 0.5, 0)))
		hi.append(to * (d + Vector3(0, size.y * 0.5, 0)))
	var c := to.origin
	for i in seg:
		var j := (i + 1) % seg
		m.quad(lo[i], lo[j], hi[j], hi[i], zone, c)
	var up := (to.basis * Vector3.UP).normalized()
	m.call("ec_cap", hi, zone, up)
	m.call("ec_cap", lo, zone, -up)
	m.call("ec_group")
