class_name ShipKit
extends RefCounted
## The ships' construction kit (EmpireHulls' designs, your ship's - MinoanShip): a ship gathered as a Design -
## its body (one mesh in its empire's material, each face's zone in its colour: EmpireKit), its glass, and its
## moving parts (landing legs swung out of their bays, the stern's door let down as a boarding ramp, its second
## section slid out, the rams pushing it, wings folded up for the ground, a radar turning), each a mesh of its
## own on a pivot with how it moves (`moves`: ShipRig poses them) - and its layout (`lay`: where its engines,
## legs, door and ramp are, how high it stands on the ground). Built in metres, at the ship's true size: a
## door is a door on a fighter and on a hauler - what grows with the ship is its hull, and how much of
## everything it carries.
## The pieces:
##   fuselage - a smooth skin lofted through sections (each a rounded shape: half width, top, bottom, the
##     height of its widest line, how square its upper and lower halves are), its faces' zones by a function
##     (paint schemes, a glass canopy, holes), a transom at the stern with a doorway; the Hull it returns
##     answers where the skin is (pt, nrm, top, bot, hw_at) for everything set on it:
##   plates (raised armour following the skin), band, strip (lamps, paint lines), windows, roundel, vent, rcs;
##   blade - a wing, a fin, a scythe: a lens-shaped section along a path (wing / arc make the paths);
##   nacelle - an engine: intake, cowl, radiator fins, nozzle petals, the lit throat; pylon;
##   leg - a landing leg with its bay's door; ramp - the stern's door and boarding ramp;
##   dome, mast, dish, gun, crate racks.
## Plain data throughout: made on worker threads.

const NATIVE := preload("res://scripts/core/native.gd")
const RING := 28                # points round a smooth fuselage
const RAMP_SLOPE := 0.44        # rad: a boarding ramp's slope at most
const HATCH_W := 4.2            # m: a cargo hatch's doorway along the ship (CargoHatch: its leaf) - a container (3 m long, 2.2 wide)
const HATCH_H := 3.4            # and its height over the hold's floor (at most: no higher than the hold's ceiling there) -
#                                 a container (1.9 m) under the cargo arm's spreader and trolley with room to spare
const HATCH_FRAME_W := 0.25     # m: the cargo hatch's flat frame round its opening (its jambs, sill and lintel)
const HATCH_FRAME_T := 0.12     # m: how far the frame's face stands out of the skin's outermost there (its doors hang on it)
const HATCH_LEAF_T := 0.1       # m: a door leaf's thickness (cargo_hatch.gd: two leaves, folded back flat against the frame)
const HATCH_STAIR_W := 0.85     # m: the boarding stair's width, along the opening's fore edge (the loader's lane clear beside it)
const HATCH_FILL_IN := 0.015     # m: a hatch's surround's face back of the modules' it fills for (none on one plane)
const HATCH_LEAF_GAP := 0.05     # m: its leaves off the frame's face (CargoHatch.LEAF_GAP: their rims and handles clear of it)
const HATCH_STAIR_IN := 0.06     # m: its strip in from the opening's fore edge - the sill's slot it's stowed in that wide and more
const HATCH_STAIR_SLOT := [0.21, 0.035]   # m: the slot's bottom and top under the sill (the stair stowed between: CargoHatch.STAIR_DROP)
const HATCH_STAIR_SLOPE := 0.7  # rad: the stair's slope let down to the floor under the sill (at its design's ground)
## The ships are spline cages, always (ship_cage.gd: a design's meshers record quads the way a modeller would lay them -
## the fewest points that keep the shape - meshed by the shared ECurve mesher, the same arrays out). The one exception: a
## big design's cargo-hatch FITTING runs (EmpireHulls._design, props "fit_try") on the plain triangle Mesher, throwaway
## tries nothing of which is ever shown - the cage is then made once with the fit found.
const CAGE := "res://scripts/world/models/ship_cage.gd"


## ship_ec.gd - the recorder's base and its statics (prime, model, stats, fuselage; loaded at run time: it names this class).
static func ec() -> GDScript:
	return load("res://scripts/world/models/ship_ec.gd")


## A recorder (ship_cage.gd's Rec): an EmpireKit.Mesher drawing ECurve quads.
static func ec_rec(glass := false) -> EmpireKit.Mesher:
	if not load("res://scripts/world/ecurve/ec_edited.gd").call("cages"):   # (the game: the plain Mesher - ECurve cages only in Morpheas / an edited asset, ec_edited.gd)
		return EmpireKit.Mesher.new()
	var cage: GDScript = load(CAGE)
	var r: EmpireKit.Mesher = cage.get_script_constant_map()["Rec"].new(glass)
	r.set_meta("mesh_level", cage.get_script_constant_map()["GAME_LEVEL"])   # (the game's meshes: ship_cage.GAME_LEVEL)
	return r


## (EC) A new group of welded points on `m` (each piece drawn its own): nothing on the old Mesher.
static func _grp(m: EmpireKit.Mesher) -> void:
	if m.has_method("ec_group"):
		m.call("ec_group")


## A fuselage's skin, asked where it is. Stations: {z, hw, top, bot, mid, et, eb} (m).
class Hull:
	var st: Array = []:
		set(v):
			st = v
			sk = NATIVE.make(&"AtrSkin")   # (pt, nrm, hw_at, t_at worked out by the native code - native/src/faces.cpp, the same to the last bit)
			if sk:
				var l := PackedFloat64Array()
				for s: Dictionary in v:
					l.append_array([s["z"], s["hw"], s["top"], s["bot"], s["mid"], s["et"], s["eb"]])
				sk.setup(l)
	var sk: RefCounted = null
	var n := RING

	func sec(z: float) -> Dictionary:
		if z <= float(st[0]["z"]):
			return st[0]
		for k in st.size() - 1:
			var a: Dictionary = st[k]
			var b: Dictionary = st[k + 1]
			if z <= float(b["z"]):
				var f := (z - float(a["z"])) / maxf(float(b["z"]) - float(a["z"]), 1e-5)
				var out := {"z": z}
				for key in ["hw", "top", "bot", "mid", "et", "eb"]:
					out[key] = lerpf(a[key], b[key], f)
				return out
		return st[st.size() - 1]

	## A section's point at `t` round it: 0 its top, 0.25 its right flank (+x), 0.5 its keel, 0.75 its left.
	static func at(s: Dictionary, t: float) -> Vector3:
		var a := TAU * t
		var sx := sin(a)
		var cy := cos(a)
		var e: float = s["et"] if cy >= 0.0 else s["eb"]
		var x: float = float(s["hw"]) * signf(sx) * pow(absf(sx), 2.0 / e)
		var y: float
		if cy >= 0.0:
			y = float(s["mid"]) + (float(s["top"]) - float(s["mid"])) * pow(cy, 2.0 / e)
		else:
			y = float(s["mid"]) - (float(s["mid"]) - float(s["bot"])) * pow(-cy, 2.0 / e)
		return Vector3(x, y, s["z"])

	func pt(z: float, t: float) -> Vector3:
		if sk:
			return sk.pt(z, t)
		return at(sec(z), t)

	## The skin's normal there (outward).
	func nrm(z: float, t: float) -> Vector3:
		if sk:
			return sk.nrm(z, t)
		var e := 0.004
		var dz := maxf((float(st[st.size() - 1]["z"]) - float(st[0]["z"])) * 0.004, 0.01)
		var across := pt(z, t + e) - pt(z, t - e)
		var along := pt(z + dz, t) - pt(z - dz, t)
		var nr := across.cross(along)
		if nr.length_squared() < 1e-12:
			return Vector3.UP
		nr = nr.normalized()
		var s := sec(z)
		if nr.dot(pt(z, t) - Vector3(0, s["mid"], z)) < 0.0:
			nr = -nr
		return nr

	func top(z: float) -> float:
		return sec(z)["top"]

	func bot(z: float) -> float:
		return sec(z)["bot"]

	func hw(z: float) -> float:
		return sec(z)["hw"]

	## The skin's half width at height `y`.
	func hw_at(z: float, y: float) -> float:
		if sk:
			return sk.hw_at(z, y)
		var s := sec(z)
		var up: bool = y >= float(s["mid"])
		var e: float = s["et"] if up else s["eb"]
		var span: float = (float(s["top"]) - float(s["mid"])) if up else (float(s["mid"]) - float(s["bot"]))
		var f := clampf(absf(y - float(s["mid"])) / maxf(span, 1e-4), 0.0, 1.0)
		var cy := pow(f, e * 0.5)
		return float(s["hw"]) * pow(sqrt(maxf(1.0 - cy * cy, 0.0)), 2.0 / e)

	## Where round the section its right flank is at height `y` (`t`; its left: 1 - t).
	func t_at(z: float, y: float) -> float:
		if sk:
			return sk.t_at(z, y)
		var s := sec(z)
		var up: bool = y >= float(s["mid"])
		var e: float = s["et"] if up else s["eb"]
		var span: float = (float(s["top"]) - float(s["mid"])) if up else (float(s["mid"]) - float(s["bot"]))
		var cy := pow(clampf(absf(y - float(s["mid"])) / maxf(span, 1e-4), 0.0, 1.0), e * 0.5)
		return acos(clampf(cy if up else -cy, -1.0, 1.0)) / TAU

	func z0() -> float:
		return st[0]["z"]

	func z1() -> float:
		return st[st.size() - 1]["z"]

	## The lowest its keel goes.
	func keel() -> float:
		var lo := INF
		for s in st:
			lo = minf(lo, s["bot"])
		return lo


## A ship being designed.
class Design:
	var S := 13.0                  # its half length (m)
	var emp := ""
	var big := false
	var v := 0
	var core := EmpireKit.Mesher.new()
	var glass := EmpireKit.Mesher.new()
	var shell := PackedVector3Array()    # its fuselage's skin alone, as triangles: its rooms are fitted inside it
	var parts: Array = []          # {name, m (what moves - unseen at rest), skin (what's seen at rest), at, parent, moves}
	var lay := {"engines": [], "legs": [], "ground": 0.0, "door": {}}
	var props := {}                # (the build's properties - EmpireHulls.PROPS, AssetProps.values; {} the game's: every default)
	## Made in parts (Morpheas - AssetParts): what's drawn goes to the part `cur` (core: its mesher; use() switches)
	## - the game's builds: one mesher, never split.
	var split := false
	var cur := "hull"
	var meshers := {}
	var joints: Array = []         # [parent, child, at, dir, up, mirror] (AssetParts' joints: where the parts meet)

	## (Made as spline cages: its meshers ship_cage.gd's recorders; its meta "ec". An inner class naming ShipKit breaks
	## its hot reload, so the path is spelled out.)
	func _init() -> void:
		if not load("res://scripts/world/ecurve/ec_edited.gd").call("cages"):
			return   # (the game's ship: the plain meshers above, no meta "ec" - ECurve cages only in Morpheas / an edited asset: ec_edited.gd)
		var rec: GDScript = load("res://scripts/world/models/ship_cage.gd")
		core = rec.get_script_constant_map()["Rec"].new(false)
		glass = rec.get_script_constant_map()["Rec"].new(true)
		set_meta("ec", true)

	## What's drawn from here goes to part `id` (split - else nothing changes): the part it went to before. (EC: one
	## recorder, each part's faces filed under it - its layer.)
	func use(id: String) -> String:
		var was := cur
		if has_meta("ec"):
			core.call("ec_part", id)
			cur = id
			return was
		if split and id != cur:
			meshers[cur] = core
			if not meshers.has(id):
				meshers[id] = EmpireKit.Mesher.new()
			core = meshers[id]
		cur = id
		return was

	## Part `child` meets `parent` at `at` (the first time said: kept).
	func joint(parent: String, child: String, at: Vector3, dir: Vector3, up: Vector3, mirror := false) -> void:
		for j: Array in joints:
			if j[1] == child:
				return
		joints.append([parent, child, at, dir, up, mirror])

	## A moving part: `at` its pivot's frame (the ship's space - its parent's, if it has one), `moves` how it
	## goes: [[channel ("gear" / "ramp" / "time"), from, to, kind ("rot" - an axis x angle, "slide" - a
	## vector, "spin" - an axis x rad/s), value]...].
	## Property `k` of the build (`def` - its default - when not set: the game's ship).
	func p(k: String, def: Variant = 1.0) -> Variant:
		return props.get(k, def)

	func part(name: String, at: Transform3D, moves: Array, parent := -1) -> Dictionary:
		var ecm := has_meta("ec")
		var rec: GDScript = load("res://scripts/world/models/ship_cage.gd")
		var p := {"name": name, "m": rec.get_script_constant_map()["Rec"].new(false) if ecm else EmpireKit.Mesher.new(), "skin": rec.get_script_constant_map()["Rec"].new(false) if ecm else EmpireKit.Mesher.new(), "at": at, "parent": parent, "moves": moves, "of": cur}
		parts.append(p)
		return p

	func u(x: float) -> float:
		return x * S


# --- The fuselage -----------------------------------------------------------------------------------

## Sections [z, hw, top, bot, mid?, et?, eb?] in the ship's unit space (the nose at z -1, its half length 1)
## made stations in metres, more of them between (a smooth line through the sections: no overshoot).
static func stations(secs: Array, S: float, step := 0.07, cuts := []) -> Array:
	var keys := ["hw", "top", "bot", "mid", "et", "eb"]
	var src: Array = []
	for s: Array in secs:
		var top: float = s[2]
		var bot: float = s[3]
		src.append({"z": float(s[0]) * S, "hw": float(s[1]) * S, "top": top * S, "bot": bot * S,
			"mid": (float(s[4]) if s.size() > 4 else (top + bot) * 0.5) * S, "et": float(s[5]) if s.size() > 5 else 2.6, "eb": float(s[6]) if s.size() > 6 else 2.6})
	# (each number's slope at each section: the mean of the two beside it - none where it turns)
	var slope: Array = []
	for i in src.size():
		var m := {}
		for k in keys:
			if i == 0 or i == src.size() - 1:
				var j := 1 if i == 0 else i
				m[k] = (float(src[j][k]) - float(src[j - 1][k])) / maxf(float(src[j]["z"]) - float(src[j - 1]["z"]), 1e-5)
			else:
				var d0 := (float(src[i][k]) - float(src[i - 1][k])) / maxf(float(src[i]["z"]) - float(src[i - 1]["z"]), 1e-5)
				var d1 := (float(src[i + 1][k]) - float(src[i][k])) / maxf(float(src[i + 1]["z"]) - float(src[i]["z"]), 1e-5)
				m[k] = 0.0 if d0 * d1 <= 0.0 else 2.0 * d0 * d1 / (d0 + d1)
		slope.append(m)
	var out: Array = []
	for i in src.size() - 1:
		var a: Dictionary = src[i]
		var b: Dictionary = src[i + 1]
		var h: float = float(b["z"]) - float(a["z"])
		var n := clampi(int(ceil(h / (step * S))), 1, 10)
		for q in n:
			var f := float(q) / n
			var st := {"z": lerpf(a["z"], b["z"], f)}
			var f2 := f * f
			var f3 := f2 * f
			for k in keys:
				st[k] = (2.0 * f3 - 3.0 * f2 + 1.0) * float(a[k]) + (f3 - 2.0 * f2 + f) * h * float(slope[i][k]) \
					+ (-2.0 * f3 + 3.0 * f2) * float(b[k]) + (f3 - f2) * h * float(slope[i + 1][k])
			st["hw"] = maxf(st["hw"], 0.01)
			out.append(st)
	out.append(src[src.size() - 1])
	for cz in cuts:   # (a station exactly there: a canopy's ends, a band's)
		var z := float(cz) * S
		for i in out.size() - 1:
			var a: Dictionary = out[i]
			var b: Dictionary = out[i + 1]
			if z > float(a["z"]) + 0.02 and z < float(b["z"]) - 0.02:
				var f := (z - float(a["z"])) / (float(b["z"]) - float(a["z"]))
				var st := {"z": z}
				for k in keys:
					st[k] = lerpf(a[k], b[k], f)
				out.insert(i + 1, st)
				break
	return out


## The fuselage: a skin through `secs` (unit space), each face's zone from `zone_of.call(z / S, t, y)` - z
## along the ship (-1 the nose), t round it (0 the top, 0.25 the right flank, 0.5 the keel), y its height
## (m): a zone, -1 nothing there (a hole), -2 glass. `opts`: "ring" (points round), "flat" (faceted: each
## face its own normal - armour, cut stone), "step" (stations' spacing, of S), "cuts" (z's, unit space, to
## have a station exactly at: a canopy's ends), "door": [half width, height,
## sill y] (m) - a doorway in the transom (the stern's end wall; without: closed).
static func fuselage(d: Design, secs: Array, zone_of: Callable, opts := {}) -> Hull:
	secs = _shaped(d, secs)
	zone_of = _painted(d, _cockpit(d, zone_of, int(opts.get("ring", RING))))
	# (a cargo hatch - the Design's meta "hatch" [z from, z to, y from, y to] (m), or "hatch_at" (how far from its nose
	# to its stern, its sill the stern door's): a hole in its starboard flank there, its leaf CargoHatch's; d.lay["hatch"])
	var hatch: Array = d.get_meta("hatch", []) if opts.has("door") else []   # (its main body's: the one with the stern's doorway)
	if hatch.is_empty() and d.has_meta("hatch_at") and opts.has("door"):
		var dr: Array = opts["door"]
		var zc := lerpf(float(secs[0][0]), float(secs[secs.size() - 1][0]), float(d.get_meta("hatch_at"))) * d.S
		var hh := float(d.get_meta("hatch_h", minf(HATCH_H, float(dr[1]))))   # (a tall hold's: its design's word - EmpireHulls)
		hatch = [zc - HATCH_W * 0.5, zc + HATCH_W * 0.5, float(dr[2]), float(dr[2]) + hh]
	if not hatch.is_empty():   # (its hole cut square: stations at its ends; the faces across its sill and lintel clipped there - _hatch_face)
		opts = opts.duplicate()
		opts["cuts"] = (opts.get("cuts", []) as Array) + [float(hatch[0]) / d.S, float(hatch[1]) / d.S]
	# (windows down both flanks - a lounge's view out: the Design's meta "ports" [[z from, z to, y from, y to]...] (m), or
	# "ports_at" (true: a band where a trader's first deck over the works has its lounge, TraderInteriorLook - forward of
	# its stair and lift); glass there, framed, its faces cut to the band; d.lay["ports"])
	var ports := _ports(d, secs, opts)
	if not ports.is_empty():
		opts = opts.duplicate()
		var pc: Array = opts.get("cuts", [])
		for pt: Array in ports:
			pc = pc + [float(pt[0]) / d.S, float(pt[1]) / d.S]
			for zm: float in _mullions(pt):
				pc = pc + [(zm - PORT_MULLION) / d.S, (zm + PORT_MULLION) / d.S]
		opts["cuts"] = pc
	var h := Hull.new()
	h.n = int(opts.get("ring", RING))
	h.st = stations(secs, d.S, float(opts.get("step", 0.07)), opts.get("cuts", []))
	var flat := bool(opts.get("flat", false))
	var n := h.n
	var rings: Array = []
	var norms: Array = []
	for s: Dictionary in h.st:
		var r := PackedVector3Array()
		for j in n:
			r.append(Hull.at(s, float(j) / n))
		rings.append(r)
	for i in rings.size():
		var nr := PackedVector3Array()
		var s: Dictionary = h.st[i]
		var mid := Vector3(0, s["mid"], s["z"])
		for j in n:
			var across: Vector3 = rings[i][(j + 1) % n] - rings[i][(j + n - 1) % n]
			var along: Vector3 = rings[mini(i + 1, rings.size() - 1)][j] - rings[maxi(i - 1, 0)][j]
			var v := across.cross(along)
			v = v.normalized() if v.length_squared() > 1e-12 else (rings[i][j] - mid).normalized()
			if v.dot(rings[i][j] - mid) < 0.0:
				v = -v
			nr.append(v)
		norms.append(nr)
	if not hatch.is_empty():   # (its flat frame's plane: the skin's outermost over the opening and its doors' swing - _hatch_planes)
		d.lay["hatch"] = _hatch_planes(rings, h, hatch)
	if not ports.is_empty():   # (each window's outer face: the flank's x at its middle)
		var lp: Array = []
		for pt: Array in ports:
			lp.append({"z0": float(pt[0]), "z1": float(pt[1]), "y0": float(pt[2]), "y1": float(pt[3]), "x": _flank_at(h, (float(pt[0]) + float(pt[1])) * 0.5, (float(pt[2]) + float(pt[3])) * 0.5)})
		d.lay["ports"] = lp
	if d.has_meta("ec"):   # (a cage: the same skin in quads, its hatch and windows built into it - ship_ec.gd)
		for i in rings.size() - 1:
			for j in n:
				var j1 := (j + 1) % n
				d.shell.append_array(PackedVector3Array([rings[i][j], rings[i][j1], rings[i + 1][j1], rings[i][j], rings[i + 1][j1], rings[i + 1][j]]))
		var e0: Dictionary = h.st[0]
		var e1: Dictionary = h.st[h.st.size() - 1]
		for j in n:   # (as the old: the nose's, then the transom's)
			d.shell.append_array(PackedVector3Array([Vector3(0, e0["mid"], e0["z"]), rings[0][j], rings[0][(j + 1) % n]]))
		for j in n:
			d.shell.append_array(PackedVector3Array([Vector3(0, e1["mid"], e1["z"]), rings[rings.size() - 1][j], rings[rings.size() - 1][(j + 1) % n]]))
		if d.core.has_method("ec_fuselage"):   # (a spline cage's recorder: the stations and points it needs - ship_cage.gd)
			d.core.call("ec_fuselage", d, h, rings, norms, hatch, ports, zone_of, flat, opts)
		else:
			ec().call("fuselage", d, h, rings, norms, hatch, ports, zone_of, flat, opts)
		return h
	var skin0 := d.core.n   # (its skin's triangles from here, its hatch's frame - kept clear of: _hatch_clear)
	for i in rings.size() - 1:
		var zm: float = (float(h.st[i]["z"]) + float(h.st[i + 1]["z"])) * 0.5
		var inner := Vector3(0, (float(h.st[i]["mid"]) + float(h.st[i + 1]["mid"])) * 0.5, zm)
		for j in n:
			var j1 := (j + 1) % n
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][j1]
			var c: Vector3 = rings[i + 1][j1]
			var e: Vector3 = rings[i + 1][j]
			d.shell.append_array(PackedVector3Array([a, b, c, a, c, e]))
			if not ports.is_empty() and _port_face(d, ports, zm, (j + 0.5) / n, [a, b, c, e], [norms[i][j], norms[i][j1], norms[i + 1][j1], norms[i + 1][j]], zone_of, flat, inner):
				continue
			if not hatch.is_empty() and zm > float(hatch[0]) and zm < float(hatch[1]) and (j + 0.5) / n > 0.0 and (j + 0.5) / n < 0.5:
				_hatch_face(d.core, hatch, [a, b, c, e], [norms[i][j], norms[i][j1], norms[i + 1][j1], norms[i + 1][j]], int(zone_of.call(zm / d.S, (j + 0.5) / n, (a.y + b.y + c.y + e.y) * 0.25)), flat, inner)
				continue
			var zone: int = zone_of.call(zm / d.S, (j + 0.5) / n, (a.y + b.y + c.y + e.y) * 0.25)
			if zone == -1:
				continue
			var m: EmpireKit.Mesher = d.glass if zone == -2 else d.core
			if flat and zone != -2:
				m.quad(a, b, c, e, zone, inner)
			else:
				m.quad_n(a, b, c, e, norms[i][j], norms[i][j1], norms[i + 1][j1], norms[i + 1][j], maxi(zone, 0))
	if d.lay.has("hatch") and not hatch.is_empty():   # (its frame and surround: finish's - _hatch_clear - once what's round it is known)
		d.set_meta("hatch_skin", [d.core.get_instance_id(), skin0, d.core.n])
	# The nose's tip closed; the stern's transom, its doorway.
	var s0: Dictionary = h.st[0]
	var tip := Vector3(0, s0["mid"], s0["z"])
	for j in n:   # (glass where the paint says so: a glazed nose's tip glazed too - the view ahead)
		var tz0 := int(zone_of.call(float(s0["z"]) / d.S, (j + 0.5) / n, float(s0["mid"])))
		(d.glass if tz0 == -2 else d.core).tri(tip, rings[0][j], rings[0][(j + 1) % n], maxi(tz0, 0), tip + Vector3(0, 0, 1))
		d.shell.append_array(PackedVector3Array([tip, rings[0][j], rings[0][(j + 1) % n]]))
	var last: PackedVector3Array = rings[rings.size() - 1]
	var sl: Dictionary = h.st[h.st.size() - 1]
	var end := Vector3(0, sl["mid"], sl["z"])
	for j in n:
		d.shell.append_array(PackedVector3Array([end, last[j], last[(j + 1) % n]]))
	var door: Array = opts.get("door", [])
	var tz := int(opts.get("transom", EmpireKit.IRON))
	if door.is_empty():
		for j in n:
			d.core.tri(end, last[j], last[(j + 1) % n], tz, end - Vector3(0, 0, 1))
	else:
		var dw: float = door[0]
		var y0: float = door[2]
		var y1: float = y0 + float(door[1])
		var c := Vector3(0, (y0 + y1) * 0.5, end.z)
		var behind := c - Vector3(0, 0, 1)
		var on_rect := func(p: Vector3) -> Array:   # (where the line from the doorway's middle to p leaves it: [point, its edge])
			var dir := p - c
			var tx := dw / maxf(absf(dir.x), 1e-6)
			var ty := (y1 - y0) * 0.5 / maxf(absf(dir.y), 1e-6)
			if tx < ty:
				return [c + dir * tx, 0 if dir.x > 0.0 else 2]
			return [c + dir * ty, 1 if dir.y > 0.0 else 3]
		var corner := func(e0: int, e1: int) -> Vector3:
			var sx := 1.0 if 0 in [e0, e1] else -1.0
			var sy := 1.0 if 1 in [e0, e1] else -1.0
			return Vector3(sx * dw, y1 if sy > 0.0 else y0, end.z)
		for j in n:
			var p0: Vector3 = last[j]
			var p1: Vector3 = last[(j + 1) % n]
			var q0: Array = on_rect.call(p0)
			var q1: Array = on_rect.call(p1)
			d.core.tri(p0, p1, q1[0], tz, behind)
			if q0[1] == q1[1]:
				d.core.tri(p0, q1[0], q0[0], tz, behind)
			else:
				var k: Vector3 = corner.call(q0[1], q1[1])
				d.core.tri(p0, q1[0], k, tz, behind)
				d.core.tri(p0, k, q0[0], tz, behind)
	return h


# --- On the skin ------------------------------------------------------------------------------------

## A frame at the skin: x round it, y out of it, z along the ship.
static func frame(h: Hull, z: float, t: float, lift := 0.0) -> Transform3D:
	var nr := h.nrm(z, t)
	var along := (h.pt(z + 0.05, t) - h.pt(z - 0.05, t))
	along = (along - nr * along.dot(nr)).normalized() if along.length() > 1e-6 else Vector3(0, 0, 1)
	var across := nr.cross(along).normalized()
	return Transform3D(Basis(across, nr, along), h.pt(z, t) + nr * lift)


## Armour plates over the skin between z0..z1 (m) and t0..t1 (round it), `cols` along by `rows` round:
## raised `lift`, gaps between them (the plating's seams), following the skin's curve. `zone`: an int, or a
## function (col, row) -> zone (-1: none there). `mirror`: on the other flank too (t -> 1 - t). `ids`: each
## flank's plates a part of its own ([this flank's, the other's] - Design.use; [] as drawn). The plating's properties
## (EmpireHulls.PARTS "plating") reshape them: at their defaults, the plates as given.
static func plates(d: Design, h: Hull, z0: float, z1: float, t0: float, t1: float, cols: int, rows: int, zone: Variant, lift := 0.05, mirror := true, gap := 0.06, ids := []) -> void:
	var m := d.core
	if float(d.p("plate_columns")) != 1.0:
		cols = maxi(int(round(cols * float(d.p("plate_columns")))), 1)
	gap *= float(d.p("plate_gap"))
	lift *= float(d.p("plating_lift"))
	rows += int(d.p("plating_rows", 0))
	if float(d.p("plating_from", 0.0)) != 0.0:
		z0 += float(d.p("plating_from", 0.0)) * d.S
	if float(d.p("plating_to", 0.0)) != 0.0:
		z1 += float(d.p("plating_to", 0.0)) * d.S
	if float(d.p("plating_top", 0.0)) != 0.0:
		t0 = clampf(t0 + float(d.p("plating_top", 0.0)), 0.0, 0.5)
	if float(d.p("plating_bottom", 0.0)) != 0.0:
		t1 = clampf(t1 + float(d.p("plating_bottom", 0.0)), 0.0, 0.5)
	if float(d.p("plating_shift", 0.0)) != 0.0:
		t0 = clampf(t0 + float(d.p("plating_shift", 0.0)), 0.0, 0.5)
		t1 = clampf(t1 + float(d.p("plating_shift", 0.0)), 0.0, 0.5)
	var pat := int(d.p("plating_pattern", 0))
	var col := int(d.p("plating_colour", 0))
	var trim := int(d.p("plating_trim", 0))
	var bevel := float(d.p("plating_bevel", 0.0))
	var stagger := float(d.p("plating_stagger", 0.0))
	var missing := float(d.p("plating_missing", 0.0))
	var rivets := float(d.p("plating_rivets", 0.0))
	var taper := float(d.p("plating_taper", 0.0))
	var wave := float(d.p("plating_wave", 0.0))
	var was := d.cur
	for side in ([0, 1] if mirror else [0]):
		if not ids.is_empty():
			d.use(str(ids[mini(side, ids.size() - 1)]))
			m = d.core
		for i in cols:
			for r in rows:
				var zn: int = zone.call(i, r) if zone is Callable else int(zone)
				match pat:   # (the plates' pattern: the design's own, every one, every other one, one in three)
					1: zn = zn if zn >= 0 else EmpireKit.MAIN
					2: zn = -1 if (i + r) % 2 == 1 else (zn if zn >= 0 else EmpireKit.MAIN)
					3: zn = -1 if (i + r) % 3 != 0 else (zn if zn >= 0 else EmpireKit.MAIN)
				if zn < 0:
					continue
				if missing > 0.0 and float(absi(hash([side, i, r])) % 1000) < missing * 1000.0:
					continue
				if col > 0:
					zn = zone_pick(col)
				var pl := lift
				if wave != 0.0:
					pl = lift * (1.0 + wave * sin(i * 1.7 + r * 2.3))
				var za := lerpf(z0, z1, (i + gap) / cols)
				var zb := lerpf(z0, z1, (i + 1.0 - gap) / cols)
				var ta := lerpf(t0, t1, (r + gap) / rows)
				var tb := lerpf(t0, t1, (r + 1.0 - gap) / rows)
				if stagger != 0.0 and i % 2 == 1:   # (every other one moved round the hull: laid like bricks)
					ta += stagger * (t1 - t0) / rows
					tb += stagger * (t1 - t0) / rows
				if taper != 0.0:   # (narrower round the hull towards the run's ends)
					var k := 1.0 - taper * absf((i + 0.5) / cols * 2.0 - 1.0)
					var tmid := (ta + tb) * 0.5
					ta = tmid + (ta - tmid) * k
					tb = tmid + (tb - tmid) * k
				if side == 1:
					ta = 1.0 - ta
					tb = 1.0 - tb
				_grp(m)
				var su := clampi(int(ceil(absf(zb - za) / (d.S * 0.06))), 1, 4)
				var sv := clampi(int(ceil(absf(tb - ta) * h.n * 0.8)), 1, 5)
				var g: Array = []   # (its grid: [point on the skin, normal])
				for a in su + 1:
					var row: Array = []
					for b in sv + 1:
						var z := lerpf(za, zb, float(a) / su)
						var t := lerpf(ta, tb, float(b) / sv)
						row.append([h.pt(z, t), h.nrm(z, t)])
					g.append(row)
				var top := g   # (its face: the grid - or, bevelled, drawn in from its edges)
				if bevel > 0.0:
					top = []
					for a in su + 1:
						var row: Array = []
						for b in sv + 1:
							var z := lerpf(lerpf(za, zb, bevel * 0.5), lerpf(za, zb, 1.0 - bevel * 0.5), float(a) / su)
							var t := lerpf(lerpf(ta, tb, bevel * 0.5), lerpf(ta, tb, 1.0 - bevel * 0.5), float(b) / sv)
							row.append([h.pt(z, t), h.nrm(z, t)])
						top.append(row)
				for a in su:
					for b in sv:
						var q := [top[a][b], top[a][b + 1], top[a + 1][b + 1], top[a + 1][b]]
						m.quad_n(q[0][0] + q[0][1] * pl, q[1][0] + q[1][1] * pl, q[2][0] + q[2][1] * pl, q[3][0] + q[3][1] * pl, q[0][1], q[1][1], q[2][1], q[3][1], zn)
				# (its edges, down to the skin)
				var rim: Array = []
				var rt: Array = []
				for a in su + 1:
					rim.append(g[a][0])
					rt.append(top[a][0])
				for b in range(1, sv + 1):
					rim.append(g[su][b])
					rt.append(top[su][b])
				for a in range(su - 1, -1, -1):
					rim.append(g[a][sv])
					rt.append(top[a][sv])
				for b in range(sv - 1, 0, -1):
					rim.append(g[0][b])
					rt.append(top[0][b])
				var mid: Vector3 = (g[0][0][0] + g[su][sv][0]) * 0.5
				var ez := zn if trim == 0 else zone_pick(trim)
				for k in rim.size():
					var p: Array = rim[k]
					var q2: Array = rim[(k + 1) % rim.size()]
					var p2: Array = rt[k]
					var q3: Array = rt[(k + 1) % rt.size()]
					m.quad(p[0], q2[0], q3[0] + q3[1] * pl, p2[0] + p2[1] * pl, ez, mid)
				if rivets > 0.0:   # (a rivet at each corner)
					var rs := clampf(d.S * 0.004, 0.04, 0.12) * rivets
					for c: Array in [top[0][0], top[0][sv], top[su][0], top[su][sv]]:
						m.boxat(Vector3.ONE * rs, c[0] + c[1] * (pl + rs * 0.3) + ((mid - c[0]) * 0.12), EmpireKit.IRON)
	if not ids.is_empty():
		d.use(was)


## Zone `i` of the parts' colour pickers (1 the hull's colour, 2 its accent, 3 gold, 4 iron, 5 its second accent, 6 steel).
static func zone_pick(i: int) -> int:
	return [EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.GOLD, EmpireKit.IRON, EmpireKit.ACCENT2, EmpireKit.STEEL][clampi(i, 0, 6)]


## A band round the hull between z0 and z1 (a painted ring, a gold hoop, a collar), `lift` proud of it;
## t0..t1: only that much of the way round (and mirrored on the other flank if not all round).
static func band(d: Design, h: Hull, z0: float, z1: float, zone: int, lift := 0.03, t0 := 0.0, t1 := 1.0) -> void:
	if float(d.p("band_width")) != 1.0:   # (wider or narrower about its middle)
		var bm := (z0 + z1) * 0.5
		var bh := (z1 - z0) * 0.5 * float(d.p("band_width"))
		z0 = bm - bh
		z1 = bm + bh
	var whole := t1 - t0 >= 0.999
	var steps := clampi(int(ceil((z1 - z0) / (d.S * (0.2 if d.core.has_method("ec_lathe") else 0.05)))), 1, 8)   # (a spline cage: the rows it needs)
	var nt := maxi(int(ceil((t1 - t0) * h.n)), 2)
	_grp(d.core)
	for side in ([0] if whole else [0, 1]):
		for a in steps:
			for b in nt:
				var q: Array = []
				for c in [[a, b], [a, b + 1], [a + 1, b + 1], [a + 1, b]]:
					var z := lerpf(z0, z1, float(c[0]) / steps)
					var t := lerpf(t0, t1, float(c[1]) / nt)
					if side == 1:
						t = 1.0 - t
					q.append([h.pt(z, t), h.nrm(z, t)])
				d.core.quad_n(q[0][0] + q[0][1] * lift, q[1][0] + q[1][1] * lift, q[2][0] + q[2][1] * lift, q[3][0] + q[3][1] * lift, q[0][1], q[1][1], q[2][1], q[3][1], zone)
				if a == 0:
					d.core.quad(q[0][0], q[1][0], q[1][0] + q[1][1] * lift, q[0][0] + q[0][1] * lift, zone, q[0][0] + Vector3(0, 0, 1))
				if a == steps - 1:
					d.core.quad(q[3][0], q[2][0], q[2][0] + q[2][1] * lift, q[3][0] + q[3][1] * lift, zone, q[3][0] - Vector3(0, 0, 1))
				if not whole and (b == 0 or b == nt - 1):
					var e0: Array = q[0] if b == 0 else q[1]
					var e1: Array = q[3] if b == 0 else q[2]
					d.core.quad(e0[0], e1[0], e1[0] + e1[1] * lift, e0[0] + e0[1] * lift, zone, (q[0][0] + q[2][0]) * 0.5)


## A line along the hull at `t` round it, from z0 to z1: `n` pieces `w` wide (m), each `fill` of its share long
## (1: one unbroken line; less: dashes - a row of lamps). On both flanks (`mirror`); `ids`: each flank's a part of its
## own ([this flank's, the other's] - Design.use; [] as drawn).
static func strip(d: Design, h: Hull, t: float, z0: float, z1: float, w: float, zone: int, n := 6, fill := 1.0, lift := 0.02, mirror := true, tone := 0.0, flash := 0.0, ids := []) -> void:
	w *= float(d.p("strip_width"))
	var was := d.cur
	d.core.tone = tone
	for side in ([0, 1] if mirror and absf(t - 0.5) > 0.002 and t > 0.002 else [0]):
		if not ids.is_empty():   # (the lamps' colour on the mesher drawn into: none left on the last)
			d.core.tone = 0.0
			d.use(str(ids[mini(side, ids.size() - 1)]))
			d.core.tone = tone
		var tt := t if side == 0 else 1.0 - t
		for i in n:
			var za := lerpf(z0, z1, (i + (1.0 - fill) * 0.5) / n)
			var zb := lerpf(z0, z1, (i + 1.0 - (1.0 - fill) * 0.5) / n)
			var f := frame(h, (za + zb) * 0.5, tt, lift * 0.5)
			var a := h.pt(za, tt)
			var b := h.pt(zb, tt)
			f.basis.z = (b - a).normalized()
			f.basis.x = f.basis.y.cross(f.basis.z).normalized()
			f.basis.y = f.basis.z.cross(f.basis.x).normalized()
			var col := d.core._c(zone, flash)
			_box_col(d.core, Vector3(w, lift * 2.0, a.distance_to(b)), f, col)
	d.core.tone = 0.0
	if not ids.is_empty():
		d.use(was)


## (A box whose faces carry `col` as it is - a flashing lamp's green channel.)
static func _box_col(m: EmpireKit.Mesher, size: Vector3, xf: Transform3D, col: Color) -> void:
	var zone := int(round(col.r * 16.0))
	_grp(m)
	var hh := size * 0.5
	var p := []
	for i in 8:
		p.append(xf * Vector3(hh.x if i & 1 else -hh.x, hh.y if i & 2 else -hh.y, hh.z if i & 4 else -hh.z))
	for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		m.quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], zone, xf.origin, col.g)


## A row of lit windows along both flanks at height `y`: each `w` long and `ht` high, every `pitch` m. `ids`: each
## flank's row a part of its own ([this flank's (t round the hull under 0.5), the other's]; [] as drawn).
static func windows(d: Design, h: Hull, y: float, z0: float, z1: float, pitch: float, w := 1.0, ht := 0.5, zone := EmpireKit.LAMP, ids := []) -> void:
	var n := maxi(int((z1 - z0) / pitch), 1)
	var was := d.cur
	for i in n:
		var z := z0 + (i + 0.5) * (z1 - z0) / n
		var s := h.sec(z)
		if y > float(s["top"]) - ht or y < float(s["bot"]) + ht:
			continue
		var t := h.t_at(z, y)
		for tt in [t, 1.0 - t]:
			if not ids.is_empty():
				d.use(str(ids[0 if tt == t else 1]))
			var f := frame(h, z, tt, 0.0)
			d.core.box(Vector3(ht, 0.05, w), f, zone)
			d.core.box(Vector3(ht + 0.14, 0.03, w + 0.14), f, EmpireKit.IRON)
	if not ids.is_empty():
		d.use(was)


## The emblem: a roundel on the skin at (z, t), `r` its radius (m), a gold rim round it.
static func roundel(d: Design, h: Hull, z: float, t: float, r: float, rim := EmpireKit.GOLD, mirror := true) -> void:
	r *= float(d.p("emblem_size"))
	if r <= 0.0:
		return
	var was := d.cur
	z += float(d.p("emblem_shift", 0.0)) * d.S
	var top := t <= 0.002 or absf(t - 0.5) <= 0.002
	r *= float(d.p("emblem_top_size")) if top else float(d.p("emblem_flank_size"))
	if not top:
		t += float(d.p("emblem_side_position", 0.0))
	var rim_r := r * 1.1 if float(d.p("emblem_rim")) == 1.0 else r * (1.0 + 0.1 * float(d.p("emblem_rim")))
	var rz := int(d.p("rim_zone", 0))
	if rz > 0:
		rim = [rim, EmpireKit.GOLD, EmpireKit.STEEL, EmpireKit.IRON, EmpireKit.ACCENT][rz]
	var lift := float(d.p("emblem_depth", 0.06))
	var rh := float(d.p("rim_height"))
	var tilt := float(d.p("emblem_tilt", 0.0))
	var row := int(d.p("emblem_pairs", 0))
	for zi in row + 1:
		var zz := z + zi * r * 2.5 + (float(d.p("emblem_top_shift", 0.0)) * d.S if top else 0.0)
		if r <= 0.0:
			break
		for tt in ([t, 1.0 - t] if mirror and t > 0.002 and absf(t - 0.5) > 0.002 else [t]):
			var f := frame(h, zz, tt)
			var nr := f.basis.y
			if tilt != 0.0:
				nr = nr.rotated(f.basis.x.normalized(), tilt)
			var up := Vector3.UP if absf(nr.y) < 0.9 else Vector3(0, 0, -1)
			up = (up - nr * up.dot(nr)).normalized()
			# (set as deep as the skin curves away under it: its edge on the skin, not over it)
			var sink := 0.0
			for k in 8:
				var a := TAU * k / 8.0
				var q := f.origin + (up * sin(a) + nr.cross(up) * cos(a)) * r
				sink = maxf(sink, (q - _nearest(h, q)).dot(nr))
			var base := f.origin - nr * ((sink + 0.02) * float(d.p("emblem_sink")))
			var em := "emblem#%d" % d.joints.filter(func(j): return str(j[1]).begins_with("emblem#")).size()   # (each emblem a part of its own)
			d.use(em)
			d.joint("hull", em, f.origin, nr, up)
			d.core.cyl(base, f.origin + nr * (lift - 0.01) * rh, rim_r, rim_r, rim, int(d.p("rim_sides", 28)))
			d.core.disc(f.origin + nr * lift, nr, up, r, EmpireKit.ROUNDEL, int(d.p("emblem_sides", 32)))
	d.use(was)


## The skin's point nearest `p` (roughly: at its z, toward it from the section's middle).
static func _nearest(h: Hull, p: Vector3) -> Vector3:
	var s := h.sec(p.z)
	var a := atan2(p.x, p.y - float(s["mid"]))
	return Hull.at(s, fposmod(a / TAU, 1.0))


## A vent: a dark grille on the skin, steel louvres across it. `w` along the ship, `ht` round it (m).
static func vent(d: Design, h: Hull, z: float, t: float, w: float, ht: float, mirror := true) -> void:
	w *= float(d.p("vent_size"))
	ht *= float(d.p("vent_size"))
	for tt in ([t, 1.0 - t] if mirror else [t]):
		var f := frame(h, z, tt)
		d.core.box(Vector3(ht, 0.06, w), f, EmpireKit.IRON)
		var n := maxi(int(w / 0.22), 2)
		for i in n:
			var g := f.translated_local(Vector3(0, 0.04, (i + 0.5) / n * w - w * 0.5))
			d.core.box(Vector3(ht * 0.9, 0.05, 0.05), g * Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3.ZERO), EmpireKit.STEEL)


## A manoeuvring thruster: a block on the skin, its small nozzles each firing one way - up or down (lifting or sinking
## the ship: the block's on its upper or lower half), out to its side (pushing it the other way), and fore and aft
## along the skin. Each nozzle that pushes it up, down or sideways is noted in the layout ("rcs": [where its mouth is,
## the way it fires (its exhaust's), its size]...) - ship_thrusters.gd lights them as the ship lifts, sinks, slides
## or turns.
static func rcs(d: Design, h: Hull, z: float, t: float, s := 0.35, mirror := true) -> void:
	s *= float(d.p("thruster_size"))
	if not d.lay.has("rcs"):
		d.lay["rcs"] = []
	for tt in ([t, 1.0 - t] if mirror else [t]):
		var f := frame(h, z, tt)
		d.core.box(Vector3(s, s * 0.5, s * 1.2), f.translated_local(Vector3(0, s * 0.2, 0)), EmpireKit.STEEL)
		for dir: Vector3 in [Vector3(0, 0.5, 1), Vector3(0, 0.5, -1)]:   # (fore and aft, along the skin)
			var a := f * Vector3(0, s * 0.3, dir.z * s * 0.45)
			var b := f * Vector3(0, s * 0.55, dir.z * s * 0.9)
			d.core.cyl(a, b, s * 0.1, s * 0.17, EmpireKit.IRON, 8)
		var nr := f.basis.y
		var c := f * Vector3(0, s * 0.35, 0)
		for w: Vector3 in [Vector3(0, signf(nr.y) if absf(nr.y) > 0.2 else 0.0, 0), Vector3(signf(nr.x) if absf(nr.x) > 0.2 else 0.0, 0, 0)]:
			if w == Vector3.ZERO:
				continue
			var a := c + w * s * 0.2
			var b := c + w * s * 0.62
			d.core.cyl(a, b, s * 0.12, s * 0.2, EmpireKit.IRON, 8)
			d.core.cyl(b - w * s * 0.06, b - w * s * 0.01, s * 0.1, s * 0.1, EmpireKit.STEEL, 8)   # (its throat: dark till it fires)
			(d.lay["rcs"] as Array).append([b, w, s * 0.2])


## A hatch on the skin: a raised panel, hinges, a handle - `w` along, `ht` round.
static func hatch(d: Design, h: Hull, z: float, t: float, w: float, ht: float, zone := EmpireKit.STEEL, mirror := true) -> void:
	for tt in ([t, 1.0 - t] if mirror else [t]):
		var f := frame(h, z, tt)
		d.core.box(Vector3(ht, 0.05, w), f, zone)
		d.core.box(Vector3(ht * 0.12, 0.09, w * 0.6), f.translated_local(Vector3(ht * 0.3, 0.0, 0)), EmpireKit.IRON)
		for sz in [-1.0, 1.0]:
			d.core.box(Vector3(ht * 0.16, 0.08, 0.1), f.translated_local(Vector3(-ht * 0.5, 0.0, sz * w * 0.3)), EmpireKit.IRON)


# --- Wings, fins, scythes ---------------------------------------------------------------------------

## A blade along `path` - [[its middle, its half chord (a vector across it), its thickness]...]: a lens in
## section (a flat top and bottom between bevelled edges), smooth along its length. `zone` its faces,
## `edge` its bevels. `inlay`: [zone, from, to (along the path, 0..1), in (of the half chord), lift] - a
## panel set on its top and bottom.
static func blade(m: EmpireKit.Mesher, path: Array, zone: int, edge: int, inlay := [], flat := 0.55) -> void:
	var n := path.size()
	if n < 2:
		return
	if m.has_method("ec_blade") and not m.get_meta("ec_raw", false):   # (a spline cage's recorder: the sections it needs)
		m.call("ec_blade", path, zone, edge, inlay, flat)
		return
	_grp(m)
	var rings: Array = []
	var ups: Array = []
	for i in n:
		var c: Vector3 = path[i][0]
		var hc: Vector3 = path[i][1]
		var along: Vector3 = (path[mini(i + 1, n - 1)][0] as Vector3) - (path[maxi(i - 1, 0)][0] as Vector3)
		var up := hc.cross(along).normalized()
		if up.y < 0.0:
			up = -up
		ups.append(up)
		var t: float = float(path[i][2]) * 0.5
		rings.append([c - hc, c - hc * flat + up * t, c + hc * flat + up * t, c + hc, c + hc * flat - up * t, c - hc * flat - up * t])
	var zones := [edge, zone, edge, edge, zone, edge]
	for i in n - 1:
		for f in 6:
			var g := (f + 1) % 6
			var a: Vector3 = rings[i][f]
			var b: Vector3 = rings[i][g]
			var c2: Vector3 = rings[i + 1][g]
			var e2: Vector3 = rings[i + 1][f]
			var mid0: Vector3 = path[i][0]
			var mid1: Vector3 = path[i + 1][0]
			var n0 := _face_n(a, b, rings[mini(i + 1, n - 1)][f], rings[maxi(i - 1, 0)][f], mid0)
			var n1 := _face_n(e2, c2, rings[mini(i + 2, n - 1)][f], rings[i][f], mid1)
			m.quad_n(a, b, c2, e2, n0, n0, n1, n1, zones[f])
	for e in [0, n - 1]:   # (its ends closed)
		var c: Vector3 = path[e][0]
		var out: Vector3 = ((path[e][0] as Vector3) - (path[1 if e == 0 else n - 2][0] as Vector3)).normalized()
		if m.has_method("ec_cap"):   # (a cage: the end's ring grid-filled)
			m.call("ec_cap", rings[e], edge, out)
			continue
		for f in 6:
			m.tri(c, rings[e][f], rings[e][(f + 1) % 6], edge, c - out)
	if inlay.size() >= 3:
		var iz: int = inlay[0]
		var s0: float = inlay[1]
		var s1: float = inlay[2]
		var w: float = inlay[3] if inlay.size() > 3 else 0.4
		var lift: float = inlay[4] if inlay.size() > 4 else 0.02
		for i in n - 1:
			var f0 := float(i) / (n - 1)
			var f1 := float(i + 1) / (n - 1)
			if f1 <= s0 or f0 >= s1:
				continue
			for sgn in [1.0, -1.0]:
				_grp(m)
				var q: Array = []
				for k in [i, i + 1]:
					var c: Vector3 = path[k][0]
					var hc: Vector3 = path[k][1]
					var off: Vector3 = (ups[k] as Vector3) * (float(path[k][2]) * 0.5 + lift) * sgn
					q.append([c - hc * w + off, c + hc * w + off])
				var nr: Vector3 = (ups[i] as Vector3) * sgn
				m.quad_n(q[0][0], q[0][1], q[1][1], q[1][0], nr, nr, nr, nr, iz)


static func _face_n(a: Vector3, b: Vector3, next: Vector3, prev: Vector3, mid: Vector3) -> Vector3:
	var nr := (b - a).cross(next - prev)
	if nr.length_squared() < 1e-12:
		nr = ((a + b) * 0.5 - mid)
	nr = nr.normalized()
	if nr.dot((a + b) * 0.5 - mid) < 0.0:
		nr = -nr
	return nr


## A wing's path from its root's leading and trailing ends to its tip's: `n` stations, its thickness from
## t0 (root) to t1.
static func wing(root_le: Vector3, root_te: Vector3, tip_le: Vector3, tip_te: Vector3, t0: float, t1: float, n := 5) -> Array:
	var out: Array = []
	for i in n + 1:
		var f := float(i) / n
		var le := root_le.lerp(tip_le, f)
		var te := root_te.lerp(tip_te, f)
		out.append([(le + te) * 0.5, (te - le) * 0.5, lerpf(t0, t1, f)])
	return out


## A scythe's path: along an arc round `c` (in the plane of `ax`, `az`: its x and z; radius r, from angle a0
## to a1), `w` wide at its root tapering to a point (`sym`: widest in the middle - a crescent, an axe's blade),
## `t` thick at its widest.
static func arc(c: Vector3, r: float, a0: float, a1: float, w: float, t: float, n := 12, pw := 0.8, sym := false, ax := Vector3.RIGHT, az := Vector3.BACK) -> Array:
	var out: Array = []
	for i in n + 1:
		var s := float(i) / n
		var a := lerpf(a0, a1, s)
		var k := pow(sin(PI * s), pw) if sym else pow(1.0 - s, pw)
		k = maxf(k, 0.04)
		var dir := ax * cos(a) + az * sin(a)
		out.append([c + dir * r, dir * (w * 0.5 * k), t * maxf(k, 0.2)])
	return out


## A path mirrored to the other side of the ship.
static func mirrored(path: Array) -> Array:
	var out: Array = []
	for p in path:
		var c: Vector3 = p[0]
		var hc: Vector3 = p[1]
		out.append([Vector3(-c.x, c.y, c.z), Vector3(-hc.x, hc.y, hc.z), p[2]])
	return out


## A path moved by `xf`.
static func moved(path: Array, xf: Transform3D) -> Array:
	var out: Array = []
	for p in path:
		out.append([xf * (p[0] as Vector3), xf.basis * (p[1] as Vector3), p[2]])
	return out


# --- Engines ----------------------------------------------------------------------------------------

## A lathe round the z axis through (x, y), smooth round it: profile [[z, r, zone], ...] (its faces out on
## the profile's right, going on in z); `tone`: its lamps' colour.
static func lathe(m: EmpireKit.Mesher, x: float, y: float, prof: Array, seg := 20, tone := 0.0) -> void:
	m.tone = tone
	_grp(m)
	if m.has_method("ec_lathe"):   # (a spline cage's recorder: the sections it needs, rings of arcs - ship_cage.gd)
		m.call("ec_lathe", x, y, prof, seg)
		m.tone = 0.0
		return
	var ec_on := m.has_method("ec_cap")
	for k in prof.size() - 1:
		var p0: Array = prof[k]
		var p1: Array = prof[k + 1]
		if ec_on and ((k == 0 and float(p0[1]) < 1e-6) or (k == prof.size() - 2 and float(p1[1]) < 1e-6)):
			# (a cage: the pole's fan a grid filling its ring - flat, or drawn out to it (a cone, a spike))
			var rim: Array = p1 if k == 0 else p0
			var pole: Array = p0 if k == 0 else p1
			if float(rim[1]) < 1e-6:
				continue
			var ring: Array = []
			for i in seg:
				var a0 := TAU * i / seg
				ring.append(Vector3(x, y, rim[0]) + Vector3(cos(a0), sin(a0), 0) * float(rim[1]))
			var out := Vector3(0, 0, -1.0 if k == 0 else 1.0)
			if float(pole[0]) - float(rim[0]) != 0.0:
				out = Vector3(0, 0, signf(float(pole[0]) - float(rim[0])))
			var apex: Variant = Vector3(x, y, pole[0]) if absf(float(pole[0]) - float(rim[0])) > 1e-5 else null
			m.call("ec_cap", ring, int(p1[2]), out, apex)
			continue
		var dz := float(p1[0]) - float(p0[0])
		var dr := float(p1[1]) - float(p0[1])
		if absf(dz) < 1e-6 and absf(dr) < 1e-6:
			continue
		var c0 := Vector3(x, y, p0[0])
		var c1 := Vector3(x, y, p1[0])
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := Vector3(cos(a0), sin(a0), 0)
			var d1 := Vector3(cos(a1), sin(a1), 0)
			var n0 := (d0 * dz + Vector3(0, 0, -dr)).normalized()
			var n1 := (d1 * dz + Vector3(0, 0, -dr)).normalized()
			m.quad_n(c0 + d0 * p0[1], c0 + d1 * p0[1], c1 + d1 * p1[1], c1 + d0 * p1[1], n0, n1, n1, n0, int(p1[2]))
	m.tone = 0.0


## An engine: its axis through (x, y), from z0 (its intake) to z1 (its nozzle's rim), radius r. A spike in
## the intake, the cowl in `zone` with a band of `band`, a hoop, radiator fins aft, the nozzle's petals,
## the throat lit. Noted in the design's layout (its glow's place). `opts`: "fins" (how many), "pipes".
static func nacelle(d: Design, x: float, y: float, z0: float, z1: float, r: float, zone: int, band := EmpireKit.ACCENT, opts := {}) -> void:
	var was := d.cur
	var m := d.core
	r *= float(d.p("engine_size"))
	if float(d.p("engine_length")) != 1.0:   # (longer or shorter forward of its nozzle)
		z0 = z1 - (z1 - z0) * float(d.p("engine_length"))
	x *= 1.0 + float(d.p("engine_spread", 0.0))
	x += signf(x) * float(d.p("mirror_gap", 0.0)) * d.S
	y += float(d.p("engine_lift", 0.0)) * d.S
	z0 += float(d.p("engine_shift", 0.0)) * d.S
	z1 += float(d.p("engine_shift", 0.0)) * d.S
	var L := z1 - z0
	var eid := "engines#%d" % (d.lay["engines"] as Array).size()   # (each engine a part of its own: joined at its front)
	d.use(eid)
	d.joint("hull", eid, Vector3(x, y, z0), Vector3.BACK, Vector3.UP)
	m = d.core
	var ik := float(d.p("intake_size"))
	var cb := float(d.p("cowl_bulge"))
	var hk := 1.0 + 0.1 * float(d.p("hoop_size"))
	var nf := float(d.p("nozzle_flare"))
	var hoop := int(opts.get("hoop", EmpireKit.GOLD))
	var prof: Array = [[z0 + L * 0.16, 0.0, EmpireKit.IRON], [z0 + L * 0.16, r * 0.66 * ik, EmpireKit.IRON], [z0 + L * 0.02, r * 0.8 * ik, EmpireKit.IRON],
		[z0, r * 0.88 * ik, EmpireKit.STEEL], [z0 + L * 0.03, r * 0.98, EmpireKit.STEEL], [z0 + L * 0.12, r * 1.04 * cb, zone], [z0 + L * 0.34, r * 1.06 * cb, zone],
		[z0 + L * 0.36, r * 1.06 * cb, band], [z0 + L * 0.5, r * 1.05 * cb, band], [z0 + L * 0.5, r * 1.1 * cb * hk / 1.1, hoop], [z0 + L * 0.54, r * 1.1 * cb * hk / 1.1, hoop],
		[z0 + L * 0.54, r * 1.04 * cb, zone], [z0 + L * 0.74, r * 1.0, zone], [z0 + L * 0.74, r * 1.08, EmpireKit.STEEL], [z0 + L * 0.8, r * 1.08, EmpireKit.STEEL],
		[z0 + L * 0.82, r * 1.0, EmpireKit.IRON], [z1 - L * 0.02, r * 0.9 * nf, EmpireKit.IRON], [z1, r * 0.86 * nf, EmpireKit.IRON], [z1, r * 0.76 * nf, EmpireKit.IRON],
		[z1 - L * 0.14, r * 0.52, EmpireKit.IRON], [z1 - L * 0.15, r * 0.46, EmpireKit.LAMP], [z1 - L * 0.17, r * 0.4, EmpireKit.IRON], [z1 - L * 0.2, 0.0, EmpireKit.IRON]]
	var cased := bool(opts.get("cased", false))   # (in a casing - ship_dress.gd: what it hides not made)
	if cased:
		prof = [[z0 + L * 0.7, 0.0, EmpireKit.IRON], [z0 + L * 0.7, r * 1.0, EmpireKit.IRON]] + prof.slice(12)
	lathe(m, x, y, prof, int(d.p("engine_sides", 20)), EmpireKit.LAMP_BLUE)
	# (the throat: a lit ring round the dark of it - its fire is the game's glow there, by its thrust)
	var th := float(d.p("throat_size"))
	var tp: Array = [[z0 - L * 0.07, 0.0, EmpireKit.STEEL], [z0 + L * 0.04, r * 0.2 * th, EmpireKit.STEEL], [z0 + L * 0.16, r * 0.36 * th, hoop], [z0 + L * 0.16, 0.0, hoop]]
	if not cased:
		lathe(m, x, y, tp, 12)
	# (the nozzle's petals: plates round its rim; the radiator's fins along the cowl)
	var petals := int(d.p("nozzle_petals", 10))
	for i in petals:
		var a := TAU * (i + 0.5) / petals
		_petal(m, Vector3(x, y, z1 - L * 0.08), a, TAU / petals * 0.42, r * 0.98 * nf, L * 0.1 * float(d.p("petal_length")), r * 0.06, float(d.p("petal_angle", 0.12)), EmpireKit.STEEL if i % 2 == 0 else EmpireKit.IRON)
	var fins := (0 if cased else int(opts.get("fins", 6))) + int(d.p("extra_fins", 0))
	for i in fins:
		var a := TAU * (i + 0.5) / fins + 0.3
		var dir := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-sin(a), cos(a), 0)
		var fb := [Vector3(r * 0.05, r * 0.22 * float(d.p("fin_height")), L * 0.16 * float(d.p("fin_length"))), Transform3D(Basis(side, dir, Vector3(0, 0, 1)), Vector3(x, y, z0 + L * 0.64) + dir * r * 1.08)]
		m.box(fb[0], fb[1], EmpireKit.IRON)
	if bool(opts.get("pipes", false)):
		for sy in [-1.0, 1.0]:
			m.cyl(Vector3(x + r * 0.75, y + sy * r * 0.8, z0 + L * 0.2), Vector3(x + r * 0.75, y + sy * r * 0.8, z0 + L * 0.72), r * 0.07, r * 0.07, EmpireKit.STEEL, 6)
			m.cyl(Vector3(x - r * 0.75, y + sy * r * 0.8, z0 + L * 0.2), Vector3(x - r * 0.75, y + sy * r * 0.8, z0 + L * 0.72), r * 0.07, r * 0.07, EmpireKit.STEEL, 6)
	(d.lay["engines"] as Array).append([x, y, z1 - L * 0.1, r])
	d.use(was)


## One of a nozzle's plates: bent round its rim (`half`: rad either side of `a`) and bowed along its length (`hl` either
## way of `c`), `t` thick, splayed out aft by `splay` (rad).
static func _petal(m: EmpireKit.Mesher, c: Vector3, a: float, half: float, r: float, hl: float, t: float, splay: float, zone: int) -> void:
	_grp(m)
	var pt := func(u: float, v: float, up: float) -> Vector3:   # (u -1..1 across, v -1..1 fore to aft)
		var rr := r + v * hl * sin(splay) + (1.0 - v * v) * t * 0.9 + up * t * 0.5
		var w := a + u * half * (1.0 if v < 0.0 else 1.0 - 0.22 * v * v)
		return c + Vector3(cos(w) * rr, sin(w) * rr, v * hl)
	if m.has_method("ec_bent"):   # (a spline cage's recorder: six faces, curved edges - ship_cage.gd)
		m.call("ec_bent", pt, zone, c + Vector3(cos(a), sin(a), 0) * r)
		return
	var nr := func(u: float, v: float, up: float) -> Vector3:
		var w := a + u * half
		return (Vector3(cos(w), sin(w), clampf(v * 2.0 * t * 0.9 / hl - sin(splay), -0.8, 0.8)) * up).normalized()
	var inner := c + Vector3(cos(a), sin(a), 0) * r
	for up: float in [1.0, -1.0]:
		for i in 2:
			for j in 2:
				var u0 := i - 1.0
				var v0 := j - 1.0
				m.quad_n(pt.call(u0, v0, up), pt.call(u0 + 1.0, v0, up), pt.call(u0 + 1.0, v0 + 1.0, up), pt.call(u0, v0 + 1.0, up),
					nr.call(u0, v0, up), nr.call(u0 + 1.0, v0, up), nr.call(u0 + 1.0, v0 + 1.0, up), nr.call(u0, v0 + 1.0, up), zone)
	for e: float in [-1.0, 1.0]:
		for k in 2:
			var q := k - 1.0
			m.quad(pt.call(e, q, 1.0), pt.call(e, q + 1.0, 1.0), pt.call(e, q + 1.0, -1.0), pt.call(e, q, -1.0), zone, inner)
			m.quad(pt.call(q, e, 1.0), pt.call(q + 1.0, e, 1.0), pt.call(q + 1.0, e, -1.0), pt.call(q, e, -1.0), zone, inner)


## A pylon: a short blade from `a` (on the hull) to `b` (an engine, a pod), `chord` long, `t` thick.
static func pylon(m: EmpireKit.Mesher, a: Vector3, b: Vector3, chord: float, t: float, zone: int, edge: int) -> void:
	blade(m, [[a, Vector3(0, 0, chord * 0.5), t], [(a + b) * 0.5, Vector3(0, 0, chord * 0.46), t * 0.9], [b, Vector3(0, 0, chord * 0.42), t * 0.8]], zone, edge)


# --- Fittings ---------------------------------------------------------------------------------------

## A smooth body lofted through `keys` ([[its middle, its half width, its half height (Vector3s), how square its section
## is (2 round, 3 - 4 a rounded box)]...], as close together as the drawing needs: `spline`): curved round and along, its
## ends closed flat (`caps`). `zone`: one, or one a span. (The user, 2026-12-23: never all straight lines and flat faces.)
static func loft(m: EmpireKit.Mesher, keys: Array, zone: Variant, caps := [true, true], seg := 16, g := 0.0) -> void:
	if keys.size() < 2:
		return
	_grp(m)
	if m.has_method("ec_loft") and not m.get_meta("ec_raw", false):   # (a spline cage's recorder: the rings it needs - ship_cage.gd)
		m.call("ec_loft", keys, zone, caps, g)
		return
	var last := keys.size() - 1
	if m.fa:   # (the native code: the same to the last bit - native/src/faces.cpp)
		var zs := PackedInt32Array()
		for i in last:
			zs.append(int(zone[i] if zone is Array else zone))
		m.n += m.fa.loft(keys, zs, bool(caps[0]), bool(caps[1]), seg, g, m.tone)
		return
	var ps: Array = []
	var ns: Array = []
	for k: Array in keys:
		var r: Vector3 = k[1]
		var u: Vector3 = k[2]
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		for j in seg:
			var q := round_at(TAU * j / seg, k[3])
			p.append((k[0] as Vector3) + r * q.x + u * q.y)
			var e := float(k[3]) - 1.0
			n.append(r.normalized() * signf(q.x) * pow(absf(q.x), e) / maxf(r.length(), 1e-4) + u.normalized() * signf(q.y) * pow(absf(q.y), e) / maxf(u.length(), 1e-4))
		ps.append(p)
		ns.append(n)
	var ring := last > 3 and (keys[0][0] as Vector3).is_equal_approx(keys[last][0])   # (closed on itself - a station's ring: smooth over its join)
	for i in last + 1:
		for j in seg:
			var al: Vector3 = ((ps[1 if ring and i == last else mini(i + 1, last)][j] as Vector3) - ps[last - 1 if ring and i == 0 else maxi(i - 1, 0)][j]).normalized()
			var n: Vector3 = ns[i][j]
			ns[i][j] = (n - al * n.dot(al)).normalized()
	for i in last:
		var zn: int = zone[i] if zone is Array else zone
		for j in seg:
			var o := (j + 1) % seg
			m.quad_n(ps[i][j], ps[i][o], ps[i + 1][o], ps[i + 1][j], ns[i][j], ns[i][o], ns[i + 1][o], ns[i + 1][j], zn, g)
	for e in 2:
		if not caps[e]:
			continue
		var i := 0 if e == 0 else last
		var c: Vector3 = keys[i][0]
		var zn: int = zone[mini(i, last - 1)] if zone is Array else zone
		for j in range(1, seg - 1):
			m.tri(ps[i][0], ps[i][j], ps[i][j + 1], zn, keys[1 if e == 0 else last - 1][0] + (keys[1 if e == 0 else last - 1][0] - c) * 0.01)


## Where a section `sq` square (2 an ellipse) is at angle `t` round it (unit).
static func round_at(t: float, sq: float) -> Vector2:
	var c := cos(t)
	var s := sin(t)
	return Vector2(signf(c) * pow(absf(c), 2.0 / sq) if absf(c) > 1e-6 else 0.0, signf(s) * pow(absf(s), 2.0 / sq) if absf(s) > 1e-6 else 0.0)


## A loft's keys smoothed: `sub` spans between each two of `keys`, on the curve through them.
static func spline(keys: Array, sub := 3) -> Array:
	var out: Array = []
	var last := keys.size() - 1
	for i in last:
		var a: Array = keys[maxi(i - 1, 0)]
		var b: Array = keys[i]
		var c: Array = keys[i + 1]
		var e: Array = keys[mini(i + 2, last)]
		for s in sub:
			var f := float(s) / sub
			out.append([(b[0] as Vector3).cubic_interpolate(c[0], a[0], e[0], f), (b[1] as Vector3).cubic_interpolate(c[1], a[1], e[1], f),
				(b[2] as Vector3).cubic_interpolate(c[2], a[2], e[2], f), lerpf(b[3], c[3], f)])
	out.append(keys[last])
	return out


## A pillow of a body (`size` full, its long way z) at `at`: its section `sq` square, its sides swelling by `belly`, its
## ends rounded off over `ends` of its length - a cargo pod, a hall, a bumper where a box would stand.
static func pillow(m: EmpireKit.Mesher, size: Vector3, at: Vector3, zone: Variant, sq := 3.4, belly := 0.06, ends := 0.12, seg := 12, bas := Basis.IDENTITY) -> void:
	var h := size * 0.5
	var keys: Array = []
	for q: Array in [[-1.0, 1.0 - ends * 1.7], [-1.0 + ends * 0.7, 1.0 - ends * 0.35], [-1.0 + ends * 2.0, 1.0], [0.0, 1.0 + belly], [1.0 - ends * 2.0, 1.0], [1.0 - ends * 0.7, 1.0 - ends * 0.35], [1.0, 1.0 - ends * 1.7]]:
		var g := float(q[1]) / (1.0 + belly)
		keys.append([at + bas * Vector3(0, 0, float(q[0]) * h.z), bas * Vector3(h.x * g, 0, 0), bas * Vector3(0, h.y * g, 0), sq])
	loft(m, keys, zone, [true, true], seg)


## A blade's path (`wing`, `arc`) curved: bowed out along its leading edge and hollowed behind (`sweep`: a share of its
## chord), its tip rounded in, rising (`rise`: of its reach, more toward its tip) - a fin, not a plank.
static func bowed(path: Array, sweep := 0.2, rise := 0.0, tip := 0.45, n := 8) -> Array:
	var last := path.size() - 1
	var out: Array = []
	var a: Vector3 = path[0][0]
	var b: Vector3 = path[last][0]
	var hc: Vector3 = path[0][1]
	var up := (b - a).cross(hc).normalized()
	if up.y < 0.0 or absf(up.y) < 0.05 and up.x * a.x < 0.0:
		up = -up
	for i in n + 1:
		var f := float(i) / n
		var x := f * last
		var j := mini(int(x), last - 1)
		var c := (path[j][0] as Vector3).lerp(path[j + 1][0], x - j)
		var h := (path[j][1] as Vector3).lerp(path[j + 1][1], x - j)
		var bow := sin(PI * minf(f * 1.1, 1.0)) * sweep
		c -= hc * bow
		c += h * (1.0 - tip) * pow(f, 5.0) * 0.6
		h *= 1.0 - tip * pow(f, 5.0)
		out.append([c + up * rise * (b - a).length() * f * f, h, lerpf(path[j][2], path[j + 1][2], x - j)])
	return out


## A dome (a sensor's blister, a turret's cap): half a ball of radius r on `at`, standing along `up`.
static func dome(m: EmpireKit.Mesher, at: Vector3, r: float, zone: int, up := Vector3.UP, squash := 1.0, seg := 14) -> void:
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var fwd := up.cross(side)
	_grp(m)
	if m.has_method("ec_dome"):   # (a spline cage's recorder: two rings and a crown of arcs - ship_cage.gd)
		m.call("ec_dome", at, r, zone, up, squash)
		_grp(m)
		return
	var rings := 5
	for a in rings:
		var p0 := PI * 0.5 * a / rings
		var p1 := PI * 0.5 * (a + 1) / rings
		for i in seg:
			var q: Array = []
			for c in [[p0, i], [p0, i + 1], [p1, i + 1], [p1, i]]:
				var ang := TAU * float(c[1]) / seg
				var dir: Vector3 = (side * cos(ang) + fwd * sin(ang)) * cos(c[0]) + up * sin(c[0]) * squash
				q.append([at + dir * r, dir.normalized()])
			m.quad_n(q[0][0], q[1][0], q[2][0], q[3][0], q[0][1], q[1][1], q[2][1], q[3][1], zone)


## A mast: an antenna from `at` along `dir`, `len` long, a lamp at its tip (`tone`, flashing if `flash`).
static func mast(m: EmpireKit.Mesher, at: Vector3, dir: Vector3, len: float, r := 0.05, tone := EmpireKit.LAMP_RED, flash := 0.0) -> void:
	var tip := at + dir.normalized() * len
	m.cyl(at, at + dir.normalized() * len * 0.5, r, r * 0.6, EmpireKit.STEEL, 6)
	m.cyl(at + dir.normalized() * len * 0.5, tip, r * 0.6, r * 0.25, EmpireKit.STEEL, 6)
	lamp(m, tip, r * 1.6, tone, flash)


## A small light: a lit block at `at`.
static func lamp(m: EmpireKit.Mesher, at: Vector3, s: float, tone := 0.0, flash := 0.0) -> void:
	m.tone = tone
	_box_col(m, Vector3.ONE * s * 2.0, Transform3D(Basis.IDENTITY, at), m._c(EmpireKit.LAMP, flash))
	m.tone = 0.0


## A gun: a housing at `at`, its barrel forward (-z), `len` long.
static func gun(m: EmpireKit.Mesher, at: Vector3, len: float, r: float, zone := EmpireKit.IRON) -> void:
	m.boxat(Vector3(r * 5.0, r * 4.0, len * 0.42), at, zone)
	m.boxat(Vector3(r * 3.4, r * 2.6, len * 0.16), at + Vector3(0, 0, -len * 0.26), EmpireKit.STEEL)
	m.cyl(at + Vector3(0, 0, -len * 0.2), at + Vector3(0, 0, -len), r, r * 0.8, EmpireKit.STEEL, 8)
	m.cyl(at + Vector3(0, 0, -len * 0.9), at + Vector3(0, 0, -len * 1.02), r * 1.5, r * 1.5, EmpireKit.IRON, 8)
	for k in 3:
		m.cyl(at + Vector3(0, 0, -len * (0.34 + k * 0.14)), at + Vector3(0, 0, -len * (0.37 + k * 0.14)), r * 1.35, r * 1.35, EmpireKit.IRON, 8)


## A radar: a dish on a post at `at`, turning (a part of its own).
static func radar(d: Design, at: Vector3, r: float) -> void:
	d.core.cyl(at, at + Vector3(0, r * 0.9, 0), r * 0.16, r * 0.12, EmpireKit.STEEL, 8)
	var p := d.part("Radar", Transform3D(Basis.IDENTITY, at + Vector3(0, r * 0.9, 0)), [["time", 0.0, 1.0, "spin", Vector3(0, 0.9, 0)]])
	var m: EmpireKit.Mesher = p["skin"]
	m.box(Vector3(r * 2.0, r * 0.9, r * 0.12), Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, r * 0.5, 0)), EmpireKit.STEEL)
	m.box(Vector3(r * 1.8, r * 0.7, r * 0.05), Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, r * 0.5, -r * 0.08)), EmpireKit.IRON)
	m.cyl(Vector3(0, r * 0.5, -r * 0.1), Vector3(0, r * 0.62, -r * 0.6), r * 0.05, r * 0.03, EmpireKit.STEEL, 6)


## Cargo: containers racked along a flank - rows of them `n` long, `rows` high, each cw x ch x cl (m), from
## `at` (the first one's inner lower fore corner) on side `sx`; zones by turns, a band and a lamp each.
static func containers(m: EmpireKit.Mesher, at: Vector3, sx: float, n: int, rows: int, size: Vector3, zones: Array) -> void:
	for i in n:
		for r in rows:
			var c := at + Vector3(sx * size.x * 0.5, size.y * (r + 0.5), size.z * (i + 0.5) * 1.06)
			var zn: int = zones[(i + r * 2) % zones.size()]
			var keys: Array = []   # (one body, its straps painted round it: cleared off a hatch's way whole)
			for q: Array in [[-1.0, 0.76], [-0.92, 0.88], [-0.68, 0.96], [-0.52, 0.98], [0.0, 1.0], [0.52, 0.98], [0.68, 0.96], [0.92, 0.88], [1.0, 0.76]]:
				keys.append([c + Vector3(0, 0, float(q[0]) * size.z * 0.5), Vector3(size.x * 0.5 * float(q[1]), 0, 0), Vector3(0, size.y * 0.48 * float(q[1]), 0), 3.6])
			loft(m, keys, [zn, zn, EmpireKit.STEEL, zn, zn, EmpireKit.STEEL, zn, zn], [true, true], 12)
		# (the rack's post between them)
		m.boxat(Vector3(size.x * 0.2, size.y * rows + 0.2, 0.12), at + Vector3(sx * size.x * 0.5, size.y * rows * 0.5, size.z * (i + 1) * 1.06 - size.z * 0.03), EmpireKit.IRON)


# --- Landing gear, the boarding ramp ----------------------------------------------------------------

## A landing leg at `at` (its hinge's place on the belly: x, z - its height taken from the hull): it folds
## up `fwd` (-1 forward, 1 aft) into its bay, its door on it; down, it stands on the ground (the design's
## `lay.ground`). `r`: its strut's radius.
static func leg(d: Design, h: Hull, x: float, z: float, r: float, fwd := -1.0) -> void:
	r *= float(d.p("leg_size"))
	var ground: float = d.lay["ground"]
	# (the belly at its own x: the skin's height where its half width is |x|)
	var s := h.sec(z)
	var by := float(s["bot"])
	if absf(x) > 0.01:
		var lo: float = s["bot"]
		var hi: float = s["mid"]
		for k in 14:
			var my := (lo + hi) * 0.5
			if h.hw_at(z, my) < absf(x):
				lo = my
			else:
				hi = my
		by = hi
	var off := r * 1.7
	var hinge := Vector3(x, by + off, z)
	var length := hinge.y - ground
	var stow := PI * 0.5 * (1.0 if fwd < 0.0 else -1.0)
	var at := Transform3D(Basis(Vector3.RIGHT, stow), hinge)
	var p := d.part("Leg%d" % (d.lay["legs"] as Array).size(), at, [["gear", 0.3, 1.0, "rot", Vector3(-stow, 0, 0)]])
	var m: EmpireKit.Mesher = p["m"]
	var pad := r * 0.7
	var foot_r := r * 3.4
	# (the strut: a sleeve, the bright piston out of it, a collar; the brace; the foot - a pad on a ball)
	m.cyl(Vector3.ZERO, Vector3(0, -length * 0.55, 0), r * 1.25, r * 1.15, EmpireKit.STEEL, 10)
	m.cyl(Vector3(0, -length * 0.55, 0), Vector3(0, -length * 0.6, 0), r * 1.45, r * 1.45, EmpireKit.IRON, 10)
	m.cyl(Vector3(0, -length * 0.6, 0), Vector3(0, -length + pad, 0), r * 0.75, r * 0.75, EmpireKit.STEEL, 10)
	m.cyl(Vector3(0, -length * 0.5, -fwd * r * 0.4), Vector3(0, -r * 0.5, -fwd * length * 0.42), r * 0.45, r * 0.45, EmpireKit.IRON, 6)
	m.cyl(Vector3(0, -length * 0.56, fwd * r * 0.9), Vector3(0, -length * 0.82, fwd * r * 0.9), r * 0.3, r * 0.3, EmpireKit.IRON, 6)
	dome(m, Vector3(0, -length + pad, 0), r * 1.3, EmpireKit.IRON, Vector3.UP, 0.8, 8)
	m.cyl(Vector3(0, -length, 0), Vector3(0, -length + pad, 0), foot_r, foot_r * 0.8, EmpireKit.IRON, 12)
	m.cyl(Vector3(0, -length + pad, 0), Vector3(0, -length + pad * 1.25, 0), foot_r * 0.62, foot_r * 0.5, EmpireKit.STEEL, 12)
	lamp(m, Vector3(0, -length * 0.57, -fwd * r * 1.5), r * 0.35, EmpireKit.LAMP_WHITE)
	# (its door: on the strut - flush with the belly when it's up)
	var bay_w := r * 5.0 * float(d.p("bay_size"))
	var sk: EmpireKit.Mesher = p["skin"]
	var plate_z := -fwd * off
	var top := length * 0.01   # (its top end under the hinge - down by a cargo hatch's sill, its frame, when it stands under one)
	if d.lay.has("hatch") and x > 0.0:
		var hc: Dictionary = d.lay["hatch"]
		var m2 := HATCH_FRAME_W + 0.1
		if z + plate_z > float(hc["z0"]) - m2 and z + plate_z < float(hc["z1"]) + m2:
			top = clampf(hinge.y - (float(hc["y0"]) - m2), top, length * 0.5)
	sk.boxat(Vector3(bay_w, length * 0.99 - top, r * 0.3), Vector3(0, -(top + length * 0.99) * 0.5, plate_z), EmpireKit.MAIN)
	sk.boxat(Vector3(bay_w * 0.9, length * 0.1, r * 0.36), Vector3(0, -length * 0.5, plate_z), EmpireKit.IRON)
	# (the bay: dark, a rim round it - on the belly)
	d.core.boxat(Vector3(bay_w + r * 1.2 * float(d.p("bay_size")), r * 0.5, length + r * 1.2), Vector3(x, by + r * 0.1, z + fwd * length * 0.5), EmpireKit.IRON)
	(d.lay["legs"] as Array).append([Vector3(x, ground, z), foot_r])


## The stern's door and boarding ramp: a doorway `dw` half wide and `dh` high in the transom at `z`, its
## sill at `sill` - the door hinged at the sill, let down to the ground (the design's `lay.ground`); too
## short to reach at a walkable slope, a second section slides out of it; two rams push it. `stair`: a
## narrow boarding stair - treads up it (a small ship's). Its frame, lamps and warning light on the body.
static func ramp(d: Design, z: float, sill: float, dw: float, dh: float, stair := false) -> void:
	var ground: float = d.lay["ground"]
	var drop := maxf(sill - ground, 0.3)
	var length := maxf(dh, drop / sin(RAMP_SLOPE))
	var ang := asin(clampf(drop / length, 0.0, 1.0))
	var th := 0.24
	var m := d.core
	# The frame round the doorway: posts, a lintel, a hazard sill, lamps up the posts, a beacon over it.
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.22, dh + 0.3, 0.3), Vector3(sx * (dw + 0.11), sill + dh * 0.5 + 0.05, z + 0.06), EmpireKit.STEEL)
		m.tone = EmpireKit.LAMP_WHITE
		m.boxat(Vector3(0.06, dh * 0.8, 0.06), Vector3(sx * (dw + 0.11), sill + dh * 0.5, z + 0.22), EmpireKit.LAMP)
		m.tone = 0.0
	m.boxat(Vector3(dw * 2.0 + 0.44, 0.24, 0.34), Vector3(0, sill + dh + 0.12, z + 0.08), EmpireKit.STEEL)
	m.boxat(Vector3(dw * 2.0 + 0.44, 0.1, 0.3), Vector3(0, sill - 0.05, z + 0.06), EmpireKit.HAZARD)
	lamp(m, Vector3(0, sill + dh + 0.3, z + 0.2), 0.09, EmpireKit.LAMP_RED, 0.5)
	# The door: shut it stands in the doorway (its outside the hull's paint); down, the ramp's first part.
	var door := d.part("Door", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, sill, z)), [["ramp", 0.0, 0.62, "rot", Vector3(PI * 0.5 + ang, 0, 0)]])
	var di := d.parts.size() - 1
	var sk: EmpireKit.Mesher = door["skin"]
	sk.box(Vector3(dw * 2.0 - 0.04, th, dh), Transform3D(Basis.IDENTITY, Vector3(0, -th * 0.5, dh * 0.5)), EmpireKit.STEEL)
	sk.panel(Vector3(0, -th - 0.01, dh * 0.5), Vector3(dw - 0.08, 0, 0), Vector3(0, 0, dh * 0.5 - 0.08), EmpireKit.MAIN, Vector3.DOWN)
	sk.panel(Vector3(0, -th - 0.02, dh * 0.66), Vector3(dw - 0.08, 0, 0), Vector3(0, 0, dh * 0.1), EmpireKit.ACCENT, Vector3.DOWN)
	for zz in [0.3, dh - 0.3]:
		sk.box(Vector3(dw * 2.0 - 0.3, 0.07, 0.14), Transform3D(Basis.IDENTITY, Vector3(0, -th - 0.035, zz)), EmpireKit.IRON)
	sk.box(Vector3(0.5, 0.08, 0.2), Transform3D(Basis.IDENTITY, Vector3(0, -th - 0.04, dh * 0.4)), EmpireKit.IRON)   # (its handle)
	_deck(door["m"], dw - 0.02, dh, stair)
	var ext := length - dh
	if ext > 0.05:
		ext += 0.3
		var plank := d.part("Ramp", Transform3D(Basis.IDENTITY, Vector3(0, -0.04, dh - ext + 0.04)), [["ramp", 0.62, 1.0, "slide", Vector3(0, 0, length - dh + 0.0)]], di)
		var pm: EmpireKit.Mesher = plank["m"]
		pm.box(Vector3((dw - 0.14) * 2.0, 0.14, ext), Transform3D(Basis.IDENTITY, Vector3(0, -0.07, ext * 0.5)), EmpireKit.STEEL)
		_deck(pm, dw - 0.16, ext, stair)
	for sx in [-1.0, 1.0]:   # (the rams: from the frame's posts to the door's sides)
		var ram := d.part("Ram", Transform3D.IDENTITY, [["ramp", 0.0, 1.0, "ram", [Vector3(sx * (dw - 0.12), sill + dh * 0.8, z - 0.35), di, Vector3(sx * (dw - 0.12), 0.03, dh * 0.5)]]])
		(ram["m"] as EmpireKit.Mesher).cyl(Vector3(0, -0.5, 0), Vector3(0, 0.0, 0), 0.07, 0.07, EmpireKit.IRON, 8)
		(ram["m"] as EmpireKit.Mesher).cyl(Vector3(0, 0.0, 0), Vector3(0, 0.5, 0), 0.045, 0.045, EmpireKit.STEEL, 8)
	d.lay["door"] = {"z": z, "sill": sill, "hw": dw, "h": dh, "len": length, "ang": ang, "foot": Vector3(0, ground, z + length * cos(ang)), "stair": stair}


## A ramp's deck (its walked face, y up, along +z from 0 to l): hazard edges, lamps along them, treads -
## or steps (a boarding stair).
static func _deck(m: EmpireKit.Mesher, hw: float, l: float, stair: bool) -> void:
	for sx in [-1.0, 1.0]:
		m.box(Vector3(0.16, 0.03, l - 0.1), Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.1), 0.015, l * 0.5)), EmpireKit.HAZARD)
		m.tone = EmpireKit.LAMP_WHITE
		m.box(Vector3(0.05, 0.05, l - 0.3), Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.22), 0.025, l * 0.5)), EmpireKit.LAMP)
		m.tone = 0.0
		if stair:   # (a kerb each side: something under the hand)
			m.box(Vector3(0.06, 0.12, l - 0.1), Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.03), 0.06, l * 0.5)), EmpireKit.STEEL)
	var pitch := 0.32 if stair else 0.45
	for k in int(l / pitch):
		m.box(Vector3(hw * 2.0 - 0.5, 0.05 if stair else 0.03, 0.1 if stair else 0.06), Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0.2 + k * pitch)), EmpireKit.IRON)


# --- A design's meshes ------------------------------------------------------------------------------

## A part's frame at `state` ({gear, ramp, time}: 0 up / shut .. 1 down) in its parent's space (the ship's,
## if it has none) - a ram's: `frames` (the parts' frames so far, in the ship's space) tells where its
## other end is.
static func pose(p: Dictionary, state: Dictionary, frames: Array) -> Transform3D:
	var xf: Transform3D = p["at"]
	for mv: Array in p["moves"]:
		var k := float(state.get(mv[0], 0.0))
		if state.has("by"):   # (a control of its own for some parts - ControlRig: the wings' fold apart from the legs')
			var by: Dictionary = (state["by"] as Dictionary).get(mv[0], {})
			for pre: String in by:
				if str(p["name"]).begins_with(pre):
					k = float(by[pre])
		var f := clampf((k - float(mv[1])) / maxf(float(mv[2]) - float(mv[1]), 1e-4), 0.0, 1.0)
		f = f * f * (3.0 - 2.0 * f)
		match str(mv[3]):
			"rot":
				var v: Vector3 = mv[4]
				if v.length() > 1e-6:
					xf = xf * Transform3D(Basis(v.normalized(), v.length() * f), Vector3.ZERO)
			"slide":
				xf = xf.translated_local((mv[4] as Vector3) * f)
			"spin":
				var v: Vector3 = mv[4]
				xf = xf * Transform3D(Basis(v.normalized(), v.length() * k), Vector3.ZERO)
			"ram":
				var a: Vector3 = mv[4][0]
				var b: Vector3 = (frames[int(mv[4][1])] as Transform3D) * (mv[4][2] as Vector3)
				var dir := b - a
				var len := maxf(dir.length(), 0.05)
				var y := dir / len
				var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
				xf = Transform3D(Basis(x, y * len, x.cross(y)), (a + b) * 0.5)
	return xf


## Every part's frame in the ship's space at `state`.
static func frames(parts: Array, state: Dictionary) -> Array:
	var out: Array = []
	for p: Dictionary in parts:
		var xf := pose(p, state, out)
		var par := int(p["parent"])
		out.append((out[par] as Transform3D) * xf if par >= 0 else xf)
	return out


## Mesh arrays joined (the same format each).
static func joined(list: Array) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	for a: Array in list:
		if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
			continue
		v.append_array(a[Mesh.ARRAY_VERTEX])
		nr.append_array(a[Mesh.ARRAY_NORMAL])
		col.append_array(a[Mesh.ARRAY_COLOR])
		uv.append_array(a[Mesh.ARRAY_TEX_UV])
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = nr
	out[Mesh.ARRAY_COLOR] = col
	out[Mesh.ARRAY_TEX_UV] = uv
	return out


## Mesh arrays moved by `xf`.
static func placed(a: Array, xf: Transform3D) -> Array:
	if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
		return a
	var out := a.duplicate()
	var v: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var nr: PackedVector3Array = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var b := xf.basis.orthonormalized()
	for i in v.size():
		v[i] = xf * v[i]
		nr[i] = b * nr[i]
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = nr
	return out


static func _arr(m: EmpireKit.Mesher) -> Array:
	if m.n == 0:
		return []
	return m.arrays()


const PORT_FRAME := 0.09      # m: the frame round a flank's window (ports) - over and under its glass
const PORT_MULLION := 0.05    # m: half the width of the posts between its panes
const PORT_PANE := 1.6        # m: a pane's length at most (posts between)
const PORT_DECK := 2.6        # m: a trader's first deck over its works (TraderInteriorLook.DECK) - its lounge's windows on it
const PORT_LEN := 4.0         # m: those windows' length along the ship
const PORT_AFT := 13.6        # m forward of the stern their aft end (forward of the boarding bay, the stair and the lift)


## The flanks' windows of `d` (fuselage's "ports"): [[z from, z to, y from, y to]...] (m) - its meta "ports", or with
## "ports_at" a band on the first deck over a trader's works, forward of its stair and lift (TraderInteriorLook's
## lounge); none without a stern doorway (its main body's only).
static func _ports(d: Design, secs: Array, opts: Dictionary) -> Array:
	if not opts.has("door"):
		return []
	if d.has_meta("ports"):
		return d.get_meta("ports")
	if not d.has_meta("ports_at"):
		return []
	var dr: Array = opts["door"]
	var z1 := float(secs[secs.size() - 1][0]) * d.S - PORT_AFT
	var z0 := z1 - PORT_LEN
	if z0 < float(secs[0][0]) * d.S + 10.0:
		return []   # (too short a ship: no lounge over its works)
	var y := float(dr[2]) + PORT_DECK
	return [[z0, z1, y + 1.0, y + 2.1]]


## The posts between a window's panes (z's along it).
static func _mullions(pt: Array) -> Array:
	var z0 := float(pt[0])
	var z1 := float(pt[1])
	var n := maxi(1, ceili((z1 - z0) / PORT_PANE))
	var out: Array = []
	for k in range(1, n):
		out.append(lerpf(z0, z1, float(k) / n))
	return out


## The flank's x at `z`, height `y` (the starboard's: its station nearest, round it the point nearest that height).
static func _flank_at(h: Hull, z: float, y: float) -> float:
	var best: Dictionary = h.st[0]
	for st: Dictionary in h.st:
		if absf(float(st["z"]) - z) < absf(float(best["z"]) - z):
			best = st
	var xo := 0.0
	var dy := INF
	for k in 81:
		var p := Hull.at(best, 0.05 + k * 0.4 / 80.0)
		if absf(p.y - y) < dy:
			dy = absf(p.y - y)
			xo = p.x
	return xo


## A flank's face (`q` its corners a, b, c, e - a, b round the ring at one station, e, c at the next; `nq` their normals)
## through a window (`ports`): cut across at the window's edges and its frame's into strips - the glass between (posts
## across it at its mullions), the frame's steel either side, the paint beyond. False: not a window's face (drawn as ever).
static func _port_face(d: Design, ports: Array, zm: float, t: float, q: Array, nq: Array, zone_of: Callable, flat: bool, inner: Vector3) -> bool:
	if absf(t - 0.25) > 0.17 and absf(t - 0.75) > 0.17:
		return false
	var a: Vector3 = q[0]
	var b: Vector3 = q[1]
	var c: Vector3 = q[2]
	var e: Vector3 = q[3]
	var lo := minf(minf(a.y, b.y), minf(c.y, e.y))
	var hi := maxf(maxf(a.y, b.y), maxf(c.y, e.y))
	var pt: Array = []
	for p: Array in ports:
		if zm > float(p[0]) and zm < float(p[1]) and hi > float(p[2]) - PORT_FRAME and lo < float(p[3]) + PORT_FRAME:
			pt = p
			break
	if pt.is_empty() or absf(b.y - a.y) < 1e-4 or absf(c.y - e.y) < 1e-4:
		return false
	var y0 := float(pt[2])
	var y1 := float(pt[3])
	var post := false
	for zk: float in _mullions(pt):
		post = post or absf(zm - zk) < PORT_MULLION
	# (the cuts round the ring, each edge's own share at each level - a straight line across at that height)
	var cuts: Array = [[0.0, 0.0]]
	for yl: float in [y0 - PORT_FRAME, y0, y1, y1 + PORT_FRAME]:
		var sa := (yl - a.y) / (b.y - a.y)
		var se := (yl - e.y) / (c.y - e.y)
		if sa > 0.0 and sa < 1.0 and se > 0.0 and se < 1.0:
			cuts.append([sa, se])
	cuts.append([1.0, 1.0])
	cuts.sort_custom(func(u, v): return float(u[0]) < float(v[0]))
	for k in cuts.size() - 1:
		var s0: Array = cuts[k]
		var s1: Array = cuts[k + 1]
		var a2 := a.lerp(b, float(s0[0]))
		var b2 := a.lerp(b, float(s1[0]))
		var c2 := e.lerp(c, float(s1[1]))
		var e2 := e.lerp(c, float(s0[1]))
		var ym := (a2.y + b2.y + c2.y + e2.y) * 0.25
		var zone: int
		if ym > y0 and ym < y1:
			zone = EmpireKit.STEEL if post else -2
		elif ym > y0 - PORT_FRAME and ym < y1 + PORT_FRAME:
			zone = EmpireKit.STEEL
		else:
			zone = int(zone_of.call(zm / d.S, t, ym))
		if zone == -1:
			continue
		var m: EmpireKit.Mesher = d.glass if zone == -2 else d.core
		if flat and zone != -2:
			m.quad(a2, b2, c2, e2, zone, inner)
		else:
			var na: Vector3 = nq[0]
			var nb: Vector3 = nq[1]
			var nc: Vector3 = nq[2]
			var ne: Vector3 = nq[3]
			m.quad_n(a2, b2, c2, e2, na.lerp(nb, float(s0[0])).normalized(), na.lerp(nb, float(s1[0])).normalized(),
				ne.lerp(nc, float(s1[1])).normalized(), ne.lerp(nc, float(s0[1])).normalized(), maxi(zone, 0))
	return true


## The design as the game takes it: {"full" - the whole ship as it flies (one mesh: its body, its parts at
## rest), "core" - its body without what moves, "glass", "parts" - [{name, arrays, at, parent, moves}],
## "solid" - its triangles as it stands landed (legs and ramp apart: the callers'), "box" - their bounds,
## "shell" - its fuselage's skin (its rooms are fitted in it), "lay" - its layout}.
static func finish(d: Design) -> Dictionary:
	var split := {}
	if d.split and d.lay.has("hatch") and d.has_meta("hatch_skin"):   # (in parts: its frame where it was cut, no surround)
		_hatch_frame(d.core, d.lay["hatch"])
	var ecm := d.has_meta("ec")
	if ecm and d.props.get("recipe") is Dictionary:   # (a variant's recipe on the code's cages, before they're meshed - Variants)
		ec().call("apply_recipe", d, d.props["recipe"])
	if ecm and not d.split:   # (the game's meshes: coarser than the cages - Morpheas, split, keeps their level 2)
		var lv: int = load(CAGE).get_script_constant_map()["GAME_LEVEL"]
		for r: Object in [d.core, d.glass]:
			r.set_meta("mesh_level", lv)
		for pp: Dictionary in d.parts:
			(pp["m"] as Object).set_meta("mesh_level", lv)
			(pp["skin"] as Object).set_meta("mesh_level", lv)
	if d.split and ecm:   # (a cage: one recorder, each part's faces its own)
		for id in d.core.call("part_ids"):
			split[id] = d.core.call("part_arrays", id)
	elif d.split:   # (each part's own arrays; the rest - the whole - as always)
		d.meshers[d.cur] = d.core
		for id in d.meshers:
			split[id] = _arr(d.meshers[id])
	var core: Array
	if d.split:
		core = joined(split.values().filter(func(a): return not (a as Array).is_empty()))
	elif ecm:
		var recs: Array = [d.glass]   # (its parts' and glass's cages meshed together, a worker each)
		for p: Dictionary in d.parts:
			recs.append_array([p["skin"], p["m"]])
		ec().call("prime", recs)
		core = _hatch_clear_ec(d)
	else:
		core = _hatch_clear(d, _arr(d.core))
	var parts: Array = []
	var rest: Array = [core]
	var landed: Array = [core]
	var f0 := frames(d.parts, {})
	var f1 := frames(d.parts, {"gear": 1.0})
	for i in d.parts.size():
		var p: Dictionary = d.parts[i]
		var skin := _arr(p["skin"])
		var mov := _arr(p["m"])
		parts.append({"name": p["name"], "arrays": joined([skin, mov]), "at": p["at"], "parent": p["parent"], "moves": p["moves"], "of": p["of"], "skin_arrays": skin})
		if not skin.is_empty():
			rest.append(placed(skin, f0[i]))
			if not str(p["name"]).begins_with("Leg"):
				landed.append(placed(skin, f1[i]))
	var full := joined(rest)
	var glass := _arr(d.glass)
	if glass.is_empty():
		glass = joined([])
	var solid: PackedVector3Array = joined(landed)[Mesh.ARRAY_VERTEX]
	if d.lay.has("hatch"):   # (its cargo hatch's hole closed in the solid: shut as it mostly is - else the outside floods in through it)
		solid.append_array(_seal_box(d.lay["hatch"]))
	var box := AABB()   # (as it stands landed, its wings folded: what's walked round)
	if not solid.is_empty():
		box = AABB(solid[0], Vector3.ZERO)
		for p3 in solid:
			box = box.expand(p3)
	var out := {"full": full, "core": joined([core]), "glass": glass, "parts": parts, "solid": solid, "shell": d.shell, "lay": d.lay, "S": d.S, "box": box,
		"split": split, "joints": d.joints}
	if ecm:   # (its cage: the ECM - layers body / part:<id> / glass / the moving parts - and its numbers)
		out["ecm"] = ec().call("model", d, d.emp if d.emp != "" else "plain")
		out["ec_stats"] = ec().call("stats", d)
	return out


# --- The cargo hatch: its square hole, its flat frame, its way kept clear --------------------------------

## (fuselage) The cargo hatch `hatch` ([z0, z1, y0, y1], m) laid out on the skin `rings` (of `h`'s stations): {z0, z1,
## y0, y1, x - the frame's outer face (its doors hang on it: the skin's outermost over the opening and the doors' swing
## fore and aft of it, out by HATCH_FRAME_T), xf - that outermost, xs - the skin's innermost round the opening's edges
## (where its passage's lining starts)}.
static func _hatch_planes(rings: Array, h: Hull, hatch: Array) -> Dictionary:
	var z0 := float(hatch[0])
	var z1 := float(hatch[1])
	var y0 := float(hatch[2])
	var y1 := float(hatch[3])
	var hw := (z1 - z0) * 0.5 + HATCH_LEAF_T + 0.3
	var xf := -INF
	var xs := INF
	for i in rings.size():
		var z := float(h.st[i]["z"])
		var r: PackedVector3Array = rings[i]
		if z >= z0 - hw and z <= z1 + hw:
			for p in r:
				if p.x > 0.0 and p.y >= y0 - HATCH_FRAME_W and p.y <= y1 + HATCH_FRAME_W:
					xf = maxf(xf, p.x)
		if z < z0 - 0.001 or z > z1 + 0.001:
			continue
		var at_end := absf(z - z0) < 0.001 or absf(z - z1) < 0.001
		for j in r.size():
			var a: Vector3 = r[j]
			var b: Vector3 = r[(j + 1) % r.size()]
			if a.x <= 0.0 or b.x <= 0.0:
				continue
			for lim: float in [y0, y1]:
				if (a.y - lim) * (b.y - lim) <= 0.0 and absf(a.y - b.y) > 1e-6:
					xs = minf(xs, lerpf(a.x, b.x, (lim - a.y) / (b.y - a.y)))
			if at_end and a.y >= y0 and a.y <= y1:
				xs = minf(xs, a.x)
	if xf == -INF:
		xf = 0.0
	if xs == INF:
		xs = xf
	return {"z0": z0, "z1": z1, "y0": y0, "y1": y1, "x": xf + 0.01 + HATCH_FRAME_T, "xf": xf + 0.01, "xs": xs}


## (fuselage) A skin face `q` ([a, b, c, e]: a, b round its first ring, e, c its next; normals `nq`) where the cargo
## hatch `hatch` ([z0, z1, y0, y1]) is cut: only what's over its lintel and under its sill drawn - the face clipped at
## those levels (the hole's edges square: level and plumb).
static func _hatch_face(m: EmpireKit.Mesher, hatch: Array, q: Array, nq: Array, zone: int, flat: bool, inner: Vector3) -> void:
	for side: Array in [[float(hatch[3]), true], [float(hatch[2]), false]]:
		# (the quad clipped by the level `lim` - kept over it or under it: its corners and normals, a fan from the first)
		var pts: Array = []
		var ns: Array = []
		for k in 4:
			var p: Vector3 = q[k]
			var pn: Vector3 = q[(k + 1) % 4]
			var pin := p.y >= float(side[0]) if side[1] else p.y <= float(side[0])
			var nin := pn.y >= float(side[0]) if side[1] else pn.y <= float(side[0])
			if pin:
				pts.append(p)
				ns.append(nq[k])
			if pin != nin and absf(pn.y - p.y) > 1e-9:
				var f := (float(side[0]) - p.y) / (pn.y - p.y)
				pts.append(p.lerp(pn, f))
				ns.append((nq[k] as Vector3).lerp(nq[(k + 1) % 4], f).normalized())
		if pts.size() == 4 and m.has_method("ec_group"):   # (a cage: a clipped quad stays one face)
			if flat:
				m.quad(pts[0], pts[1], pts[2], pts[3], zone, inner)
			else:
				m.quad_n(pts[0], pts[1], pts[2], pts[3], ns[0], ns[1], ns[2], ns[3], maxi(zone, 0))
			continue
		for k in range(1, pts.size() - 1):
			if flat:
				m.tri(pts[0], pts[k], pts[k + 1], zone, inner)
			else:
				m.tri_n(pts[0], pts[k], pts[k + 1], ns[0], ns[k], ns[k + 1], maxi(zone, 0))


## (fuselage) The cargo hatch's flat frame (its lay `hc`): sill, lintel and jambs, their faces flat in one plane (x)
## standing out of the skin, reaching in through it to the skin's innermost round the opening (xs) - the opening a
## square way through, its sides the frame's, set a little back from the opening's own planes (no faces coplanar with
## the rooms' passage: RECESS), a hazard band along the sill's face.
static func _hatch_frame(m: EmpireKit.Mesher, hc: Dictionary) -> void:
	var z0 := float(hc["z0"])
	var z1 := float(hc["z1"])
	var y0 := float(hc["y0"])
	var y1 := float(hc["y1"])
	var xo := float(hc["x"])
	var xi := float(hc["xs"]) - 0.1
	var fw := HATCH_FRAME_W
	var g := 0.015   # (its sides this far out of the opening's planes)
	var dx := xo - xi
	var xm := (xi + xo) * 0.5
	var zc := (z0 + z1) * 0.5
	var wl := z1 - z0 + 2.0 * (fw + g)
	# (the sill: round a slot through it at its fore end - the boarding stair stowed in it, sliding out of its mouth)
	var za := z0 - g - fw
	var zb := z1 + g + fw
	var s0 := z0 + HATCH_STAIR_IN - 0.03
	var s1 := z0 + HATCH_STAIR_IN + HATCH_STAIR_W + 0.03
	var ya := y0 - g - fw
	var yb := y0 - g
	var sl := y0 - float(HATCH_STAIR_SLOT[0])
	var sh := y0 - float(HATCH_STAIR_SLOT[1])
	for b: Array in [[za, s0, ya, yb], [s1, zb, ya, yb], [s0, s1, ya, sl], [s0, s1, sh, yb]]:
		m.boxat(Vector3(dx, float(b[3]) - float(b[2]), float(b[1]) - float(b[0])), Vector3(xm, (float(b[2]) + float(b[3])) * 0.5, (float(b[0]) + float(b[1])) * 0.5), EmpireKit.STEEL)
	m.boxat(Vector3(dx, fw, wl), Vector3(xm, y1 + g + fw * 0.5, zc), EmpireKit.STEEL)
	for e: float in [z0 - g - fw * 0.5, z1 + g + fw * 0.5]:
		m.boxat(Vector3(dx, y1 - y0 + 2.0 * g, fw), Vector3(xm, (y0 + y1) * 0.5, e), EmpireKit.IRON)
	m.boxat(Vector3(0.02, 0.1, z1 - s1), Vector3(xo + 0.01, y0 - g - 0.08, (s1 + z1) * 0.5), EmpireKit.HAZARD)   # (a band along the sill's face, aft of the slot)


## A cargo hatch's keep-clear (its lay `hc`; `ground` the floor under it, ship y): [[AABB, hinge (Vector2: x, z) or
## none]...] - its opening and frame, each door's swing (a half disc round its hinge: within its radius of it), the
## boarding stair's way down at its fore edge, the loader's lane out in front of it to its deck's height and over.
static func hatch_keep(hc: Dictionary, ground: float) -> Array:
	var z0 := float(hc["z0"])
	var z1 := float(hc["z1"])
	var y0 := float(hc["y0"])
	var y1 := float(hc["y1"])
	var xo := float(hc["x"])
	var fw := HATCH_FRAME_W + 0.06
	var w := (z1 - z0) * 0.5 + HATCH_LEAF_T + 0.1
	var zc := (z0 + z1) * 0.5
	var run := maxf(y0 - ground, 0.0) / tan(HATCH_STAIR_SLOPE) + 0.4
	var xi := float(hc["xs"]) - 0.15   # (in through the skin to the frame's inner end and a little more: past it the rooms' passage)
	var hx := xo + HATCH_LEAF_GAP + HATCH_LEAF_T * 0.5   # (the leaves' hinges)
	var out: Array = [[AABB(Vector3(xi, y0 - fw, z0 - fw), Vector3(hx + HATCH_LEAF_T * 0.5 + 0.06 - xi, y1 - y0 + 2.0 * fw, z1 - z0 + 2.0 * fw)), null]]
	for zh: float in [z0, z1]:
		out.append([AABB(Vector3(xo - 0.02, y0 - 0.06, zh - w), Vector3(hx + w - xo + 0.02, y1 - y0 + 0.12, 2.0 * w)), Vector2(hx, zh)])
	out.append([AABB(Vector3(xo - 0.02, ground - 0.1, z0 - 0.05), Vector3(run + 0.02, y0 - ground + 2.1, HATCH_STAIR_W + 0.2)), null])
	out.append([AABB(Vector3(xo - 0.02, ground + 0.15, zc - 1.35), Vector3(9.0, y0 - ground + 2.0, 2.7)), null])
	return out


## The pieces of the arrays' triangles `v` (connected runs: a box, a plate, a pod) that cross a cargo hatch's
## keep-clear (`keep` - hatch_keep's) - but its skin's, frame's and surround's, triangles `skin` [from, to, ...): [[AABB,
## first, count]...].
static func hatch_clashes(v: PackedVector3Array, keep: Array, skin := [0, 0]) -> Array:
	var out: Array = []
	var seen := {}
	var box := AABB()
	var first := -1
	var nt := v.size() / 3
	var own := PackedByteArray()   # (its skin's triangles: 1 - and one more, the end)
	own.resize(nt + 1)
	own[nt] = 1
	for i in range(0, skin.size() - 1, 2):
		for t in range(maxi(int(skin[i]), 0), mini(int(skin[i + 1]), nt)):
			own[t] = 1
	for t in nt + 1:
		var cut := own[t] == 1
		if not cut and first >= 0:
			cut = not (seen.has(v[t * 3]) or seen.has(v[t * 3 + 1]) or seen.has(v[t * 3 + 2]))
		if cut or first < 0:
			if first >= 0 and _keep_hit(box, keep) and _tris_hit(v, first, t, keep):   # (the piece so far: done - across if any of its triangles is)
				out.append([box, first, t - first])
			first = -1
			seen = {}
			if own[t]:
				continue
			first = t
			box = AABB(v[t * 3], Vector3.ZERO)
		for k in 3:
			seen[v[t * 3 + k]] = true
			box = box.expand(v[t * 3 + k])
	return out


## Triangle `t` in one of the ranges `skin` ([from, to, from, to...]).
static func _in_skin(t: int, skin: Array) -> bool:
	for i in range(0, skin.size() - 1, 2):
		if t >= int(skin[i]) and t < int(skin[i + 1]):
			return true
	return false


## A piece too big to drop whole (a hoop round the hull, a long strake): only its triangles across the way go.
static func _big(b: AABB) -> bool:
	return maxf(b.size.x, maxf(b.size.y, b.size.z)) > 4.0


## A finished design's (`out` - finish's) moving parts across its cargo hatch's way: at rest (flying: its doors shut -
## only the opening and its frame) and landed (its doors' swing, its stair, the loader's lane too) - [[AABB, first,
## count, part's name, "flying" / "landed"]...].
static func hatch_part_clashes(out: Dictionary) -> Array:
	var lay: Dictionary = out["lay"]
	var found: Array = []
	if not lay.has("hatch"):
		return found
	var hc: Dictionary = lay["hatch"]
	var keep := hatch_keep(hc, float(lay["ground"]) if lay.has("ground") else float(hc["y0"]) - 3.0)
	var parts: Array = out["parts"]
	for state: Dictionary in [{}, {"gear": 1.0}]:
		var fr := frames(parts, state)
		for i in parts.size():
			var sa: Array = parts[i]["skin_arrays"]
			if sa.is_empty() or (state.is_empty() and str(parts[i]["name"]).begins_with("Leg")):
				continue
			for c: Array in hatch_clashes(placed(sa, fr[i])[Mesh.ARRAY_VERTEX], keep if not state.is_empty() else keep.slice(0, 1)):
				found.append(c + [parts[i]["name"], "landed" if not state.is_empty() else "flying"])
	return found


## Any of the triangles [from, to) of `v` across the keep-clear `keep`.
static func _tris_hit(v: PackedVector3Array, from: int, to: int, keep: Array) -> bool:
	for t in range(from, to):
		if _tri_hit(v[t * 3], v[t * 3 + 1], v[t * 3 + 2], keep):
			return true
	return false


## The triangle a, b, c across the keep-clear `keep` - itself, not its box (a long strut's slant clears a corner):
## by its box first, then the separating axes against each box it meets (2 cm in, touching is clear) - a door's
## swing within its radius of the hinge too (the triangle seen from above).
static func _tri_hit(a: Vector3, b: Vector3, c: Vector3, keep: Array) -> bool:
	if not _keep_hit(AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.021), keep):
		return false
	for k: Array in keep:
		var kb: AABB = (k[0] as AABB).grow(-0.02)
		if kb.size.x <= 0.0 or kb.size.y <= 0.0 or kb.size.z <= 0.0 or not _tri_box(a, b, c, kb):
			continue
		if k[1] == null:
			return true
		var hg: Vector2 = k[1]
		if _tri_dist2(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z), hg) < (k[0] as AABB).end.x - hg.x - 0.02:
			return true
	return false


## The triangle a, b, c and the box `box` meeting (the separating axes: the box's three, the triangle's face, the
## nine of their edges crossed).
static func _tri_box(a: Vector3, b: Vector3, c: Vector3, box: AABB) -> bool:
	var h := box.size * 0.5
	var o := box.position + h
	var p := [a - o, b - o, c - o]
	var e := [p[1] - p[0], p[2] - p[1], p[0] - p[2]]
	var axes: Array = [Vector3.RIGHT, Vector3.UP, Vector3.BACK, (e[0] as Vector3).cross(e[1])]
	for ed: Vector3 in e:
		for ax: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			axes.append(ed.cross(ax))
	for ax: Vector3 in axes:
		if ax.length_squared() < 1e-12:
			continue
		var r := h.x * absf(ax.x) + h.y * absf(ax.y) + h.z * absf(ax.z)
		var p0: float = (p[0] as Vector3).dot(ax)
		var p1: float = (p[1] as Vector3).dot(ax)
		var p2: float = (p[2] as Vector3).dot(ax)
		if minf(p0, minf(p1, p2)) > r or maxf(p0, maxf(p1, p2)) < -r:
			return false
	return true


## How far the point `q` is from the flat triangle a, b, c (0 inside it).
static func _tri_dist2(a: Vector2, b: Vector2, c: Vector2, q: Vector2) -> float:
	var d1 := (b - a).cross(q - a)
	var d2 := (c - b).cross(q - b)
	var d3 := (a - c).cross(q - c)
	if (d1 >= 0.0 and d2 >= 0.0 and d3 >= 0.0) or (d1 <= 0.0 and d2 <= 0.0 and d3 <= 0.0):
		return 0.0
	var best := INF
	for s: Array in [[a, b], [b, c], [c, a]]:
		best = minf(best, q.distance_to(Geometry2D.get_closest_point_to_segment(q, s[0], s[1])))
	return best


static func _keep_hit(b: AABB, keep: Array) -> bool:
	var sh := Vector3(minf(b.size.x, 0.04), minf(b.size.y, 0.04), minf(b.size.z, 0.04)) * 0.5   # (a part's box touching it within 2 cm: clear - its box is bigger than it anyway; a flat one's thin side kept)
	b = AABB(b.position + sh, b.size - 2.0 * sh)
	for k: Array in keep:
		var kb: AABB = k[0]
		if not b.intersects(kb):
			continue
		if k[1] == null:
			return true
		var hg: Vector2 = k[1]   # (a door's swing: its half disc round the hinge, out from the frame's face)
		var px := clampf(hg.x, b.position.x, b.end.x)
		var pz := clampf(hg.y, b.position.z, b.end.z)
		if Vector2(px - hg.x, pz - hg.y).length() < kb.end.x - hg.x:   # (its radius: the box's reach out past the hinge)
			return true
	return false


## (finish) The design's arrays `a` with what crosses its cargo hatch's way taken off - whole pieces, never its skin
## (the meta "hatch_skin") - and the hatch made to fit where they were: the flank's modules taken off there filled
## flush by a surround (a solid block from the skin out to their outer face, round a tunnel to the opening; under
## them too - no hole left where they stood) and the frame moved out to that face (its lay "x"); then its frame. How
## many went in its lay ("hatch_cleared", "hatch_dropped"), the block filled ("hatch_fill"), the skin's and the
## frame's triangles ("hatch_skin": [skin from, to, frame from, to]).
static func _hatch_clear(d: Design, a: Array) -> Array:
	var sk: Array = d.get_meta("hatch_skin", [])
	if a.is_empty() or sk.size() < 3 or int(sk[0]) != d.core.get_instance_id():
		return a
	var hc: Dictionary = d.lay["hatch"]
	var ground := float(d.lay["ground"]) if d.lay.has("ground") else float(hc["y0"]) - 3.0
	var skin := [int(sk[1]), int(sk[2])]
	var fill := AABB()
	var dropped: Array = []
	for _round in 4:   # (the frame moved out: its doors' swing with it - what that crosses taken off too)
		var keep := hatch_keep(hc, ground)
		var hits := hatch_clashes(a[Mesh.ARRAY_VERTEX], keep, skin)
		if hits.is_empty():
			break
		for hh: Array in hits:
			var b: AABB = hh[0]
			dropped.append(b)
			if _module(b, hc):
				fill = b if not fill.has_volume() else fill.merge(b)
		var r := _hatch_drop(a, hits, keep, skin, hc)
		a = r[0]
		skin = r[1]
		if fill.has_volume():
			hc["x"] = maxf(float(hc["x"]), fill.end.x - HATCH_FILL_IN + HATCH_FRAME_T)
	d.lay["hatch_cleared"] = dropped.size()
	d.lay["hatch_dropped"] = dropped   # (what went: their boxes - the tests' to look over)
	var m := EmpireKit.Mesher.new()
	if fill.has_volume():   # (one slab: down to the frame's foot and up to its head, along it all - no frame hanging out under it)
		var fg := HATCH_FRAME_W + 0.015
		var lo := Vector3(fill.position.x, minf(fill.position.y, float(hc["y0"]) - fg), minf(fill.position.z, float(hc["z0"]) - fg))
		var hi := Vector3(fill.end.x, maxf(fill.end.y, float(hc["y1"]) + fg), maxf(fill.end.z, float(hc["z1"]) + fg))
		fill = AABB(lo, hi - lo)
		d.lay["hatch_fill"] = fill
		_hatch_surround(m, hc, fill)
	_hatch_frame(m, hc)
	var f0: int = a[Mesh.ARRAY_VERTEX].size() / 3
	d.lay["hatch_skin"] = [skin[0], skin[1], f0, f0 + m.n]
	return joined([a, _arr(m)])


## (finish, a cage's) _hatch_clear on the recorder: the pieces across the hatch's way found as ever (in its meshed
## arrays), but taken off a face at a time - every triangle of a face that's across - and those faces taken out of the
## cages too (the ECM is what's drawn); the frame and the surround a recorder of their own (the design's meta
## "ec_frame": the body layer's). The core's arrays.
static func _hatch_clear_ec(d: Design) -> Array:
	var rec: EmpireKit.Mesher = d.core
	var a: Array = rec.arrays() if rec.n > 0 else []
	var sk: Array = d.get_meta("hatch_skin", [])
	if a.is_empty() or sk.size() < 3 or str(sk[1]) != "ec":
		return a
	var hc: Dictionary = d.lay["hatch"]
	var ground := float(d.lay["ground"]) if d.lay.has("ground") else float(hc["y0"]) - 3.0
	var tobj := PackedInt32Array()
	var tface := PackedInt32Array()
	var skin := [0, 0]
	for r: Array in rec.get("ranges"):
		if int(r[0]) == int(sk[2]):
			skin = [int(r[1]), int(r[2])]
		var tf: PackedInt32Array = r[3]
		for t in tf.size():
			tobj.append(int(r[0]))
			tface.append(tf[t])
	var fill := AABB()
	var dropped: Array = []
	var gone := {}
	for _round in 4:   # (the frame moved out: its doors' swing with it - what that crosses taken off too)
		var keep := hatch_keep(hc, ground)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var hits := hatch_clashes(v, keep, skin)
		if hits.is_empty():
			break
		var faces := {}
		for hh: Array in hits:
			var b: AABB = hh[0]
			dropped.append(b)
			if _module(b, hc):
				fill = b if not fill.has_volume() else fill.merge(b)
			var big := _big(b) and not _module(b, hc)
			for t in range(int(hh[1]), int(hh[1]) + int(hh[2])):
				if big and not _tri_hit(v[t * 3], v[t * 3 + 1], v[t * 3 + 2], keep):
					continue
				faces[Vector2i(tobj[t], tface[t])] = true
		var before := 0
		var inside := 0
		var no := PackedInt32Array()
		var nf := PackedInt32Array()
		var spans: Array = []
		for t in tobj.size():
			if faces.has(Vector2i(tobj[t], tface[t])):
				if t < int(skin[0]):
					before += 1
				elif t < int(skin[1]):
					inside += 1
				continue
			no.append(tobj[t])
			nf.append(tface[t])
			if not spans.is_empty() and int(spans[spans.size() - 1][1]) == t:
				spans[spans.size() - 1][1] = t + 1
			else:
				spans.append([t, t + 1])
		for k: Vector2i in faces:
			if not gone.has(k.x):
				gone[k.x] = {}
			gone[k.x][k.y] = true
		a = ec().call("_slice", a, spans)
		tobj = no
		tface = nf
		skin = [int(skin[0]) - before, int(skin[1]) - before - inside]
		if fill.has_volume():
			hc["x"] = maxf(float(hc["x"]), fill.end.x - HATCH_FILL_IN + HATCH_FRAME_T)
	rec.call("ec_drop", gone)
	rec.set("_out", a)   # (what's drawn: the cages less those faces - not meshed again)
	d.lay["hatch_cleared"] = dropped.size()
	d.lay["hatch_dropped"] = dropped
	var m := ec_rec()
	if fill.has_volume():   # (one slab: down to the frame's foot and up to its head, along it all)
		var fg := HATCH_FRAME_W + 0.015
		var lo := Vector3(fill.position.x, minf(fill.position.y, float(hc["y0"]) - fg), minf(fill.position.z, float(hc["z0"]) - fg))
		var hi := Vector3(fill.end.x, maxf(fill.end.y, float(hc["y1"]) + fg), maxf(fill.end.z, float(hc["z1"]) + fg))
		fill = AABB(lo, hi - lo)
		d.lay["hatch_fill"] = fill
		_hatch_surround(m, hc, fill)
	_hatch_frame(m, hc)
	d.set_meta("ec_frame", m)
	var f0: int = a[Mesh.ARRAY_VERTEX].size() / 3
	var fa := _arr(m)
	d.lay["hatch_skin"] = [skin[0], skin[1], f0, f0 + (fa[Mesh.ARRAY_VERTEX].size() / 3 if not fa.is_empty() else 0)]
	return joined([a, fa])


## (_hatch_clear) A piece taken off that was one of the flank's modules (a pod, a box on the skin standing out past
## it): its place filled - not a hoop round the hull (only cut where it crosses), not a lamp or a fin.
static func _module(b: AABB, hc: Dictionary) -> bool:
	if b.size.x < 0.08 or b.size.x > 3.0 or minf(b.size.y, b.size.z) < 0.3:   # (a hoop round the hull reaches across it)
		return false
	return b.end.x > float(hc["xf"]) + 0.05 and b.position.x > float(hc["xs"]) - 0.6


## (_hatch_clear) The arrays `a` without the pieces `hits` (small ones and the flank's modules whole, a big one - a hoop -
## only its triangles across the keep-clear `keep`): [arrays, the skin's range `skin` moved to suit].
static func _hatch_drop(a: Array, hits: Array, keep: Array, skin: Array, hc: Dictionary) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var drop := PackedByteArray()
	drop.resize(v.size() / 3)
	var before := 0
	var inside := 0
	for hh: Array in hits:
		var big := _big(hh[0]) and not _module(hh[0], hc)
		for t in range(int(hh[1]), int(hh[1]) + int(hh[2])):
			if drop[t] == 1 or (big and not _tri_hit(v[t * 3], v[t * 3 + 1], v[t * 3 + 2], keep)):
				continue
			drop[t] = 1
			if t < int(skin[0]):
				before += 1
			elif t < int(skin[1]):
				inside += 1
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
		var src = a[k]
		if src == null:
			continue
		var per: int = (src.size() / v.size()) if v.size() > 0 else 1
		var dst = src.duplicate()
		dst.resize(0)
		for t in drop.size():
			if drop[t] == 0:
				for i in 3 * per:
					dst.append(src[(t * 3) * per + i])
		out[k] = dst
	return [out, [int(skin[0]) - before, int(skin[1]) - before - inside]]


## (_hatch_clear) The surround where the flank's modules were taken off (`fill`: their boxes together): a solid block
## from the skin (or their own inner face) out to their outer face (HATCH_FILL_IN back of it - never in a plane with
## the modules left beside it), round the frame's outer rectangle - fore, aft, over and under it: the frame (out at
## that face) the way through it.
static func _hatch_surround(m: EmpireKit.Mesher, hc: Dictionary, fill: AABB) -> void:
	var g := 0.015
	var fw := HATCH_FRAME_W
	var fz0 := float(hc["z0"]) - g - fw
	var fz1 := float(hc["z1"]) + g + fw
	var fy0 := float(hc["y0"]) - g - fw
	var fy1 := float(hc["y1"]) + g + fw
	var xi := minf(fill.position.x, float(hc["xs"]) - 0.1)
	var xo := fill.end.x - HATCH_FILL_IN
	var zs := [fill.position.z, fill.end.z]
	var ys := [fill.position.y, fill.end.y]
	var boxes: Array = []
	if zs[0] < fz0 - 0.01:   # (fore and aft of it swept in to the skin, not a square block's ends)
		_fairing(m, xi, maxf(xi, fill.position.x), xo, ys[0], ys[1], zs[0], fz0)
	if zs[1] > fz1 + 0.01:
		_fairing(m, xi, maxf(xi, fill.position.x), xo, ys[0], ys[1], zs[1], fz1)
	var za := maxf(zs[0], fz0)
	var zb := minf(zs[1], fz1)
	if zb > za:
		if ys[0] < fy0:
			boxes.append([za, zb, ys[0], fy0])
		if ys[1] > fy1:
			boxes.append([za, zb, fy1, ys[1]])
	for b: Array in boxes:
		var sz := Vector3(xo - xi, float(b[3]) - float(b[2]), float(b[1]) - float(b[0]))
		if sz.x > 0.01 and sz.y > 0.01 and sz.z > 0.01:
			m.boxat(sz, Vector3((xi + xo) * 0.5, (float(b[2]) + float(b[3])) * 0.5, (float(b[0]) + float(b[1])) * 0.5), EmpireKit.MAIN)
	# (the modules sat deeper than the frame reaches in: the sill carried in under the floor to their inner face - no
	# hole under it from below)
	var xf := float(hc["xs"]) - 0.1
	if zb > za and xi < xf - 0.01:
		var yb := maxf(ys[0], fy0)
		var yt := float(hc["y0"]) - 0.025
		if yt - yb > 0.01:
			m.boxat(Vector3(xf - xi, yt - yb, zb - za), Vector3((xi + xf) * 0.5, (yb + yt) * 0.5, (za + zb) * 0.5), EmpireKit.STEEL)


## (_hatch_surround) A solid swelling out of the skin from z `far` (a third of the way out, from `xb`) to the full
## rectangle xi..xo, y0..y1 at `near`: over all the place the modules left, no hole beside it, its flank one curve.
static func _fairing(m: EmpireKit.Mesher, xi: float, xb: float, xo: float, y0: float, y1: float, far: float, near: float) -> void:
	_grp(m)
	var n := 6
	var ym := (y0 + y1) * 0.5
	var r: Array = []
	for i in n + 1:
		var p := lerpf(0.35, 1.0, sin(PI * 0.5 * i / n))
		var z := lerpf(far, near, float(i) / n)
		var x := lerpf(xb, xo, p)
		r.append([Vector3(xi, y0, z), Vector3(x, y0, z), Vector3(x, y1, z), Vector3(xi, y1, z)])
	var mid := Vector3(lerpf(xi, xo, 0.3), ym, lerpf(far, near, 0.7))
	var out := func(i: int) -> Vector3:
		var al: Vector3 = (r[mini(i + 1, n)][1] as Vector3) - (r[maxi(i - 1, 0)][1] as Vector3)
		var q := Vector3(absf(al.z), 0, -al.x * signf(al.z))
		return q.normalized()
	for i in n:
		var a: Array = r[i]
		var b: Array = r[i + 1]
		m.quad_n(a[1], a[2], b[2], b[1], out.call(i), out.call(i), out.call(i + 1), out.call(i + 1), EmpireKit.MAIN)
		for k: Array in [[0, 1], [2, 3], [3, 0]]:
			m.quad(a[k[0]], a[k[1]], b[k[1]], b[k[0]], EmpireKit.MAIN, mid)
	m.quad(r[0][0], r[0][1], r[0][2], r[0][3], EmpireKit.MAIN, mid)
	m.quad(r[n][0], r[n][1], r[n][2], r[n][3], EmpireKit.MAIN, mid)
	_grp(m)


## A cargo hatch's hole (its lay "hatch" {z0, z1, y0, y1, x}) stopped up for the hull's solid (CosmosHullGrid): a box's
## triangles over it, a little out past its rim all round and in through the curve of the skin about it.
static func _seal_box(hc: Dictionary) -> PackedVector3Array:
	var lo := Vector3(float(hc.get("xs", float(hc["x"]) - 0.6)) - 0.6, float(hc["y0"]) - 0.3, float(hc["z0"]) - 0.3)
	var hi := Vector3(float(hc["x"]) + HATCH_LEAF_T, float(hc["y1"]) + 0.3, float(hc["z1"]) + 0.3)
	var c: Array = []
	for i in 8:
		c.append(Vector3(hi.x if i & 1 else lo.x, hi.y if i & 2 else lo.y, hi.z if i & 4 else lo.z))
	var out := PackedVector3Array()
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		out.append_array([c[f[0]], c[f[1]], c[f[2]], c[f[0]], c[f[2]], c[f[3]]])
	return out


# --- The build's properties (EmpireHulls.PROPS) on what every design shares --------------------------

## The sections `secs` ([z, half width, top, bottom, middle, upper squareness, lower squareness], unit space) as the
## frame's properties shape them: its width and height, its nose and tail stretched and tapered, its belly, its
## spine raised, its halves squarer or rounder. At the defaults: the very same numbers.
static func _shaped(d: Design, secs: Array) -> Array:
	var fw := float(d.p("frame_width"))
	var fh := float(d.p("frame_height"))
	var nl := float(d.p("nose_length"))
	var tl := float(d.p("tail_length"))
	var nt := float(d.p("nose_taper"))
	var tt := float(d.p("tail_taper"))
	var bd := float(d.p("belly_depth"))
	var sl := float(d.p("spine_lift", 0.0))
	var ts := float(d.p("top_squareness"))
	var ks := float(d.p("keel_squareness"))
	var hr := float(d.p("headroom", 0.0)) / d.S   # (the insides' wants: the hull grown round them)
	var bm := float(d.p("beam", 0.0)) / d.S
	if fw == 1.0 and fh == 1.0 and nl == 1.0 and tl == 1.0 and nt == 1.0 and tt == 1.0 and bd == 1.0 and sl == 0.0 and ts == 1.0 and ks == 1.0 and hr == 0.0 and bm == 0.0:
		return secs
	var widest := 0.0
	for sec: Array in secs:
		widest = maxf(widest, float(sec[1]))
	var out: Array = []
	for sec: Array in secs:
		var e := sec.duplicate()
		var z := float(sec[0])
		e[0] = z * (nl if z < 0.0 else tl)
		e[1] = float(sec[1]) * fw * (lerpf(1.0, nt, -z) if z < 0.0 else lerpf(1.0, tt, z))
		e[2] = float(sec[2]) * fh
		e[3] = float(sec[3]) * fh * bd
		e[4] = float(sec[4]) + sl
		var room := clampf(float(sec[1]) / maxf(widest, 1e-4), 0.0, 1.0)   # (where there's room inside: its fullest sections)
		e[1] = float(e[1]) + bm * room
		e[2] = float(e[2]) + hr * room
		if sec.size() > 6:
			e[5] = float(sec[5]) * ts
			e[6] = float(sec[6]) * ks
		out.append(e)
	return out


## The paint scheme `zone_of` with the cockpit's glass as its type has it: the design's own; longer, wider, a
## bubble (both); or armoured - no glass, the skin's own paint there.
static func _cockpit(d: Design, zone_of: Callable, n: int) -> Callable:
	var kind := int(d.p("cockpit_type", 0))
	if kind == 0:
		return zone_of
	# (where the design's glass is: its z range and how far round it goes)
	var za := INF
	var zb := -INF
	var fmax := 0.0
	for i in 401:
		var z := -1.0 + i * 0.005
		for k in n / 2 + 1:
			var t := float(k) / n
			if int(zone_of.call(z, t, 0.0)) == -2:
				za = minf(za, z)
				zb = maxf(zb, z)
				fmax = maxf(fmax, t + 0.5 / n)
	if za > zb:
		return zone_of
	var c := (za + zb) * 0.5
	var half := (zb - za) * 0.5 * (1.7 if kind in [1, 3] else 1.0)
	var wide := fmax * (1.6 if kind in [2, 3] else 1.0)
	var beyond := minf(fmax + 1.0 / n, 0.5)
	return func(z: float, t: float, y: float) -> int:
		var f := t if t <= 0.5 else 1.0 - t
		if kind == 4:
			var zn := int(zone_of.call(z, t, y))
			return zn if zn != -2 else int(zone_of.call(z, beyond, y))
		if absf(z - c) <= half and f < wide:
			return -2
		var zn2 := int(zone_of.call(z, t, y))
		return zn2 if zn2 != -2 else int(zone_of.call(z, beyond, y))


## The paint scheme `zone_of` as the whole ship's paint has it: the empire's own, plain, banded, dark (glass and
## holes as they were).
static func _painted(d: Design, zone_of: Callable) -> Callable:
	var kind := int(d.p("paint_scheme", 0))
	if kind == 0:
		return zone_of
	return func(z: float, t: float, y: float) -> int:
		var zn := int(zone_of.call(z, t, y))
		if zn < 0:
			return zn
		match kind:
			1: return EmpireKit.MAIN
			2: return EmpireKit.MAIN if int(floor(z * 8.0)) % 2 == 0 else EmpireKit.ACCENT
		return EmpireKit.IRON


# --- Hull shapes, engine clusters, outrigger pods ------------------------------------------------------

## The kinds of hull a fuselage is lofted in (`body`): "round" an oval tube; "lens" flat and wide (a manta's, a disc's:
## a low rounded body, a thin rim drawn out round its flanks to a sharp edge - RIMS); "box" a broad barrel (since 2026-12-23: squared before; a hauler's spine of
## containers, a block of stone); "facet" angular (a ridge along its back, flat sloping sides, a flat keel - its faces
## cut flat); "bulb" near spherical (a pod, an amphora, a beehive tomb: round every way, a short nose); "wedge" a flat
## delta (a ridged body widening aft, its rim drawn out to a delta's sharp edges). Each a design's main body - its rooms
## fitted inside it (TraderInteriorLook: standing room under its skin, its flanks near upright at a man's height).
const PROFILES := ["round", "lens", "box", "facet", "bulb", "wedge"]
## Each kind's sections for a small ship (unit space: [z, half width, top, bottom, middle, how square its upper half,
## its lower half]) - a big one's are these made wider and taller (BIG_GROW: half width, top, bottom).
const BODIES := {
	"round": [[-1.0, 0.012, 0.0, -0.022, -0.01, 2.2, 2.2], [-0.9, 0.042, 0.03, -0.05, -0.01, 2.4, 2.4], [-0.7, 0.088, 0.088, -0.092, 0.0, 3.0, 3.0],
		[-0.42, 0.126, 0.134, -0.114, 0.01, 3.0, 3.0], [0.1, 0.142, 0.138, -0.118, 0.01, 3.0, 3.0], [0.55, 0.13, 0.132, -0.114, 0.01, 3.0, 3.0],
		[0.8, 0.1, 0.12, -0.108, 0.01, 3.0, 3.0]],
	"lens": [[-1.0, 0.02, 0.006, -0.02, -0.01, 2.0, 2.0], [-0.88, 0.075, 0.045, -0.055, -0.005, 2.2, 2.4], [-0.66, 0.15, 0.1, -0.094, 0.0, 2.5, 2.8],
		[-0.36, 0.2, 0.135, -0.114, 0.01, 2.6, 3.0], [0.1, 0.22, 0.142, -0.12, 0.01, 2.6, 3.0], [0.5, 0.2, 0.136, -0.116, 0.01, 2.6, 3.0],
		[0.8, 0.15, 0.124, -0.11, 0.01, 2.6, 3.0]],
	"box": [[-1.0, 0.02, 0.0, -0.05, -0.025, 2.0, 2.2], [-0.9, 0.088, 0.056, -0.1, -0.02, 2.4, 3.2], [-0.74, 0.14, 0.114, -0.12, 0.0, 2.9, 4.0],
		[-0.42, 0.164, 0.152, -0.126, 0.01, 3.0, 4.4], [0.1, 0.177, 0.162, -0.13, 0.01, 3.0, 4.4], [0.52, 0.167, 0.152, -0.126, 0.01, 3.2, 4.6],
		[0.8, 0.144, 0.138, -0.117, 0.01, 3.6, 4.8]],
	"facet": [[-1.0, 0.02, 0.012, -0.035, -0.02, 1.4, 2.0], [-0.88, 0.07, 0.095, -0.085, -0.015, 1.75, 3.5], [-0.66, 0.145, 0.185, -0.115, 0.0, 1.75, 4.5],
		[-0.36, 0.185, 0.24, -0.12, 0.01, 1.75, 4.5], [0.1, 0.195, 0.247, -0.122, 0.01, 1.75, 4.5], [0.55, 0.175, 0.237, -0.118, 0.01, 1.75, 4.5],
		[0.8, 0.14, 0.21, -0.11, 0.01, 1.8, 4.0]],
	"bulb": [[-1.0, 0.02, 0.02, -0.02, 0.0, 2.0, 2.0], [-0.92, 0.1, 0.1, -0.09, 0.0, 2.0, 2.0], [-0.76, 0.19, 0.19, -0.17, 0.01, 2.0, 2.0],
		[-0.5, 0.26, 0.26, -0.22, 0.01, 2.0, 2.2], [-0.15, 0.28, 0.28, -0.23, 0.01, 2.0, 2.4], [0.25, 0.25, 0.25, -0.21, 0.01, 2.0, 2.6],
		[0.58, 0.18, 0.19, -0.16, 0.01, 2.2, 2.8], [0.8, 0.12, 0.135, -0.116, 0.01, 2.4, 3.0]],
	"wedge": [[-1.0, 0.012, 0.01, -0.012, 0.0, 1.5, 2.0], [-0.85, 0.06, 0.095, -0.055, 0.0, 1.75, 2.5], [-0.6, 0.12, 0.165, -0.094, 0.005, 1.75, 3.0],
		[-0.3, 0.17, 0.225, -0.116, 0.01, 1.75, 3.5], [0.1, 0.2, 0.237, -0.12, 0.01, 1.75, 3.5], [0.5, 0.22, 0.229, -0.116, 0.01, 1.8, 3.5],
		[0.8, 0.21, 0.205, -0.108, 0.01, 1.85, 3.0]],
}
## The flat kinds' rims (`rim`): how far out past the skin (x the ship's half length) along it ([z, out]... unit space) -
## a disc's edge round a lens, a delta's widening aft.
const RIMS := {
	"lens": [[-0.9, 0.0], [-0.7, 0.06], [-0.4, 0.13], [0.0, 0.16], [0.4, 0.14], [0.66, 0.08], [0.8, 0.0]],
	"wedge": [[-0.9, 0.0], [-0.6, 0.05], [-0.3, 0.1], [0.1, 0.16], [0.5, 0.2], [0.72, 0.2], [0.8, 0.12]],
}
const BIG_GROW := [1.55, 1.13, 1.1]
## The kinds lofted with cut faces (flat shading, fewer points round): their ring.
const FACETED := {"facet": 16, "wedge": 16}


## A body of kind `kind` (PROFILES) - its sections (unit space), small or `big`; `w`, `hh` its width and height (x the
## kind's), `nose` how far forward its full sections reach (under 1: blunter - the sections ahead of the middle drawn
## back toward it; over 1: finer).
static func body(kind: String, big: bool, w := 1.0, hh := 1.0, nose := 1.0) -> Array:
	var src: Array = BODIES.get(kind, BODIES["round"])
	var out: Array = []
	for s: Array in src:
		var e := s.duplicate()
		var z := float(s[0])
		if nose != 1.0 and z < 0.0 and z > -1.0:   # (the forward sections drawn on along the nose: a blunt bow, a fine one)
			e[0] = -pow(-z, nose)
		e[1] = float(s[1]) * w * (BIG_GROW[0] if big else 1.0)
		e[2] = float(s[2]) * hh * (BIG_GROW[1] if big else 1.0)
		e[3] = float(s[3]) * hh * (BIG_GROW[2] if big else 1.0)
		out.append(e)
	return out


## The fuselage's options for a body of kind `kind`: faceted kinds' fewer points and flat faces.
static func body_opts(kind: String, opts := {}) -> Dictionary:
	var o := opts.duplicate()
	if FACETED.has(kind):
		o["ring"] = int(o.get("ring", FACETED[kind]))   # (smooth since 2026-12-23 - the user: curved, never all flat faces)
	return o


## A cluster of main engines - `n` of them round `c` (x, y: the cluster's middle, m), laid out as `how` says: "row"
## (side by side), "stack" (one over another), "grid" (two rows), "ring" (round its middle), "tri" (one over a pair - a
## triangle; more: a ring), "fan" (a row bowed down at its ends). Their places, `r` their radius: [Vector2...].
static func cluster(how: String, n: int, c: Vector2, r: float) -> Array:
	var gap := r * 2.25
	var out: Array = []
	match how:
		"stack":
			for i in n:
				out.append(c + Vector2(0, (i - (n - 1) * 0.5) * gap))
		"grid":
			var cols := int(ceil(n / 2.0))
			for i in n:
				var row := i / cols
				var col := i % cols
				var in_row := cols if row == 0 else n - cols
				out.append(c + Vector2((col - (in_row - 1) * 0.5) * gap, (0.5 - row) * gap))
		"ring", "tri":
			if n <= 2:
				return cluster("row", n, c, r)
			var R := gap * 0.5 / sin(PI / n)
			for i in n:
				var a := TAU * i / n
				out.append(c + Vector2(sin(a), cos(a)) * R)
		"fan":
			for i in n:
				var f := (i - (n - 1) * 0.5)
				out.append(c + Vector2(f * gap, -absf(f) * absf(f) * gap * 0.18))
		_:
			for i in n:
				out.append(c + Vector2((i - (n - 1) * 0.5) * gap, 0))
	return out


## An outrigger engine pod: a long nacelle from z0 (its front - a lit intake cap) to z1 (its nozzle), its axis through
## (x, y), radius r - a cowl in `zone` banded in `band`, a ribbed radiator along its after half, the nozzle's lit throat.
## Held off the hull on pylons (the design's: EmpireHulls). An engine of the layout (its glow) and a pod ("pods").
static func pod(d: Design, x: float, y: float, z0: float, z1: float, r: float, zone: int, band := EmpireKit.ACCENT, tone := EmpireKit.LAMP_BLUE) -> void:
	var was := d.cur
	r *= float(d.p("engine_size"))
	x += signf(x) * float(d.p("mirror_gap", 0.0)) * d.S
	var L := z1 - z0
	var eid := "engines#%d" % (d.lay["engines"] as Array).size()
	d.use(eid)
	d.joint("hull", eid, Vector3(x, y, z0), Vector3.BACK, Vector3.UP)
	var m := d.core
	var seg := int(d.p("engine_sides", 20))
	# (the front: a lit cap in a gold ring - its intake glowing)
	lathe(m, x, y, [[z0, 0.0, EmpireKit.LAMP], [z0 + L * 0.015, r * 0.55, EmpireKit.LAMP], [z0 + L * 0.045, r * 0.86, EmpireKit.LAMP],
		[z0 + L * 0.06, r * 0.9, EmpireKit.GOLD], [z0 + L * 0.075, r * 1.02, EmpireKit.GOLD], [z0 + L * 0.09, r * 1.0, zone]], seg, tone)
	# (the cowl: long, a band, a waist, the radiator's ribs, the nozzle)
	var prof: Array = [[z0 + L * 0.09, r * 1.0, zone], [z0 + L * 0.3, r * 1.0, zone], [z0 + L * 0.3, r * 1.04, band], [z0 + L * 0.36, r * 1.04, band],
		[z0 + L * 0.36, r * 0.96, zone], [z0 + L * 0.52, r * 0.92, zone]]
	var ribs := 6
	for k in ribs:
		var za := z0 + L * (0.52 + 0.3 * k / ribs)
		var zb := z0 + L * (0.52 + 0.3 * (k + 0.55) / ribs)
		prof.append_array([[za, r * 1.02, EmpireKit.STEEL], [zb, r * 1.02, EmpireKit.STEEL], [zb, r * 0.93, EmpireKit.IRON], [z0 + L * (0.52 + 0.3 * (k + 1) / ribs), r * 0.93, EmpireKit.IRON]])
	prof.append_array([[z0 + L * 0.84, r * 1.0, zone], [z1 - L * 0.06, r * 1.0, zone], [z1 - L * 0.05, r * 0.95, EmpireKit.IRON], [z1, r * 0.86, EmpireKit.IRON],
		[z1, r * 0.74, EmpireKit.IRON], [z1 - L * 0.05, r * 0.5, EmpireKit.IRON], [z1 - L * 0.055, r * 0.44, EmpireKit.LAMP], [z1 - L * 0.06, r * 0.38, EmpireKit.IRON], [z1 - L * 0.07, 0.0, EmpireKit.IRON]])
	lathe(m, x, y, prof, seg, EmpireKit.LAMP_BLUE)
	# (fins along its back and belly, aft: its radiators)
	for sy in [-1.0, 1.0]:
		m.box(Vector3(r * 0.06, r * 0.5, L * 0.22), Transform3D(Basis.IDENTITY, Vector3(x, y + sy * r * 1.15, z0 + L * 0.66)), EmpireKit.IRON)
	(d.lay["engines"] as Array).append([x, y, z1 - L * 0.04, r * 0.8])
	if not d.lay.has("pods"):
		d.lay["pods"] = []
	(d.lay["pods"] as Array).append([Vector3(x, y, z0), Vector3(x, y, z1), r])
	d.use(was)


## A flat kind's rim (RIMS: `kind`'s, or `prof` - [[z, out]...] unit space): a thin blade drawn out of both flanks at
## height `y` (m; INF its widest line), `t` thick at its root (m) thinning to a sharp edge, its root a little into the
## skin - the ship's flat silhouette round a body with standing room inside. `skip`: [[z from, z to]...] (m) where it's
## left off (a cargo hatch's way). `ids`: each flank's a part of its own ([right's, left's]; [] as drawn).
static func rim(d: Design, h: Hull, kind: String, k: float, t: float, zone: int, edge: int, y := INF, skip := [], ids := [], prof := []) -> void:
	var src: Array = prof if not prof.is_empty() else RIMS.get(kind, [])
	if src.is_empty() or k <= 0.0:
		return
	var was := d.cur
	var runs: Array = [[]]
	var n := 40
	var za := float(src[0][0]) * d.S
	var zb := float(src[src.size() - 1][0]) * d.S
	for i in n + 1:
		var z := lerpf(za, zb, float(i) / n)
		var out := 0.0
		for j in src.size() - 1:
			var a: Array = src[j]
			var b: Array = src[j + 1]
			if z >= float(a[0]) * d.S and z <= float(b[0]) * d.S:
				var f := smoothstep(0.0, 1.0, (z - float(a[0]) * d.S) / maxf((float(b[0]) - float(a[0])) * d.S, 1e-4))
				out = lerpf(float(a[1]), float(b[1]), f) * d.S * k
		var off := false
		for sk: Array in skip:
			if z > float(sk[0]) and z < float(sk[1]):
				off = true
			else:   # (drawn in to a point either side of it, not cut square)
				out *= smoothstep(0.0, 0.14 * d.S, minf(absf(z - float(sk[0])), absf(z - float(sk[1]))))
		if off:
			if not (runs.back() as Array).is_empty():
				runs.append([])
			continue
		var s := h.sec(z)
		var yy := float(s["mid"]) if y == INF else clampf(y, float(s["bot"]) + 0.05, float(s["top"]) - 0.05)
		var x0 := h.hw_at(z, yy)
		var root := minf(t * 0.6, 0.25)   # (into the skin)
		var w := maxf(out, 0.02) + root
		(runs.back() as Array).append([Vector3(x0 - root + w * 0.5, yy, z), Vector3(w * 0.5, 0, 0), t * clampf(out / maxf(0.05 * d.S * k, 0.01), 0.25, 1.0)])
	for side in [1.0, -1.0]:
		if not ids.is_empty():
			d.use(ids[0 if side > 0.0 else 1])
		for r: Array in runs:
			if r.size() < 2:
				continue
			blade(d.core, r if side > 0.0 else mirrored(r), zone, edge, [], 0.8)
	d.use(was)
