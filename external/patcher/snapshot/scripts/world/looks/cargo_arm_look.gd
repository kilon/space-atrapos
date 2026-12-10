extends RefCounted
## A ship's cargo arm's look (CargoArm drives it - scripts/world/station/cargo_arm.gd): an overhead gantry in the hold
## over the cargo hatch that runs out through the top corners of the open hatch - two side rails under the hatch's
## lintel, either side of a container's path; the housing (its rails, the yoke across their inner end with the hoist's
## drums, the rams that run the stages out, a red warning lamp), the telescoping stages sliding out of it, a trolley on
## each rail above each end of the load, the spreader hung from them on its four cables (two cross bars over the
## container's ends, a spine between them) with its jaws at the four corners that lock on the container's top corner
## castings. Separate meshes, so the joints move: the housing, each stage, the trolleys (a pair - one each side - at an
## end), the spreader, its jaws (the +z pair, the -z pair), one cable (a metre long, scaled). In the ship's empire's
## hull paint (EmpireKit zones; EmpireKit.mat("hull", emp)). Clean industrial steel - no dirt, no wear.
## Its frame: x along the arm (outward +), y up from the hatch's sill, z along the ship from the hatch's middle; every
## mesh's origin as frame() says (the housing's and each stage's at its outer end, the spreader's at its bottom middle).
## Everything stays in the hatch's opening (its width `w` along z, its height `h` over the sill): the rails in the
## margins beside the load, under the lintel; the load carried CARRY over the sill (clear of the hatch's leaf, lying
## out level as a lip).
## No class name (the live-code rule: a new script loaded by path) - load("res://scripts/world/looks/cargo_arm_look.gd").
## Edited live in Morpheas (Talos): this file is the "Cargo arm" entry's source.

const CARRY := 0.15          # a carried container's bottom over the sill (clear of the open leaf's treads, 0.13)
const LINTEL_GAP := 0.03     # the rails' top under the hatch's top
const RAIL_H := 0.14         # a rail's height
const RAIL_W := 0.11         # its width (in the margin beside the load)
const SIDE_GAP := 0.06       # from the load's flank to a rail's inner face
const SPREAD_T := 0.08       # the spreader's cross bars' depth
const CROSS_IN := 0.1        # the cross bars in from the load's ends
const JAW_DROP := 0.25       # the jaws down the load's flanks (past its top castings)
const JAW_TRAVEL := 0.012    # how far a jaw swings out to let go (its twist pins out of the castings' slots)
const TROLLEY_H := 0.05      # the trolleys under the rails
const STAGE_INSET := 0.012   # each stage a little inside the one before
const OVERLAP := 0.4         # a stage still in the one before it, fully out
const CABLE_R := 0.01        # the hoist cables' radius
const SIZE := Vector3(2.2, 1.9, 3.0)   # the container's (x across, y up, z its length) - container_look.gd's SIZE

## (ECurves - props_ec.gd: off until approved) Its ECM's layers: the housing (body) and each moving piece, at rest
## (stages in, the trolleys and the spreader at the housing's outer end, the spreader all the way up).
const PEC := "res://scripts/world/models/props_ec.gd"
const LAYERS := [["body", "Housing"], ["part:runway", "Runway"], ["part:stage#*", "Stages"], ["part:trolley#*", "Trolleys"],
	["part:spreader", "Spreader"], ["part:jaws#*", "Jaws"], ["part:cable#*", "Cables"]]

static var _cache := {}      # (built once a size: shared)


## The arm's numbers for a hatch `h` high, `w` wide and a container of `size` (x across, y up, z long): {carry (its
## bottom carried), su (the spreader's bottom, all the way up), spread_t, rail_top, rail_bot, zi / zo (a rail's inner and
## outer face), trolley_bot, cross (the cross bars' and trolleys' x from the spreader's middle), cable_z, jaw_travel,
## fits (the load through the hatch with the arm over it)}.
static func frame(h := 2.2, w := 2.6, size := SIZE) -> Dictionary:
	var rt := h - LINTEL_GAP
	var zo := minf(size.x * 0.5 + SIDE_GAP + RAIL_W, w * 0.5 - 0.03)
	var zi := maxf(size.x * 0.5 + 0.05, zo - RAIL_W)
	var su := CARRY + size.y + 0.01
	return {"carry": CARRY, "su": su, "spread_t": SPREAD_T, "rail_top": rt, "rail_bot": rt - RAIL_H, "zi": zi, "zo": zo,
		"trolley_bot": rt - RAIL_H - TROLLEY_H, "cross": size.z * 0.5 - CROSS_IN, "cable_z": size.x * 0.5 + 0.05,
		"jaw_travel": JAW_TRAVEL, "jaw_drop": JAW_DROP, "fits": su + SPREAD_T <= rt - 0.02 and zo - zi > 0.05}


## {housing (ArrayMesh, x from -lh to 0), stages ([ArrayMesh] the same), trolley, spreader, jaws_p, jaws_n, cable} +
## frame()'s numbers. `params`: {h, w (the hatch's), size (the container's), lh (the housing's length), n (stages),
## empire (the zones' paint is the material's: EmpireKit.mat("hull", empire))}.
static func build(_seed := 0, params := {}) -> Dictionary:
	var h := float(params.get("h", 2.2))
	var w := float(params.get("w", 2.6))
	var size: Vector3 = params.get("size", SIZE)
	var lh := float(params.get("lh", 3.45))
	var n := int(params.get("n", 3))
	var rw: Array = params.get("runway", [])
	var key: String = "%.2f/%.2f/%s/%.2f/%d/%s" % [h, w, str(size), lh, n, str(rw)] + load(PEC).tag()
	var keep := not bool(params.get("uncached", false))   # (uncached: a worker's build - props_ec.soon keeps it)
	if keep and _cache.has(key):
		return _cache[key]
	var f := frame(h, w, size)
	var out := f.duplicate()
	out["housing"] = _housing(f, size, lh)
	if rw.size() >= 2 and float(rw[1]) > 0.03:
		out["runway"] = _runway(f, float(rw[0]), float(rw[1]))
	var st: Array = []
	for k in n:
		st.append(_stage(f, lh, k, k == n - 1))
	out["stages"] = st
	out["trolley"] = _trolley(f)
	out["spreader"] = _spreader(f, size)
	out["jaws_p"] = _jaws(f, size, 1.0)
	out["jaws_n"] = _jaws(f, size, -1.0)
	out["cable"] = _cable()
	if (out["housing"] as Resource).has_meta("ec_objects"):
		out["model"] = _model(out, f)
	if keep:
		_cache[key] = out
	return out


## The housing (the bridge across the hold, riding along the ship under its runway rails): its two rails, plates on
## their tops, an end beam across their inner end (up under the rails: nothing over a container's way), the hoist's
## drums and their motors outside the rails beside it, two rams along the rails' outer faces that run the stages out, a
## red warning lamp, amber lamps at the rails' outer ends. Nothing past its inner end (it stands against the hold's wall).
static func _housing(f: Dictionary, size: Vector3, lh: float) -> ArrayMesh:
	var m: EmpireKit.Mesher = load(PEC).mesher()
	var rt: float = f["rail_top"]
	var rb: float = f["rail_bot"]
	var zi: float = f["zi"]
	var zo: float = f["zo"]
	var zm := (zi + zo) * 0.5
	var rw := zo - zi
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(lh, rt - rb, rw), Vector3(-lh * 0.5, (rt + rb) * 0.5, sz * zm), EmpireKit.MAIN)
		m.boxat(Vector3(lh - 0.1, 0.02, rw - 0.03), Vector3(-lh * 0.5, rb - 0.004, sz * zm), EmpireKit.STEEL)   # (the trolleys' track)
		m.boxat(Vector3(lh - 0.2, 0.03, 0.01), Vector3(-lh * 0.5, (rt + rb) * 0.5, sz * (zi - 0.004)), EmpireKit.ACCENT)   # (a band down its inner face)
		for k in int(lh / 0.9) + 1:   # (its plates up to the ceiling)
			m.boxat(Vector3(0.18, 0.01, rw), Vector3(-0.15 - k * 0.9, rt + 0.004, sz * zm), EmpireKit.STEEL)
		for k in 3:   # (hazard stripes at its outer end)
			m.boxat(Vector3(0.05, rt - rb - 0.04, 0.005), Vector3(-0.06 - k * 0.1, (rt + rb) * 0.5, sz * (zi - 0.006)), EmpireKit.HAZARD)
		m.tone = EmpireKit.LAMP_OWN
		m.boxat(Vector3(0.08, 0.04, 0.006), Vector3(-0.4, rb + 0.035, sz * (zi - 0.007)), EmpireKit.LAMP)
		m.tone = 0.0
	# The end beam across its inner end (up under the rails - never down over a container), the hoist's drums and their
	# motors outside the rails beside it (the inner end deep in the hold, against its far wall: nothing past the beam), the
	# rams that run the stages out along the rails' outer faces, the warning lamp.
	var eb := rb - 0.08
	m.boxat(Vector3(0.15, rt - eb, zo * 2.0), Vector3(-lh + 0.075, (rt + eb) * 0.5, 0), EmpireKit.IRON)
	var dr := (rt - rb) * 0.42
	var dy := (rt + rb) * 0.5
	for sz in [-1.0, 1.0]:
		var dz: float = sz * (zo + dr + 0.03)
		m.cyl(Vector3(-lh + 0.05, dy, dz), Vector3(-lh + 0.6, dy, dz), dr, dr, EmpireKit.STEEL, 14)   # (a drum)
		m.boxat(Vector3(0.22, (rt - rb) * 0.9, dr * 2.0 + 0.02), Vector3(-lh + 0.75, dy, dz), EmpireKit.ACCENT)   # (its motor)
		m.boxat(Vector3(0.2, 0.02, dr * 2.0), Vector3(-lh + 0.75, rt + 0.01 - 0.02, dz), EmpireKit.STEEL)
		var rz: float = sz * (zo + 0.035)
		m.cyl(Vector3(-lh + 0.95, dy, rz), Vector3(-lh + 1.6, dy, rz), 0.03, 0.03, EmpireKit.IRON, 12)   # (a ram: its barrel)
		m.cyl(Vector3(-lh + 1.6, dy, rz), Vector3(-lh + 2.1, dy, rz), 0.017, 0.017, EmpireKit.STEEL, 10)   # (its rod)
	m.boxat(Vector3(0.02, 0.025, zo * 1.6), Vector3(-lh + 0.16, eb + 0.02, 0), EmpireKit.HAZARD)
	m.tone = EmpireKit.LAMP_RED
	m.boxat(Vector3(0.02, 0.04, 0.24), Vector3(-lh + 0.16, eb + 0.06, 0), EmpireKit.LAMP)
	m.tone = 0.0
	return load(PEC).commit(m)


## A stage: its two rails (a little inside the one before), a collar at its outer end; the last one's end striped, an
## amber lamp under its tip.
static func _stage(f: Dictionary, lh: float, k: int, last: bool) -> ArrayMesh:
	var m: EmpireKit.Mesher = load(PEC).mesher()
	var s := STAGE_INSET * (k + 1)
	var rt: float = float(f["rail_top"]) - s
	var rb: float = float(f["rail_bot"]) + s
	var zi: float = float(f["zi"]) + s
	var zo: float = float(f["zo"]) - s
	var zm := (zi + zo) * 0.5
	var rw := zo - zi
	var zone: int = EmpireKit.STEEL if k % 2 == 0 else EmpireKit.MAIN
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(lh, rt - rb, rw), Vector3(-lh * 0.5, (rt + rb) * 0.5, sz * zm), zone)
		m.boxat(Vector3(0.1, rt - rb + s * 0.8, rw + s * 0.8), Vector3(-0.05, (rt + rb) * 0.5, sz * zm), EmpireKit.IRON)   # (its collar)
		if last:
			m.boxat(Vector3(0.006, rt - rb - 0.02, rw - 0.02), Vector3(0.003, (rt + rb) * 0.5, sz * zm), EmpireKit.HAZARD)
			m.tone = EmpireKit.LAMP_OWN
			m.boxat(Vector3(0.06, 0.012, rw - 0.03), Vector3(-0.16, rb - 0.006, sz * zm), EmpireKit.LAMP)
			m.tone = 0.0
	return load(PEC).commit(m)


## A pair of trolleys (one under each rail, at x 0): their blocks, their wheels' axles, the cables' sheaves.
static func _trolley(f: Dictionary) -> ArrayMesh:
	var m: EmpireKit.Mesher = load(PEC).mesher()
	var rb: float = f["rail_bot"]
	var zi: float = float(f["zi"]) + 0.01
	var zo: float = float(f["zo"]) - 0.01
	var zm := (zi + zo) * 0.5
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(0.3, TROLLEY_H, zo - zi), Vector3(0, rb - TROLLEY_H * 0.5, sz * zm), EmpireKit.IRON)
		for x in [-0.1, 0.1]:
			m.cyl(Vector3(x, rb - 0.012, sz * zi), Vector3(x, rb - 0.012, sz * zo), 0.018, 0.018, EmpireKit.STEEL, 8)
		m.boxat(Vector3(0.12, 0.012, zo - zi - 0.02), Vector3(0, rb - TROLLEY_H - 0.004, sz * zm), EmpireKit.ACCENT)
	return load(PEC).commit(m)


## The spreader (its origin at its bottom middle, on a container's roof): two cross bars over the load's ends (hazard
## stripes on their ends' faces), the spine between them clear of the roof's lifting eyes, its lamps.
static func _spreader(f: Dictionary, size: Vector3) -> ArrayMesh:
	var m: EmpireKit.Mesher = load(PEC).mesher()
	var cx: float = f["cross"]
	var hz := size.x * 0.5 + 0.03
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.12, SPREAD_T, hz * 2.0), Vector3(sx * cx, SPREAD_T * 0.5, 0), EmpireKit.MAIN)
		for k in 6:   # (hazard stripes on its outer face)
			m.boxat(Vector3(0.005, SPREAD_T - 0.02, 0.12), Vector3(sx * (cx + 0.062), SPREAD_T * 0.5, -hz + 0.2 + k * (hz * 2.0 - 0.4) / 5.0), EmpireKit.HAZARD)
		for sz in [-1.0, 1.0]:   # (its corner blocks, over the jaws)
			m.boxat(Vector3(0.16, SPREAD_T * 0.7, 0.12), Vector3(sx * cx, SPREAD_T * 0.35, sz * (hz - 0.06)), EmpireKit.IRON)
	var sh := SPREAD_T - 0.045   # (the spine's depth: under the cross bars' tops - clear of a hatch passage's ceiling lamp)
	m.boxat(Vector3(cx * 2.0 - 0.12, sh, 0.2), Vector3(0, 0.03 + sh * 0.5, 0), EmpireKit.IRON)   # (the spine)
	m.boxat(Vector3(cx * 2.0 - 0.3, 0.008, 0.12), Vector3(0, 0.03 + sh, 0), EmpireKit.STEEL)
	m.boxat(Vector3(0.5, sh, 0.3), Vector3(0, 0.03 + sh * 0.5, 0), EmpireKit.ACCENT)   # (its hub: the jaws' actuator)
	m.tone = EmpireKit.LAMP_RED
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(0.16, 0.02, 0.006), Vector3(0, 0.03 + sh * 0.5, sz * 0.153), EmpireKit.LAMP)
	m.tone = 0.0
	return load(PEC).commit(m)


## The jaws on one side (`sz` +1 / -1): a jaw at each end, hung under the cross bar's end down the load's flank, its twist
## pin into the top corner casting's slot; a hazard band on its face.
static func _jaws(f: Dictionary, size: Vector3, sz: float) -> ArrayMesh:
	var m: EmpireKit.Mesher = load(PEC).mesher()
	var cx: float = f["cross"]
	var zi := size.x * 0.5 + 0.018
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.14, JAW_DROP, 0.03), Vector3(sx * cx, -JAW_DROP * 0.5, sz * (zi + 0.015)), EmpireKit.STEEL)
		m.boxat(Vector3(0.08, 0.05, 0.022), Vector3(sx * cx, -0.11, sz * (zi - 0.009)), EmpireKit.IRON)   # (its twist pin)
		m.boxat(Vector3(0.1, 0.04, 0.004), Vector3(sx * cx, -JAW_DROP + 0.05, sz * (zi + 0.032)), EmpireKit.HAZARD)
	return load(PEC).commit(m)


## A runway rail (its origin at its middle, on the hatch's sill height - y as the frame's): a beam along the ship (z)
## `length` long, fixed under the ceiling `gap` over the rails' top, a hanger every 1.5 m; the bridge rides under it.
static func _runway(f: Dictionary, length: float, gap: float) -> ArrayMesh:
	var m: EmpireKit.Mesher = load(PEC).mesher()
	var rt: float = f["rail_top"]
	var bt := minf(gap, 0.12)
	m.boxat(Vector3(0.16, bt, length), Vector3(0, rt + bt * 0.5 + 0.002, 0), EmpireKit.IRON)
	m.boxat(Vector3(0.08, 0.012, length - 0.02), Vector3(0, rt + 0.006, 0), EmpireKit.STEEL)   # (its running face)
	if gap > bt + 0.02:
		for k in int(length / 1.5) + 1:
			m.boxat(Vector3(0.1, gap - bt, 0.1), Vector3(0, rt + bt + (gap - bt) * 0.5, -length * 0.5 + 0.1 + k * (length - 0.2) / maxf(int(length / 1.5), 1)), EmpireKit.STEEL)
	for sz in [-1.0, 1.0]:   # (its end stops, hazard-striped)
		m.boxat(Vector3(0.18, bt, 0.06), Vector3(0, rt + bt * 0.5, sz * (length * 0.5 - 0.03)), EmpireKit.HAZARD)
	return load(PEC).commit(m)


## A hoist cable a metre long, down from its origin (scaled to its length).
static func _cable() -> ArrayMesh:
	var m: EmpireKit.Mesher = load(PEC).mesher()
	m.cyl(Vector3.ZERO, Vector3(0, -1, 0), CABLE_R, CABLE_R, EmpireKit.STEEL, 6)
	return load(PEC).commit(m)


## (ECurves) The arm's ECM at rest: the housing the body, each moving piece a layer of its own placed as CargoArm._pose
## puts it with the stages in and the spreader all the way up (x 0: the housing's outer end).
static func _model(out: Dictionary, f: Dictionary) -> Dictionary:
	var at := func(p: Vector3) -> Dictionary: return {"xf": Transform3D(Basis(), p), "pivot": {"at": p, "moves": "slide"}}
	var cx := float(f["cross"])
	var su := float(f["su"])
	var e: Array = [["body", "Housing", out["housing"]]]
	if out.get("runway") is Mesh:
		e.append(["part:runway", "Runway", out["runway"], {"part": "runway"}])
	for k in (out["stages"] as Array).size():
		e.append(["part:stage#%d" % k, "Stage %d" % (k + 1), out["stages"][k], at.call(Vector3.ZERO)])
	for k in 2:
		e.append(["part:trolley#%d" % k, "Trolley %d" % (k + 1), out["trolley"], at.call(Vector3(cx if k == 1 else -cx, 0, 0))])
	e.append(["part:spreader", "Spreader", out["spreader"], at.call(Vector3(0, su, 0))])
	e.append(["part:jaws#p", "Jaws +z", out["jaws_p"], at.call(Vector3(0, su, 0))])
	e.append(["part:jaws#n", "Jaws -z", out["jaws_n"], at.call(Vector3(0, su, 0))])
	var top := su + float(f["spread_t"])
	var len := maxf(float(f["trolley_bot"]) - top, 0.01)
	var cz := float(f["cable_z"])
	for k in 4:
		var p := Vector3(cx if k % 2 == 1 else -cx, float(f["trolley_bot"]), cz if k < 2 else -cz)
		e.append(["part:cable#%d" % k, "Cable %d" % (k + 1), out["cable"], {"xf": Transform3D(Basis.from_scale(Vector3(1, len, 1)), p),
			"pivot": {"at": p, "moves": "hoist"}}])
	return load(PEC).model("cargo_arm", e)
