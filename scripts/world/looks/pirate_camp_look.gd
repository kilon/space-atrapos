extends RefCounted
## The pirate camps' props as ECurve objects (the construction kit, ec_kit.gd): `build(seed, params) -> {"model": ECM,
## "size": Vector3}`, params "kind" picks the piece - tent, shack, crate, barrels, rock, mast, fire, rack, lean_to, loot,
## stakes (one lashed palisade segment), gatepost. A raiders' outpost made of salvaged technology: pressurised hab domes,
## prefab hab blocks of mismatched hull plate, cargo containers and fuel cells, a comms mast, a power-core heater, charging
## racks, a repair bay, stacked wreck salvage; the palisade (stakes, gate) stays lashed timber.
## Pieces stand on y = 0 (their ground), the door / front on +Z, in metres. Materials: pirate.* (ec_materials._pirate) and
## the pirates' empire zones (empire.main plate, empire.iron, empire.steel, empire.accent), drawn with the "pirates" palette
## (PALETTE_NAME). Every face a quad; no placement, saving or per-frame work here - the director (pirate_director.gd) places
## them and keeps their meshes (`nodes_for`, `signature`). No class_name: loaded by path.

const K := preload("res://scripts/world/ecurve/ec_kit.gd")
const ECB := preload("res://scripts/world/ecurve/ec_build.gd")

const VERSION := 13                      # (bumped when a piece's look changes: standing camps rebuild their props)
const PALETTE_NAME := "pirates"
const LAYERS := [["body", "Camp piece"]]
const KINDS := ["tent", "shack", "crate", "barrels", "rock", "mast", "fire", "rack", "lean_to", "loot", "stakes", "gatepost", "gate", "lamp_post", "barrier", "generator", "cable"]
const VARIANTS := {"tent": 3, "shack": 3, "crate": 5, "barrels": 2, "rock": 3, "mast": 1, "fire": 1, "rack": 2, "lean_to": 2,
	"loot": 2, "stakes": 2, "gatepost": 1, "gate": 1, "lamp_post": 2, "barrier": 2, "generator": 2, "cable": 2}
const JOBS_AT_ONCE := 2
const STAKE_LEN := 2.7                  # m: one palisade segment's length
const FOOT_DEEP := 1.5                  # m the palisade's footings and posts go down into the ground (the far ground, drawn coarser, dips)
const GATE_LEN := 3.0                   # m: a gate leaf's width as made (stretched to half its gap)
const GATE_H := 2.7                     # m: its height
const SELF := "res://scripts/world/looks/pirate_camp_look.gd"

# materials (ids in ec_materials)
const WOOD := "pirate.wood"
const PLANK := "pirate.plank"
const HIDE := "pirate.hide"
const DYED := "pirate.dyed"
const CANVAS := "pirate.canvas"
const ROPE := "pirate.rope"
const STONE := "pirate.stone"
const CHAR := "pirate.char"
const DARK := "pirate.dark"
const RUST := "pirate.rust"
const BRONZE := "pirate.bronze"
const FLAG := "pirate.flag"
const LAMP := "pirate.lamp"
const EMBER := "pirate.ember"
const FLAME := "pirate.flame"
const STEW := "pirate.stew"
const LANTERN := "pirate.lantern"
const BEAM := "pirate.beam"
const PANEL := "pirate.panel"
const HAZARD := "pirate.hazard"
const SCREEN := "pirate.screen"
const CORE := "pirate.core"
const PLATE := "empire.main"
const IRON := "empire.iron"
const STEEL := "empire.steel"
const RED := "empire.accent"
const CANR := "pirate.canvas_red"       # (the camp's red sailcloth)
const BANNER := "pirate.banner_uv"         # (red cloth with the white skull-in-a-ring emblem)
const STEELR := "pirate.steel"          # (rusted structural steel)
const CONC := "pirate.concrete"
const CONCR := "pirate.concrete_red"    # (concrete with red diagonal hazard stripes)
const MESH := "pirate.mesh"             # (chain-link)
const GLASS := "pirate.glass"
const GUN := "pirate.gunmetal"
const SHEET := "pirate.sheet"           # (corrugated sheet, bare and rust-streaked)
const SHEETR := "pirate.sheet_red"      # (the same, its red paint flaking)
const BLADE := "pirate.blade"           # (barbed wire: bright steel)


## params: kind (one of KINDS), r (the layout's radius for the piece), len (stakes), variant (0..VARIANTS-1, default by seed).
static func build(seed: int, params := {}) -> Dictionary:
	var kind := str(params.get("kind", "crate"))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 13
	var v := int(params.get("variant", seed % int(VARIANTS.get(kind, 1))))
	var M := K.start("pirate_" + kind, LAYERS)
	var sol := []
	var size := Vector3.ONE
	match kind:
		"tent": size = _tent(rng, float(params.get("r", 3.4)), v)
		"shack": size = _shack(rng, sol, float(params.get("r", 2.8)), v)
		"crate": size = _crate(rng, float(params.get("r", 0.9)), v)
		"barrels": size = _barrels(rng, v)
		"rock": size = _rock_pile(rng, float(params.get("r", 1.6)), v)
		"mast": size = _mast(rng, sol)
		"fire": size = _fire(rng, sol)
		"rack": size = _rack(rng, v)
		"lean_to": size = _lean_to(rng, sol, v)
		"loot": size = _loot(rng, v)
		"stakes": size = _stakes(rng, float(params.get("len", STAKE_LEN)), v)
		"gatepost": size = _gatepost(rng)
		"gate": size = _gate(rng)
		"lamp_post": size = _lamp_post(rng, sol, v)
		"barrier": size = _barrier(rng, v)
		"generator": size = _generator(rng, v)
		"cable": size = _cable(rng, v)
	var boxes := []
	var lights := []
	for e: Array in sol:
		if e[0] is Vector2:
			boxes.append(e)
		else:
			lights.append([e[1], e[2], e[3], e[4]])
	return {"model": K.finish(M), "size": size, "solids": boxes, "lights": lights}


# --- the director's side: what a camp needs, its signature, the meshes made once ---------------------------------

## A number that changes when this file does (or VERSION): a camp stands by it; a stale one rebuilds its props.
static func signature() -> String:
	return "%d:%d" % [VERSION, FileAccess.get_modified_time(SELF) if FileAccess.file_exists(SELF) else 0]


## The shared meshes: Engine meta "pirate_camp_meshes" {"<sig>|<kind>|<variant>": {"body": ArrayMesh, "size": Vector3}}.
static func _store() -> Dictionary:
	if not Engine.has_meta("pirate_camp_meshes"):
		Engine.set_meta("pirate_camp_meshes", {})
	return Engine.get_meta("pirate_camp_meshes")


static func key_of(kind: String, variant: int) -> String:
	return "%s|%s|%d" % [signature(), kind, variant]


static func variant_of(kind: String, at: Vector3) -> int:
	return absi(hash(Vector2i(roundi(at.x * 4.0), roundi(at.z * 4.0)))) % int(VARIANTS.get(kind, 1))


## Whether a piece's mesh is made. get_piece gives {"body", "size"} (or {}).
static func has_piece(kind: String, variant: int) -> bool:
	return _store().has(key_of(kind, variant))


static func get_piece(kind: String, variant: int) -> Dictionary:
	return _store().get(key_of(kind, variant), {})


## Makes progress on the missing pieces (once a frame is plenty): finished jobs' meshes taken into the store, new builds started
## on workers - at most JOBS_AT_ONCE running, so a camp's seventeen never crowd the pool. Returns how many are still to be made.
static func pump(wanted: Array) -> int:
	var pending := Engine.get_meta("pirate_camp_jobs", {}) as Dictionary
	var running := 0
	for k in pending:
		if not ECB.done(pending[k]):
			running += 1
	var left := 0
	var seen := {}
	for w in wanted:
		var kind: String = w[0]
		var variant: int = w[1]
		var key := key_of(kind, variant)
		if seen.has(key) or _store().has(key):
			continue
		seen[key] = true
		if pending.has(key):
			if collect({"job": pending[key], "key": key}):
				continue
			left += 1
		elif running < JOBS_AT_ONCE:
			pending[key] = ECB.build(load(SELF), variant * 31 + 5 + kind.hash() % 1000, {"kind": kind, "variant": variant, "r": _r_of(kind)},
				{}, {"asset": "pirate_camp", "threads": false})
			running += 1
			left += 1
		else:
			left += 1
	Engine.set_meta("pirate_camp_jobs", pending)
	return left


## (The title - CosmosWarm) Every piece made ahead, one after another on one worker, so no camp makes them as you come within
## sight of it - a first game's were built while you walked and fought near one, a fifth of its frame rate gone. A camp met
## before they're all made waits for the ones it needs (pump).
static func warm() -> void:
	if Engine.has_meta("pirate_camp_warm"):
		return
	Engine.set_meta("pirate_camp_warm", true)
	var pending := Engine.get_meta("pirate_camp_jobs", {}) as Dictionary
	var todo: Array = []
	for kind: String in KINDS:
		for v in int(VARIANTS[kind]):
			var key := key_of(kind, v)
			if pending.has(key) or _store().has(key):
				continue
			var job := {"state": "running", "error": "", "result": {}, "task": -1, "us": 0, "waited": true}   # (as ECB.build's)
			pending[key] = job
			todo.append([job, v * 31 + 5 + kind.hash() % 1000, {"kind": kind, "variant": v, "r": _r_of(kind)}])
	Engine.set_meta("pirate_camp_jobs", pending)
	var look: GDScript = load(SELF)
	Engine.set_meta("pirate_camp_warm_job", Jobs.add(func():
		for e: Array in todo:
			ECB._work(e[0], look, e[1], e[2], {}, {"asset": "pirate_camp", "threads": false}), false, "pirate camps"))


## [made, of] of warm()'s pieces (TitleWork's bar).
static func warm_progress() -> Vector2i:
	if not Engine.has_meta("pirate_camp_warm_job") or Jobs.done(int(Engine.get_meta("pirate_camp_warm_job"))):
		return Vector2i.ZERO
	var c := Vector2i.ZERO
	for j: Dictionary in (Engine.get_meta("pirate_camp_jobs", {}) as Dictionary).values():
		c += Vector2i(0 if str(j["state"]) == "running" else 1, 1)
	return c


## Takes a finished job's mesh into the store (main thread). Returns true when stored.
static func collect(j: Dictionary) -> bool:
	var job: Dictionary = j["job"]
	if not ECB.done(job):
		return false
	var pending := Engine.get_meta("pirate_camp_jobs", {}) as Dictionary
	pending.erase(j["key"])
	if str(job["state"]) != "done":
		push_error("pirate_camp_look: %s failed: %s" % [j["key"], job["error"]])
		_store()[j["key"]] = {"body": null, "size": Vector3.ONE}
		return true
	var res: Dictionary = job["result"]
	var sz: Variant = (res["extras"] as Dictionary).get("size", Vector3.ONE)
	_store()[j["key"]] = {"body": res["body"], "size": sz, "solids": (res["extras"] as Dictionary).get("solids", []), "lights": (res["extras"] as Dictionary).get("lights", [])}
	return true


## The one material every piece is drawn with.
static func material() -> Material:
	return (load("res://scripts/world/ecurve/ec_materials.gd") as GDScript).call("palette_mat", PALETTE_NAME, "hull")


static func _r_of(kind: String) -> float:
	match kind:
		"tent": return 3.4
		"shack": return 2.8
		"rock": return 1.6
	return 1.0


# --- small helpers -------------------------------------------------------------------------------------------------

static func _m(ids: Array) -> PackedStringArray:
	return PackedStringArray(ids)


static func _yaw(p: Vector3, a := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, a), p)


## The frame centred between a and b, its z along a -> b.
static func _aim(a: Vector3, b: Vector3, roll := 0.0) -> Transform3D:
	var d := (b - a).normalized()
	var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
	var bs := Basis.looking_at(d, up)
	if roll != 0.0:
		bs = bs * Basis(Vector3.BACK, roll)
	return Transform3D(bs, (a + b) * 0.5)


## A square-section beam / plank from a to b: w across, h the other way.
static func bar(id: String, a: Vector3, b: Vector3, w: float, h: float, mat: String, opts := {}) -> Dictionary:
	var o := {"mats": _m([mat]), "level": 0}
	o.merge(opts, true)
	return K.box(id, Vector3(w, h, a.distance_to(b)), _aim(a, b, float(o.get("roll", 0.0))), o)


## A near-vertical beam from a to b: wx across the world X, wz across the world Z.
static func vbar(id: String, a: Vector3, b: Vector3, wx: float, wz: float, mat: String) -> Dictionary:
	return bar(id, a, b, wz, wx, mat)


## A round pole from a to b.
static func pole(id: String, a: Vector3, b: Vector3, r1: float, r2: float, mat: String, seg := 8, level := 1, opts := {}) -> Dictionary:
	var o := {"mats": _m([mat]), "level": level}
	o.merge(opts, true)
	return K.tube(id, a, b, r1, r2, seg, o)


## A lashing: a short fat ring of rope round a pole at `at` (axis `ax`), `len` long.
static func lash(at: Vector3, ax: Vector3, r: float, len := 0.1) -> Dictionary:
	var a := at - ax.normalized() * len * 0.5
	var b := at + ax.normalized() * len * 0.5
	return K.tube("lash", a, b, r + 0.016, r + 0.016, 8, {"mats": _m([ROPE]), "level": 0, "caps": "open"})


## A rope: a thin round strand through `pts` (sagging by `sag` in the middle).
static func rope(pts: Array, r := 0.014, sag := 0.0, mat := ROPE, closed := false) -> Dictionary:
	var path := PackedVector3Array()
	var n := pts.size()
	var steps := 6
	if n == 2:
		for i in steps + 1:
			var t := float(i) / steps
			var q: Vector3 = (pts[0] as Vector3).lerp(pts[1], t)
			q.y -= sag * 4.0 * t * (1.0 - t)
			path.append(q)
	else:
		for q in pts:
			path.append(q)
	var prof := PackedVector2Array([Vector2(r, 0), Vector2(0, r), Vector2(-r, 0), Vector2(0, -r)])
	return K.sweep("rope", prof, path, {"mats": _m([mat]), "level": 0, "caps": "open", "closed": closed})


## A lumpy ring-loft stone at `at`: radii jittered, scaled by `sz`, `flat` the height share.
static func lump(at: Vector3, sz: Vector3, rng: RandomNumberGenerator, mat := STONE, n := 8, level := 1, tilt := 0.0) -> Dictionary:
	var secs := []
	var prof := [[-0.5, 0.55], [-0.28, 0.95], [0.1, 1.0], [0.38, 0.72], [0.5, 0.3]]
	var jit := []
	for j in n:
		jit.append(rng.randf_range(0.82, 1.14))
	for k in prof.size():
		var ring := PackedVector3Array()
		for j in n:
			var a := TAU * j / n
			var rr: float = float(prof[k][1]) * float(jit[j]) * (1.0 + rng.randf_range(-0.05, 0.05))
			ring.append(Vector3(cos(a) * sz.x * 0.5 * rr, float(prof[k][0]) * sz.y, sin(a) * sz.z * 0.5 * rr))
		secs.append(ring)
	var o := K.loft("lump", secs, {"mats": _m([mat]), "level": level, "caps": "quad"})
	K.place(o, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, tilt), at + Vector3(0, sz.y * 0.5, 0)))
	return o


## A thick cloth strip (rows along `along`): top edge from `p`, hanging `down` for `h` (tapering by `taper` to the far end),
## waving in `wave`. Closed (a thin slab) so it shows from both sides.
static func cloth(id: String, p: Vector3, along: Vector3, down: Vector3, len: float, h: float, mat: String, rows := 4,
		wave := 0.1, taper := 0.0, th := 0.02, phase := 0.0, level := 1) -> Dictionary:
	var secs := []
	var n := along.cross(down).normalized()
	for i in rows + 1:
		var t := float(i) / rows
		var top := p + along * (len * t) + n * (sin(t * 5.0 + phase) * wave * t)
		var bot := top + down * (h * (1.0 - taper * t))
		var nn := n + along * (cos(t * 5.0 + phase) * wave * 0.4)
		nn = nn.normalized()
		secs.append(PackedVector3Array([top + nn * th, top - nn * th, bot - nn * th, bot + nn * th]))
	return K.loft(id, secs, {"mats": _m([mat]), "level": level, "caps": "quad"})


## A corrugated sheet from a to b (its slope), `width` across (the horizontal `across`), waves along the width.
static func corrugated(a: Vector3, b: Vector3, width: float, across: Vector3, mat := PLATE, waves := 4, th := 0.03, amp := 0.045) -> Dictionary:
	var ax := (b - a).normalized()
	var nrm := across.cross(ax).normalized()
	if nrm.y < 0.0:
		nrm = -nrm
	var m := waves * 4
	var secs := []
	for end in [a, b]:
		var ring := PackedVector3Array()
		for i in m + 1:
			var x := width * (float(i) / m - 0.5)
			ring.append(end + across * x + nrm * (sin(TAU * waves * i / m) * amp + th))
		for i in range(m, -1, -1):
			var x := width * (float(i) / m - 0.5)
			ring.append(end + across * x + nrm * (sin(TAU * waves * i / m) * amp))
		secs.append(ring)
	return K.loft("sheet", secs, {"mats": _m([mat]), "level": 0, "caps": "quad", "cap_a": 1})   # (its ends a strip of quads, no grid)


## A bolt head (small round) at `at`, facing `n`.
static func bolt(at: Vector3, n: Vector3, r := 0.03) -> Dictionary:
	return K.tube("bolt", at, at + n * r * 0.9, r, r * 0.8, 4, {"mats": _m([STEEL]), "level": 0})


## A panel flush on a surface with the corners a, b, c, d (any order of winding: it is put to face `out`).
static func patch(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, thick: float, mat: String) -> Dictionary:
	var f := (b - a).cross(c - b)
	if f.dot(out) < 0.0:
		return K.panel("patch", a, d, c, b, thick, {"mats": _m([mat]), "level": 0})
	return K.panel("patch", a, b, c, d, thick, {"mats": _m([mat]), "level": 0})


static func _circle(r: float, n := 8) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(Vector2(cos(a) * r, sin(a) * r))
	return out



# --- sci-fi helpers (VERSION 4) ----------------------------------------------------------------------------------

## A box centred at c, yawed; `rnd` > 0 rounds its edges (level 1).
static func hbox(id: String, c: Vector3, size: Vector3, mat: String, yaw := 0.0, rnd := 0.0) -> Dictionary:
	return K.box(id, size, Transform3D(Basis(Vector3.UP, yaw), c), {"mats": _m([mat]), "level": 1 if rnd > 0.0 else 0, "round": rnd})


## A box in the frame xf: c and size in xf's own space.
static func xbox(id: String, xf: Transform3D, c: Vector3, size: Vector3, mat: String, rnd := 0.0) -> Dictionary:
	return K.box(id, size, Transform3D(xf.basis, xf * c), {"mats": _m([mat]), "level": 1 if rnd > 0.0 else 0, "round": rnd})


## A box with its edges cut off flat (`ch` m; `ends`: the top's and the foot's edges too), in the frame xf: cast and folded metal.
static func _cb(id: String, xf: Transform3D, c: Vector3, size: Vector3, mat: String, ch := 0.04, ends := true) -> Dictionary:
	var secs := []
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	ch = minf(ch, minf(hx, minf(hy, hz)) * 0.8)
	for q in ([[-hy, ch], [-hy + ch, 0.0], [hy - ch, 0.0], [hy, ch]] if ends else [[-hy, 0.0], [hy, 0.0]]):
		var y: float = q[0]
		var x := hx - float(q[1])
		var z := hz - float(q[1])
		var ring := PackedVector3Array()
		for r in [[-x + ch, -z], [x - ch, -z], [x, -z + ch], [x, z - ch], [x - ch, z], [-x + ch, z], [-x, z - ch], [-x, -z + ch]]:
			ring.append(xf * (c + Vector3(float(r[0]), y, float(r[1]))))
		secs.append(ring)
	var o := K.loft(id, secs, {"mats": _m([mat]), "level": 0, "caps": "quad"})
	K._all_sharp(o)
	return o


## A camp post at x, z from y0 to y1, w thick (solid): a bolted foot plate, a clamp part way up, a collar under its head and its
## tube standing on above it - everything here is hung from what stands tall.
static func _post(sol: Array, x: float, z: float, y0: float, y1: float, w: float, over := 0.5) -> void:
	_sb(sol, "post", Vector3(x, (y0 + y1) * 0.5, z), Vector3(w, y1 - y0, w), STEELR)
	hbox("post_plate", Vector3(x, y0 + 0.03, z), Vector3(w * 2.6, 0.06, w * 2.6), GUN)
	_cb("post_shoe", Transform3D(), Vector3(x, y0 + 0.2, z), Vector3(w * 1.6, 0.3, w * 1.6), GUN, 0.03, false)
	hbox("post_clamp", Vector3(x, lerpf(y0, y1, 0.55), z), Vector3(w * 1.5, 0.09, w * 1.5), GUN)
	_cb("post_collar", Transform3D(), Vector3(x, y1 - 0.12, z), Vector3(w * 1.8, 0.22, w * 1.8), GUN, 0.03, false)
	if over > 0.0:
		pipe(Vector3(x, y1, z), Vector3(x, y1 + over, z), w * 0.3)
		hbox("post_cap", Vector3(x, y1 + over, z), Vector3(w * 0.8, 0.05, w * 0.8), GUN)


## A caged lamp hung from p on a short cable.
static func _hang(p: Vector3, drop := 0.35) -> void:
	pipe(p, p - Vector3(0, drop, 0), 0.012, CHAR)
	var c := p - Vector3(0, drop + 0.14, 0)
	hbox("lamp_top", c + Vector3(0, 0.13, 0), Vector3(0.2, 0.05, 0.2), GUN)
	hbox("lamp_glow", c, Vector3(0.12, 0.2, 0.12), BEAM)
	hbox("lamp_foot", c - Vector3(0, 0.12, 0), Vector3(0.17, 0.035, 0.17), GUN)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			pipe(c + Vector3(sx * 0.075, -0.11, sz * 0.075), c + Vector3(sx * 0.075, 0.12, sz * 0.075), 0.01, GUN)


## What lies about on a bench: cases, cans, bottles, cells, tools, a coil of wire - along x, `w` wide, `d` deep, on c.
static func _clutter(rng: RandomNumberGenerator, c: Vector3, w: float, d: float) -> void:
	var x := -w * 0.5 + 0.12
	while x < w * 0.5 - 0.1:
		var q := c + Vector3(x, 0, rng.randf_range(-0.5, 0.5) * maxf(d - 0.25, 0.0))
		match rng.randi() % 8:
			0, 1:
				hbox("case", q + Vector3(0, 0.08, 0), Vector3(rng.randf_range(0.2, 0.36), 0.16, 0.2), [GUN, STEELR, SHEETR, BRONZE][rng.randi() % 4], rng.randf_range(-0.4, 0.4))
				hbox("case_lid", q + Vector3(0, 0.17, 0), Vector3(0.16, 0.03, 0.1), DARK, rng.randf_range(-0.4, 0.4))
			2:
				for k in 3:
					pole("can", q + Vector3(k * 0.1 - 0.1, 0, 0.03 * (k % 2)), q + Vector3(k * 0.1 - 0.1, 0.13 + 0.03 * k, 0.03 * (k % 2)), 0.042, 0.042, [PANEL, RUST, BRONZE][k], 6, 0)
			3:
				for k in 2:
					pole("bottle", q + Vector3(k * 0.11, 0, 0), q + Vector3(k * 0.11, 0.17, 0), 0.04, 0.036, GLASS, 6, 0)
					pole("neck", q + Vector3(k * 0.11, 0.17, 0), q + Vector3(k * 0.11, 0.26, 0), 0.02, 0.014, GLASS, 5, 0)
			4:
				pole("cell", q, q + Vector3(0, 0.2, 0), 0.055, 0.055, PANEL, 7, 0)
				pole("cell_lit", q + Vector3(0, 0.2, 0), q + Vector3(0, 0.23, 0), 0.04, 0.04, CORE, 7, 0)
			5:
				bar("tool", q + Vector3(-0.14, 0.02, 0.03), q + Vector3(0.14, 0.02, -0.04), 0.03, 0.03, IRON)
				hbox("tool_head", q + Vector3(0.14, 0.03, -0.04), Vector3(0.07, 0.05, 0.11), IRON, 0.25)
			6:
				pole("coil", q, q + Vector3(0, 0.09, 0), 0.12, 0.12, CHAR, 8, 0)
				pole("coil_hub", q + Vector3(0, 0.09, 0), q + Vector3(0, 0.11, 0), 0.05, 0.05, STEELR, 6, 0)
			7:
				obox("pad", q + Vector3(0, 0.05, 0), Vector3(0, 0.9, 0.44), Vector3(0.22, 0.15, 0.015), GUN)
				obox("pad_lit", q + Vector3(0, 0.06, 0.006), Vector3(0, 0.9, 0.44), Vector3(0.18, 0.11, 0.01), DISPLAY)
		x += rng.randf_range(0.3, 0.62)


## A wall worked at, x0..x1 on the plane z (facing +z), from y up: framed charts and notices, a shelf of stores, a rail of tools,
## a run of conduit with a fuse box.
static func _wall_kit(rng: RandomNumberGenerator, x0: float, x1: float, y: float, z: float) -> void:
	var o := Vector3.BACK
	pipe(Vector3(x0, y + 1.75, z + 0.04), Vector3(x1, y + 1.75, z + 0.04), 0.025, CHAR)
	var n := maxi(1, int((x1 - x0) / 1.25))
	for i in n:
		var x := lerpf(x0, x1, (i + 0.5) / n)
		match (i + rng.randi() % 2) % 5:
			0:   # (a chart: lines and a mark on pale cloth)
				obox("chart_frame", Vector3(x, y + 1.05, z + 0.02), o, Vector3(0.86, 0.98, 0.04), GUN)
				obox("chart", Vector3(x, y + 1.05, z + 0.045), o, Vector3(0.76, 0.88, 0.012), CANVAS)
				for k in 4:
					obox("chart_line", Vector3(x + rng.randf_range(-0.1, 0.1), y + 0.75 + k * 0.17, z + 0.054), o, Vector3(rng.randf_range(0.25, 0.55), 0.02, 0.006), CHAR)
				obox("chart_mark", Vector3(x + rng.randf_range(-0.2, 0.2), y + 1.1, z + 0.056), o, Vector3(0.14, 0.14, 0.006), FLAG)
			1:   # (a shelf)
				for k in 2:
					var sy := y + 0.62 + k * 0.52
					hbox("shelf", Vector3(x, sy, z + 0.16), Vector3(1.05, 0.04, 0.3), PLANK)
					_clutter(rng, Vector3(x, sy + 0.02, z + 0.16), 0.95, 0.2)
					for sx in [-0.45, 0.45]:
						bar("bracket", Vector3(x + float(sx), sy - 0.2, z + 0.02), Vector3(x + float(sx), sy - 0.02, z + 0.26), 0.03, 0.03, STEELR)
			2:   # (tools on a rail)
				obox("rail", Vector3(x, y + 1.4, z + 0.03), o, Vector3(1.0, 0.06, 0.05), STEELR)
				for k in 5:
					var tx := x - 0.4 + k * 0.2
					var L := rng.randf_range(0.28, 0.6)
					bar("hung", Vector3(tx, y + 1.38, z + 0.07), Vector3(tx, y + 1.38 - L, z + 0.07), 0.035, 0.035, IRON if k % 2 == 0 else WOOD)
					obox("hung_head", Vector3(tx, y + 1.38 - L, z + 0.075), o, Vector3(0.12, 0.09, 0.05), IRON)
			3:   # (notices, one a picture of somebody wanted)
				for k in 3:
					var np := Vector3(x - 0.34 + k * 0.34, y + 0.95 + rng.randf_range(-0.1, 0.16), z + 0.02)
					obox("notice", np, o, Vector3(0.28, 0.38, 0.012), CANVAS)
					obox("notice_ink", np + Vector3(0, 0.04, 0.008), o, Vector3(0.15, 0.17, 0.006), [CHAR, FLAG, CHAR][k])
					obox("notice_ink", np + Vector3(0, -0.12, 0.008), o, Vector3(0.18, 0.025, 0.006), CHAR)
			4:   # (a fuse box on the conduit)
				pipe(Vector3(x, y + 1.75, z + 0.04), Vector3(x, y + 1.2, z + 0.04), 0.022, CHAR)
				_cb("fuse", Transform3D(), Vector3(x, y + 0.95, z + 0.09), Vector3(0.42, 0.56, 0.17), BRONZE, 0.03)
				obox("fuse_lamp", Vector3(x, y + 1.1, z + 0.18), o, Vector3(0.18, 0.05, 0.012), BEAM)
				obox("fuse_slot", Vector3(x, y + 0.86, z + 0.18), o, Vector3(0.24, 0.2, 0.012), DARK)


## A thin light strip (a square bar) from a to b.
static func strip(a: Vector3, b: Vector3, mat := SCREEN, w := 0.035) -> Dictionary:
	return bar("strip", a, b, w, w, mat)


## A box whose z axis points along `out`, at c.
static func obox(id: String, c: Vector3, out: Vector3, size: Vector3, mat: String, rnd := 0.0) -> Dictionary:
	return K.box(id, size, Transform3D(Basis.looking_at(-out, Vector3.UP), c), {"mats": _m([mat]), "level": 1 if rnd > 0.0 else 0, "round": rnd})


## A satellite dish at `at` facing `dir`: a thin lathed bowl, its feed horn on a strut.
static func _dish(at: Vector3, r: float, dir: Vector3, mat := PANEL) -> void:
	var d := dir.normalized()
	var pts := PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0.45 * r, 0.05 * r, 0), Vector3(0.8 * r, 0.17 * r, 0), Vector3(r, 0.3 * r, 0),
		Vector3(r, 0.34 * r, 0), Vector3(0.8 * r, 0.21 * r, 0), Vector3(0.45 * r, 0.09 * r, 0), Vector3(0, 0.04 * r, 0)])
	var o := K.revolve("dish", pts, Vector3.UP, 12, {"mats": _m([mat]), "level": 1, "caps": "quad"})
	K.place(o, Transform3D(Basis(Quaternion(Vector3.UP, d)), at))
	pole("feed", at + d * 0.02, at + d * r * 0.62, 0.03, 0.016, STEEL, 6, 0)
	hbox("horn", at + d * r * 0.64, Vector3(0.07, 0.07, 0.07), SCREEN)


## A fuel / pressure cell standing in frame xf (axis y): a lathed capsule, two bands, a valve and a gauge.
static func _cell(xf: Transform3D, r: float, h: float, mat := PANEL, band := HAZARD) -> void:
	var f := [[0.0, 0.0], [0.78, 0.0], [0.96, 0.04], [1.0, 0.12], [1.0, 0.88], [0.96, 0.96], [0.78, 1.0], [0.0, 1.0]]
	var pts := PackedVector3Array()
	for q in f:
		pts.append(Vector3(float(q[0]) * r, float(q[1]) * h, 0))
	var o := K.revolve("cell", pts, Vector3.UP, 12, {"mats": _m([mat]), "level": 1, "caps": "quad"})
	K.place(o, xf)
	for y in [0.22, 0.78]:
		K.tube("band", xf * Vector3(0, y * h - 0.04, 0), xf * Vector3(0, y * h + 0.04, 0), r * 1.012, r * 1.012, 12, {"mats": _m([band]), "level": 0, "caps": "open"})
	K.tube("neck", xf * Vector3(0, h, 0), xf * Vector3(0, h + 0.1, 0), r * 0.3, r * 0.26, 8, {"mats": _m([IRON]), "level": 0})
	K.tube("wheel", xf * Vector3(0, h + 0.1, 0), xf * Vector3(0, h + 0.13, 0), r * 0.45, r * 0.45, 8, {"mats": _m([RED]), "level": 0})
	xbox("gauge", xf, Vector3(0, h * 0.55, r * 0.99), Vector3(r * 0.5, h * 0.12, 0.04), SCREEN)


# --- tents: pressurised hab domes -----------------------------------------------------------------------------------

# --- shacks: prefab hab blocks ---------------------------------------------------------------------------------------



# --- crates: cargo containers and cases ---------------------------------------------------------------------------------

# --- barrels: fuel cells and pressure tanks ---------------------------------------------------------------------------

## variant 0 three fuel cells on a manifold and a lying one in a cradle; 1 a horizontal pressure tank on saddles with
## two cells beside it.
static func _barrels(rng: RandomNumberGenerator, v: int) -> Vector3:
	if v == 0:
		_cell(Transform3D(Basis(), Vector3(0, 0, 0)), 0.34, 1.0)
		_cell(Transform3D(Basis(), Vector3(0.78, 0, 0.1)), 0.32, 0.9, PLATE, RED)
		_cell(Transform3D(Basis(), Vector3(0.34, 0, -0.7)), 0.33, 0.95)
		bar("manifold", Vector3(0, 0.74, 0), Vector3(0.78, 0.74, 0.1), 0.06, 0.06, IRON)
		bar("manifold", Vector3(0.78, 0.74, 0.1), Vector3(0.34, 0.74, -0.7), 0.06, 0.06, IRON)
		_cell(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.95, 0.34, 0.95)), 0.32, 0.9, PANEL, HAZARD)
		for cx in [0.3, 0.75]:
			hbox("cradle", Vector3(cx, 0.15, 0.95), Vector3(0.12, 0.3, 0.7), IRON)
	else:
		var xf := Transform3D(Basis(Vector3.UP, 0.05) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.9, 0.62, -0.45))
		_cell(xf, 0.5, 1.9, PANEL, HAZARD)
		for sx in [0.5, -0.5]:
			hbox("saddle", Vector3(sx, 0.25, -0.45), Vector3(0.14, 0.5, 0.9), IRON, 0.0, 0.02)
		hbox("skid", Vector3(-0.05, 0.04, -0.45), Vector3(2.2, 0.08, 1.0), IRON, 0.0, 0.02)
		_cell(Transform3D(Basis(), Vector3(-0.2, 0, 0.6)), 0.27, 0.9)
		_cell(Transform3D(Basis(), Vector3(0.5, 0, 0.65)), 0.27, 0.8, PLATE, RED)
		bar("pipe", Vector3(-0.2, 0.78, 0.6), Vector3(0.5, 0.74, 0.65), 0.05, 0.05, IRON)
	return Vector3(2.3, 1.3, 2.0)



# --- boulders --------------------------------------------------------------------------------------------------


# --- the comms mast ---------------------------------------------------------------------------------------------------

# --- the fire: a power core --------------------------------------------------------------------------------------------

## The camp's fire: a ring of split boulders round a bed of embers, logs leaned over it burning, a kettle hung from a tripod
## of pipe; round it a log to sit on, two crates and a rolled mat. Lit (its light in `sol`); the flames, sparks and smoke
## that move are fire_fx's, set on it by the director.
static func _fire(rng: RandomNumberGenerator, sol: Array) -> Vector3:
	K.tube("ash", Vector3(0, -0.1, 0), Vector3(0, 0.06, 0), 0.98, 0.86, 14, {"mats": _m([CHAR]), "level": 0})
	K.tube("embers", Vector3(0, 0.0, 0), Vector3(0, 0.1, 0), 0.6, 0.42, 12, {"mats": _m([EMBER]), "level": 0})
	for i in 11:
		var a := TAU * i / 11.0 + rng.randf_range(-0.1, 0.1)
		_boulder(Vector3(cos(a) * 1.0, -0.04, sin(a) * 1.0), Vector3(rng.randf_range(0.42, 0.6), rng.randf_range(0.3, 0.46), rng.randf_range(0.36, 0.48)), rng)
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(a), 0, sin(a))
		pole("log", out * rng.randf_range(0.62, 0.74) + Vector3(0, 0.08, 0), out * -0.08 + Vector3(0, rng.randf_range(0.42, 0.58), 0), rng.randf_range(0.06, 0.085), 0.05, WOOD if i % 3 == 0 else CHAR, 7, 0)
	for i in 3:   # (the tripod, its chain and kettle)
		var a := TAU * i / 3.0 + 0.5
		pipe(Vector3(cos(a) * 1.25, -0.05, sin(a) * 1.25), Vector3(cos(a) * -0.05, 2.05, sin(a) * -0.05), 0.032)
	K.tube("lash", Vector3(0, 1.93, 0), Vector3(0, 2.03, 0), 0.085, 0.085, 8, {"mats": _m([ROPE]), "level": 0})
	pipe(Vector3(0, 1.95, 0), Vector3(0, 1.36, 0), 0.012)
	K.revolve("kettle", PackedVector3Array([Vector3(0, 0.86, 0), Vector3(0.18, 0.87, 0), Vector3(0.29, 0.98, 0), Vector3(0.3, 1.1, 0), Vector3(0.24, 1.2, 0), Vector3(0.27, 1.22, 0), Vector3(0.22, 1.21, 0), Vector3(0.0, 1.17, 0)]), Vector3.UP, 12, {"mats": _m([CHAR]), "level": 1, "caps": "quad"})
	for sx in [-1.0, 1.0]:
		pipe(Vector3(float(sx) * 0.25, 1.2, 0), Vector3(0, 1.4, 0), 0.01)
	# the seats
	pole("seat_log", Vector3(-0.95, 0.2, 2.0), Vector3(0.95, 0.21, 1.9), 0.23, 0.21, WOOD, 10, 1)
	_rugged(Transform3D(Basis(Vector3.UP, 1.9), Vector3(1.95, 0, -0.7)), Vector3(0.95, 0.5, 0.55))
	_rugged(Transform3D(Basis(Vector3.UP, -1.0), Vector3(-1.6, 0, -1.3)), Vector3(0.8, 0.46, 0.6))
	pole("mat_roll", Vector3(-2.15, 0.13, 0.1), Vector3(-1.95, 0.13, 0.75), 0.13, 0.13, CANR, 8, 1)
	for i in 3:   # (cut wood beside it)
		pole("spare", Vector3(1.6, 0.08 + 0.13 * int(i == 2), 0.75 + 0.17 * (i % 2) + 0.08 * int(i == 2)), Vector3(2.3, 0.08 + 0.13 * int(i == 2), 0.95 + 0.17 * (i % 2) + 0.08 * int(i == 2)), 0.075, 0.07, WOOD, 7, 0)
	_light(sol, Vector3(0, 0.95, 0), 3.6, 13.0, Color(1.0, 0.5, 0.18))
	sol.append([Vector2.ZERO, Vector2(0.95, 0.95), 0.0, 0.45])
	sol.append([Vector2(0, 1.95), Vector2(0.95, 0.22), 0.0, 0.42])
	return Vector3(4.6, 2.1, 4.2)


## What moves over the fire: tongues of flame, sparks, a thin smoke (Godot's GPU particles; drawn from near only).
static func fire_fx() -> Node3D:
	var root := Node3D.new()
	root.name = "FireFx"
	for spec in [["flame", 26, 0.7, 60.0], ["spark", 14, 1.5, 40.0], ["smoke", 16, 4.5, 90.0]]:
		var kind: String = spec[0]
		var gp := GPUParticles3D.new()
		gp.name = kind
		gp.amount = spec[1]
		gp.lifetime = spec[2]
		gp.preprocess = float(spec[2])
		gp.local_coords = true   # (the world moves under the floating origin)
		gp.visibility_range_end = spec[3]
		gp.visibility_aabb = AABB(Vector3(-2, 0, -2), Vector3(4, 8, 4))
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.position = Vector3(0, 0.15 if kind != "smoke" else 1.2, 0)
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = {"flame": 0.34, "spark": 0.3, "smoke": 0.2}[kind]
		pm.direction = Vector3.UP
		pm.spread = {"flame": 9.0, "spark": 24.0, "smoke": 12.0}[kind]
		pm.initial_velocity_min = {"flame": 0.7, "spark": 1.2, "smoke": 0.7}[kind]
		pm.initial_velocity_max = {"flame": 1.7, "spark": 2.8, "smoke": 1.1}[kind]
		pm.gravity = Vector3.ZERO
		pm.angle_min = 0.0 if kind == "flame" else -180.0
		pm.angle_max = 0.0 if kind == "flame" else 180.0
		pm.scale_min = 0.7
		pm.scale_max = 1.3
		var cv := Curve.new()
		for q in {"flame": [[0.0, 0.7], [0.25, 1.0], [1.0, 0.15]], "spark": [[0.0, 1.0], [1.0, 0.3]], "smoke": [[0.0, 0.3], [1.0, 1.0]]}[kind]:
			cv.add_point(Vector2(q[0], q[1]))
		var ct := CurveTexture.new()
		ct.curve = cv
		pm.scale_curve = ct
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
		g.colors = {"flame": PackedColorArray([Color(1.0, 0.75, 0.3, 0.0), Color(1.0, 0.5, 0.12, 0.85), Color(0.8, 0.12, 0.02, 0.0)]),
			"spark": PackedColorArray([Color(1.0, 0.7, 0.3, 1.0), Color(1.0, 0.5, 0.15, 1.0), Color(0.9, 0.2, 0.05, 0.0)]),
			"smoke": PackedColorArray([Color(0.2, 0.19, 0.18, 0.0), Color(0.24, 0.23, 0.22, 0.2), Color(0.35, 0.35, 0.36, 0.0)])}[kind]
		var gt := GradientTexture1D.new()
		gt.gradient = g
		pm.color_ramp = gt
		if kind != "flame":
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 0.5
			pm.turbulence_noise_scale = 3.0
		gp.process_material = pm
		var qm := QuadMesh.new()
		qm.size = {"flame": Vector2(0.46, 0.8), "spark": Vector2(0.022, 0.022), "smoke": Vector2(1.5, 1.5)}[kind]
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/world/camp_fire.gdshader")
		sm.set_shader_parameter("mode", {"flame": 0, "spark": 1, "smoke": 2}[kind])
		qm.material = sm
		gp.draw_pass_1 = qm
		root.add_child(gp)
	return root


# --- weapon racks and lockers -----------------------------------------------------------------------------------------

## A plasma rifle standing upright at x: stock, receiver, barrel, a glowing cell.
static func _rifle(x: float, z: float, lean: float) -> void:
	var xf := Transform3D(Basis(Vector3.RIGHT, lean), Vector3(x, 0.14, z))
	xbox("stock", xf, Vector3(0, 0.22, 0), Vector3(0.07, 0.4, 0.1), DARK)
	xbox("receiver", xf, Vector3(0, 0.62, 0), Vector3(0.09, 0.4, 0.13), IRON, 0.01)
	xbox("grip", xf, Vector3(0, 0.46, 0.09), Vector3(0.05, 0.14, 0.05), DARK)
	xbox("cell", xf, Vector3(0, 0.62, 0.068), Vector3(0.04, 0.2, 0.012), CORE)
	K.tube("barrel", xf * Vector3(0, 0.78, 0), xf * Vector3(0, 1.3, 0), 0.024, 0.02, 6, {"mats": _m([STEEL]), "level": 0})
	K.tube("muzzle", xf * Vector3(0, 1.3, 0), xf * Vector3(0, 1.36, 0), 0.034, 0.034, 6, {"mats": _m([DARK]), "level": 0})


# --- the repair bay -----------------------------------------------------------------------------------------------------

# --- loot: stacked salvage ---------------------------------------------------------------------------------------------

# --- the perimeter fence ------------------------------------------------------------------------------------------


# --- the rebuilt camp (VERSION 5): a scaffold town of rusted steel, red sailcloth, amber lamps, concrete-footed fences ----

## A pipe of rusted steel from a to b.
static func pipe(a: Vector3, b: Vector3, r := 0.045, mat := STEELR) -> Dictionary:
	return K.tube("pipe", a, b, r, r, 6 if r >= 0.045 else 4 if r >= 0.02 else 3, {"mats": _m([mat]), "level": 0, "caps": "quad" if r >= 0.045 else "open"})   # (a thin one: fewer sides)


## A framed amber lamp (a flat glowing box) at c facing `out`.
static func _lamp(c: Vector3, out: Vector3, w: float, h: float) -> void:
	obox("lamp_frame", c - out * 0.004, out, Vector3(w + 0.06, h + 0.06, 0.03), GUN)
	obox("lamp", c + out * 0.012, out, Vector3(w, h, 0.02), BEAM)


## A monitor at c facing `out` (a screen in a dark frame, on a short stand).
static func _monitor(c: Vector3, out: Vector3, w: float, h: float) -> void:
	obox("mon_frame", c, out, Vector3(w + 0.05, h + 0.05, 0.05), GUN)
	obox("mon", c + out * 0.028, out, Vector3(w, h, 0.012), DISPLAY)
	pole("mon_stand", c - Vector3(0, h * 0.5, 0) - out * 0.02, c - Vector3(0, h * 0.5 + 0.12, 0) - out * 0.02, 0.025, 0.03, STEELR, 4, 0)


## A rugged crate (frame yaw about its middle at c, on the ground at c.y): gunmetal, corner guards, a lid ridge and a glowing amber strip on its front.
static func _crate_box(c: Vector3, size: Vector3, yaw: float, amber := true) -> void:
	_rugged(Transform3D(Basis(Vector3.UP, yaw), c), size, amber)


## A railing along a -> b at height h (posts every ~0.9 m, two rails).
static func _railing(a: Vector3, b: Vector3, h := 1.0) -> void:
	var n := maxi(1, int(a.distance_to(b) / 0.9))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		pipe(p, p + Vector3(0, h, 0), 0.025)
	pipe(a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.03)
	pipe(a + Vector3(0, h * 0.5, 0), b + Vector3(0, h * 0.5, 0), 0.02)


## A deck: a steel plate (w x d) at height y centred at (x, z), a front lip.
static func _deck(c: Vector3, w: float, d: float) -> void:
	K.box("deck", Vector3(w, 0.07, d), Transform3D(Basis(), c), {"mats": _m([STEELR]), "level": 0})
	K.box("deck_edge", Vector3(w + 0.06, 0.12, 0.06), Transform3D(Basis(), c + Vector3(0, -0.04, d * 0.5)), {"mats": _m([GUN]), "level": 0})


## A stair from a (foot) to b (top) `w` wide: steel treads and two stringers.
static func _stair(a: Vector3, b: Vector3, w: float) -> void:
	var run := b - a
	var n := maxi(3, int(absf(run.y) / 0.2))
	var side := Vector3.UP.cross(Vector3(run.x, 0, run.z).normalized()).normalized()
	var fwd := Vector3(run.x, 0, run.z).normalized()
	for i in n:
		var t := (i + 0.5) / n
		var p := a + run * t
		K.box("tread", Vector3(w, 0.05, run.length() / n * 0.9 + 0.05), Transform3D(Basis.looking_at(fwd, Vector3.UP), Vector3(p.x, p.y, p.z)), {"mats": _m([STEELR]), "level": 0})
	for s in [-1.0, 1.0]:
		bar("stringer", a + side * s * w * 0.5, b + side * s * w * 0.5, 0.05, 0.16, GUN)
		pipe(a + side * s * w * 0.5 + Vector3(0, 0.9, 0), b + side * s * w * 0.5 + Vector3(0, 0.9, 0), 0.025)


## A cloth awning slung from its high edge (centre a) to its low edge (centre b), `w` across (along `wd`): it sags along its
## slope and belly-wise, the low edge ragged, rags and a fringe hanging from it. `cut`: how far its edges are drawn in between its corners - a sail's
## (0: a straight-edged canopy).
static func _awning(rng: RandomNumberGenerator, a: Vector3, b: Vector3, wd: Vector3, w: float, sag: float, belly := 0.18, sol: Variant = null, cut := 0.0) -> void:
	var rows := 8
	var cols := clampi(int(w * 1.1), 6, 14)
	var secs := []
	var th := 0.012
	var edge := []
	var ph := rng.randf() * TAU
	var fold := clampf(0.03 + w * 0.011, 0.03, 0.13)
	for j in cols + 1:
		edge.append(rng.randf_range(0.0, 0.32) + (0.12 if j % 2 == 1 else 0.0))
	# the cloth's points: its slope and belly, folds drawn from the corners it hangs by, the low edge torn
	var grid := []
	for i in rows + 1:
		var t := float(i) / rows
		var row := PackedVector3Array()
		for j in cols + 1:
			var u := float(j) / cols
			var cc := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
			var dip := belly * (1.0 - pow(2.0 * u - 1.0, 2.0)) * sin(PI * minf(t * 1.1, 1.0)) + float(edge[j]) * smoothstep(0.75, 1.0, t)
			dip += fold * (sin(u * 11.0 + (t - 0.5) * (u - 0.5) * 9.0 + ph) + 0.5 * sin(u * 23.0 - t * 4.0 + ph * 2.0)) * sin(PI * clampf(t, 0.06, 0.94))
			row.append(cc + wd * ((u - 0.5) * w * (1.0 - cut * sin(PI * t))) + Vector3.DOWN * dip + (a - b) * (cut * sin(PI * u) * (t - 0.5) * 4.0 * absf(t - 0.5) * signf(t)))
		grid.append(row)
	for row: PackedVector3Array in grid:
		var ring := PackedVector3Array()
		for q in row:
			ring.append(q + Vector3.UP * th)
		for k in range(cols, -1, -1):
			ring.append(row[k] - Vector3.UP * th)
		secs.append(ring)
	K.loft("awning", secs, {"mats": _m([CANR]), "level": 0, "caps": "quad", "cap_a": 1})
	if sol is Array:   # (solid: a thin flat box a row of the cloth - a stair of them down its slope, each step under a
		               #  walker's STEP, so it's a sloped roof you bump into and can stand on, never walked through)
		for i in rows:
			var c0 := a.lerp(b, float(i) / rows) + Vector3.DOWN * sag * 4.0 * (float(i) / rows) * (1.0 - float(i) / rows)
			var c1 := a.lerp(b, float(i + 1) / rows) + Vector3.DOWN * sag * 4.0 * (float(i + 1) / rows) * (1.0 - float(i + 1) / rows)
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for q: Vector3 in [c0 - wd * w * 0.5, c0 + wd * w * 0.5, c1 - wd * w * 0.5, c1 + wd * w * 0.5]:
				lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.z))
				hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.z))
			var y1 := maxf(c0.y, c1.y) + th
			var y0 := minf(minf(c0.y, c1.y) - belly, y1 - 0.15)
			sol.append([(lo + hi) * 0.5, (hi - lo) * 0.5, y0, y1])
	# patches sewn on, a rope along each side, a lashing from its high corners
	var on := func(u: float, t: float) -> Vector3:
		var j0 := clampi(int(u * cols), 0, cols - 1)
		var i0 := clampi(int(t * rows), 0, rows - 1)
		var at := func(i: int, j: int) -> Vector3: return grid[i][j]
		var fu := u * cols - j0
		var ft := t * rows - i0
		return (at.call(i0, j0) as Vector3).lerp(at.call(i0, j0 + 1), fu).lerp((at.call(i0 + 1, j0) as Vector3).lerp(at.call(i0 + 1, j0 + 1), fu), ft)
	for k in 2 + int(w * 0.25):
		var j := rng.randi() % cols
		var i := rng.randi() % (rows - 1)
		var u0 := (j + rng.randf_range(0.1, 0.3)) / cols
		var u1 := (j + rng.randf_range(0.6, 0.9)) / cols
		var t0 := (i + 0.12) / rows
		var t1 := (i + rng.randf_range(0.6, 0.9)) / rows
		var up := Vector3.UP * (th + 0.006)
		patch((on.call(u0, t0) as Vector3) + up, (on.call(u1, t0) as Vector3) + up, (on.call(u1, t1) as Vector3) + up, (on.call(u0, t1) as Vector3) + up, Vector3.UP, 0.012, [DYED, FLAG, CANR][k % 3])
	for su in [0.0, 1.0]:
		var ln := []
		for i in rows + 1:
			ln.append(on.call(float(su), float(i) / rows))
		rope(ln, 0.022)
	if cut > 0.0:   # (a sail: its long sides torn too)
		for su in [0.0, 1.0]:
			for k in int(a.distance_to(b) * 0.7):
				var t := (k + rng.randf_range(0.2, 0.8)) / int(a.distance_to(b) * 0.7)
				var p: Vector3 = on.call(float(su), t)
				var al := (b - a).normalized() * rng.randf_range(0.14, 0.34)
				var h := rng.randf_range(0.15, 0.5)
				K.panel("rag", p, p + al, p + al * 0.6 + Vector3.DOWN * h, p + al * 0.2 + Vector3.DOWN * h * 0.7, 0.01, {"mats": _m([CANR]), "level": 0})
	# the rags: strips hanging from the low edge
	var low := b + Vector3.DOWN * sag * 0.0
	var dir := (b - a)
	dir.y = 0.0
	dir = dir.normalized()
	for k in maxi(5, int(w * 1.1)):
		var u := (k + 0.5) / maxi(5, int(w * 1.1)) + rng.randf_range(-0.03, 0.03)
		var p := low + (a - b) * (cut * sin(PI * u)) + wd * ((u - 0.5) * w) - Vector3(0, float(edge[int(u * cols)]) + 0.02, 0)
		var h := rng.randf_range(0.12, 0.42)
		K.panel("rag", p, p + wd * rng.randf_range(0.07, 0.16), p + wd * 0.05 + Vector3.DOWN * h, p + Vector3.DOWN * h * 0.8, 0.01, {"mats": _m([CANR]), "level": 0})


## A small skull pennant on a pole standing at `at`, `H` tall, facing +z.
static func _pennant(rng: RandomNumberGenerator, at: Vector3, H: float, wd := Vector3.RIGHT) -> void:
	pipe(at, at + Vector3(0, H, 0), 0.025)
	_banner(rng, at + Vector3(0, H - 0.05, 0.02) + wd * 0.03, wd, 0.42, 0.62, Vector3.BACK)


## A glass-and-metal lean-to roof: sheet from the high edge (centre a) to the low (b), `w` across: a steel frame holding dark glass panes.
static func _glass_roof(a: Vector3, b: Vector3, w: float) -> void:
	var wd := Vector3.RIGHT
	var nrm := (b - a).normalized().cross(wd).normalized()
	if nrm.y < 0.0:
		nrm = -nrm
	var n := 4
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var x0 := (u0 - 0.5) * w + 0.03
		var x1 := (u1 - 0.5) * w - 0.03
		K.panel("pane", a + wd * x0 + nrm * 0.03, a + wd * x1 + nrm * 0.03, b + wd * x1 + nrm * 0.03, b + wd * x0 + nrm * 0.03, 0.02, {"mats": _m([GLASS]), "level": 0})
	for i in n + 1:
		var x := (float(i) / n - 0.5) * w
		bar("rafter", a + wd * x, b + wd * x, 0.05, 0.06, GUN)
	bar("eave", a + wd * 0.0, a + wd * 0.0 + Vector3(0, 0, 0.001), w, 0.08, STEELR)
	bar("lip", b - wd * w * 0.5, b + wd * w * 0.5, 0.06, 0.09, STEELR)


## A stall counter at c (the front face toward +z): body, top, glowing screens, a few crates' worth of clutter.
static func _counter(rng: RandomNumberGenerator, c: Vector3, w: float, d: float, screens: int) -> void:
	K.box("counter", Vector3(w, 0.95, d), Transform3D(Basis(), c + Vector3(0, 0.475, 0)), {"mats": _m([GUN]), "level": 0})
	K.box("top", Vector3(w + 0.1, 0.06, d + 0.1), Transform3D(Basis(), c + Vector3(0, 0.98, 0)), {"mats": _m([STEELR]), "level": 0})
	for i in 3:
		var x := -w * 0.5 + w * (i + 0.5) / 3.0
		K.box("cpanel", Vector3(w / 3.0 - 0.12, 0.62, 0.03), Transform3D(Basis(), c + Vector3(x, 0.48, d * 0.5 + 0.012)), {"mats": _m([STEELR if i % 2 == 0 else CONC]), "level": 0})
	for i in screens:
		var x := -w * 0.5 + w * (i + 0.5) / maxf(screens, 1.0)
		_monitor(c + Vector3(x, 1.42, -d * 0.1), Vector3.BACK, 0.4, 0.26)
	for i in 3:
		_crate_box(c + Vector3(rng.randf_range(-w * 0.45, w * 0.45), 1.01, rng.randf_range(-0.1, 0.1)), Vector3(rng.randf_range(0.22, 0.4), rng.randf_range(0.14, 0.26), 0.24), rng.randf_range(-0.5, 0.5), false)


## A scaffold: corner pipes from the ground to y = top, rings and cross braces at each level in `levels`.
static func _scaffold(c: Vector3, w: float, d: float, levels: Array, top: float, rng: RandomNumberGenerator) -> void:
	var hw := w * 0.5
	var hd := d * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			pole("leg", c + Vector3(sx * hw, 0.0, sz * hd), c + Vector3(sx * hw, top, sz * hd), 0.075, 0.07, STEELR, 6, 0)
			hbox("foot", c + Vector3(sx * hw, 0.06, sz * hd), Vector3(0.3, 0.12, 0.3), CONC)
	for k in levels.size():
		var y: float = levels[k]
		for sx in [-1.0, 1.0]:
			pipe(c + Vector3(sx * hw, y, -hd), c + Vector3(sx * hw, y, hd), 0.04)
		for sz in [-1.0, 1.0]:
			pipe(c + Vector3(-hw, y, sz * hd), c + Vector3(hw, y, sz * hd), 0.04)
		if k + 1 < levels.size():
			var y2: float = levels[k + 1]
			var flip := (k + rng.randi() % 2) % 2 == 0
			for sz in [-1.0, 1.0]:
				pipe(c + Vector3(-hw if flip else hw, y, sz * hd), c + Vector3(hw if flip else -hw, y2, sz * hd), 0.025)
			for sx in [-1.0, 1.0]:
				pipe(c + Vector3(sx * hw, y, hd if flip else -hd), c + Vector3(sx * hw, y2, -hd if flip else hd), 0.025)


# --- tents: the red canvas awnings ----------------------------------------------------------------------------------

## A banner hung from its top edge: top-left corner p, running along `wd` for w, down about h, facing `out` (the emblem side):
## a cloth in soft folds that deepen toward its ragged foot, and the bar it hangs from.
static func _banner(rng: RandomNumberGenerator, p: Vector3, wd: Vector3, w: float, h: float, out: Vector3) -> void:
	var cols := clampi(int(w * 2.8), 6, 20)
	var rows := 4 if w > 2.0 else 3
	var amp := minf(0.05 + w * 0.03, 0.2)
	var ph := rng.randf() * TAU
	var secs := []
	for i in cols + 1:
		var u := float(i) / cols
		var len: float = h * (1.0 - rng.randf_range(0.0, 0.08) - ([0.0, 0.11, 0.03, 0.17][(i * 7 + int(ph * 3.0)) % 4]) + 0.12 * (1.0 - absf(2.0 * u - 1.0)))   # (torn in fingers, longest in the middle)
		var slack := h * 0.035 * 4.0 * u * (1.0 - u)   # (hung by its corners: its top edge gives between them)
		var fr := PackedVector3Array()
		var bk := PackedVector3Array()
		for j in rows + 1:
			var v := float(j) / rows
			var q := p + wd * (w * (u + (0.5 - u) * 0.05 * v)) + Vector3.DOWN * (len * v + slack * (1.0 - v)) + out * (0.02 + amp * (0.35 + 0.65 * v) * (1.0 + sin(u * (4.0 + w * 1.3) + ph + v * 0.8) + 0.35 * sin(u * 17.0 - v * 2.0 + ph)))
			fr.append(q + out * 0.008)
			bk.append(q - out * 0.008)
		bk.reverse()
		fr.append_array(bk)
		secs.append(fr)
	var bo := K.loft("banner", secs, {"mats": _m([BANNER]), "level": 0, "caps": "quad"})
	# (the emblem upright and round whatever the cloth's shape: each corner's place on it - across from the left as `out`
	# sees it, down from the top, both in cloth widths)
	var op: PackedVector3Array = bo["p"]
	var of: PackedInt32Array = bo["f"]
	var fuv := PackedFloat32Array()
	var lr := wd if Vector3.UP.cross(out).dot(wd) > 0.0 else -wd
	var mid := p + wd * w * 0.5 + Vector3.DOWN * h * 0.46
	var unit := minf(w, h * 0.9)
	for q: int in of:
		var r := op[q] - mid
		fuv.append(0.5 + r.dot(lr) / unit)
		fuv.append(0.5 - r.y / unit)
	bo["fuv"] = fuv
	pipe(p - wd * 0.08 + out * 0.02, p + wd * (w + 0.08) + out * 0.02, 0.03, STEELR)
	for k in maxi(2, int(w)):   # (tied to its bar)
		var q := p + wd * (w * (k + 0.5) / maxi(2, int(w))) + out * 0.02
		K.box("tie", Vector3(0.05, 0.1, 0.09), Transform3D(Basis.looking_at(-out, Vector3.UP), q), {"mats": _m([ROPE]), "level": 0})


## A lit sign: a gunmetal board in a steel frame, a line of amber strokes on it (letters of no tongue), a bar of light under it.
static func _sign(rng: RandomNumberGenerator, c: Vector3, out: Vector3, w: float, h: float) -> void:
	var al := Vector3.UP.cross(out).normalized()
	obox("sign", c, out, Vector3(w, h, 0.1), DARK)
	for sy in [-1.0, 1.0]:
		obox("sign_frame", c + Vector3(0, float(sy) * h * 0.5, 0), out, Vector3(w + 0.14, 0.09, 0.16), STEELR)
		obox("sign_frame", c + al * (float(sy) * w * 0.5), out, Vector3(0.09, h, 0.16), STEELR)
	var n := maxi(2, int(w / (h * 0.62)))
	var cw := (w - 0.2) / n
	for i in n:
		var q := c + al * ((i + 0.5 - n * 0.5) * cw) + out * 0.06
		var g := cw * 0.6
		var t := h * 0.09
		var bits := rng.randi_range(1, 30) | (1 << (rng.randi() % 5))
		for b in 5:   # (its strokes: left, right, top, middle, foot)
			if not (bits >> b) & 1:
				continue
			match b:
				0: obox("stroke", q - al * g * 0.5, out, Vector3(t, h * 0.6, 0.03), BEAM)
				1: obox("stroke", q + al * g * 0.5, out, Vector3(t, h * 0.6, 0.03), BEAM)
				2: obox("stroke", q + Vector3(0, h * 0.27, 0), out, Vector3(g, t, 0.03), BEAM)
				3: obox("stroke", q, out, Vector3(g, t, 0.03), BEAM)
				4: obox("stroke", q - Vector3(0, h * 0.27, 0), out, Vector3(g, t, 0.03), BEAM)


## A horizontal pressure tank along x, its middle at c, r round, L long: rounded ends, bands, saddles, a hatch, a ladder of rungs.
static func _tank(c: Vector3, r: float, L: float, mat := PANEL) -> void:
	var pts := PackedVector3Array()
	for q in [[0.0, 0.0], [0.55, 0.03], [0.9, 0.12], [1.0, 0.24], [1.0, 0.76], [0.9, 0.88], [0.55, 0.97], [0.0, 1.0]]:
		pts.append(Vector3(float(q[0]) * r, (float(q[1]) - 0.5) * L, 0))
	var o := K.revolve("tank", pts, Vector3.UP, 14, {"mats": _m([mat]), "level": 1, "caps": "quad"})
	K.place(o, Transform3D(Basis(Vector3.BACK, PI * 0.5), c))
	for x in [-0.24, 0.0, 0.24]:
		K.tube("tank_band", c + Vector3(float(x) * L - 0.05, 0, 0), c + Vector3(float(x) * L + 0.05, 0, 0), r * 1.02, r * 1.02, 14, {"mats": _m([STEELR if x != 0.0 else SHEETR]), "level": 0, "caps": "open"})
	for x in [-0.3, 0.3]:
		K.box("saddle", Vector3(0.18, r * 0.9, r * 1.7), Transform3D(Basis(), c + Vector3(float(x) * L, -r * 0.72, 0)), {"mats": _m([GUN]), "level": 0})
	K.tube("hatch", c + Vector3(0, r * 0.9, 0), c + Vector3(0, r + 0.16, 0), r * 0.32, r * 0.3, 8, {"mats": _m([GUN]), "level": 0})


## A little lookout on four legs, its deck at y (w x d, its middle at x, z): braces, a railing, a tilted sheet roof, a lamp under
## it, a skull banner off its front.
static func _lookout(rng: RandomNumberGenerator, sol: Array, x: float, z: float, w: float, d: float, y: float) -> void:
	var hw := w * 0.5
	var hd := d * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_sb(sol, "leg", Vector3(x + float(sx) * hw, (y + 2.4) * 0.5, z + float(sz) * hd), Vector3(0.18, y + 2.4, 0.18), STEELR)
	for k in 2:
		var y0 := y * (0.62 + 0.19 * k)
		var y1 := y0 + y * 0.18
		for sz in [-1.0, 1.0]:
			pipe(Vector3(x - hw, y0, z + float(sz) * hd), Vector3(x + hw, y1, z + float(sz) * hd), 0.035)
			pipe(Vector3(x + hw, y0, z + float(sz) * hd), Vector3(x - hw, y1, z + float(sz) * hd), 0.035)
	_deck_s(sol, Vector3(x, y, z), w + 0.7, d + 0.7)
	var rx := hw + 0.3
	var rz := hd + 0.3
	var ry := y + 0.06
	_railing(Vector3(x - rx, ry, z + rz), Vector3(x + rx, ry, z + rz))
	_railing(Vector3(x - rx, ry, z - rz), Vector3(x + rx, ry, z - rz))
	_railing(Vector3(x - rx, ry, z - rz), Vector3(x - rx, ry, z + rz))
	_railing(Vector3(x + rx, ry, z - rz), Vector3(x + rx, ry, z + rz))
	K.box("shield", Vector3(w * 0.8, 0.75, 0.05), Transform3D(Basis(), Vector3(x, ry + 0.5, z + rz + 0.05)), {"mats": _m([SHEETR]), "level": 0})
	corrugated(Vector3(x, y + 2.65, z - rz - 0.3), Vector3(x, y + 2.3, z + rz + 0.35), w + 1.1, Vector3.RIGHT, SHEET, 5)
	strip(Vector3(x - hw * 0.7, y + 2.25, z), Vector3(x + hw * 0.7, y + 2.25, z), BEAM, 0.07)
	_banner(rng, Vector3(x - w * 0.36, y - 0.2, z + rz + 0.08), Vector3.RIGHT, w * 0.72, w * 1.05, Vector3.BACK)
	pole("aerial", Vector3(x + hw, y + 2.4, z - hd), Vector3(x + hw, y + 4.3, z - hd), 0.03, 0.012, STEELR, 4, 0)


## An angular boulder: a rounded mass cut by a dozen random planes - broken faces and edges, no lump. (A low cage: flat faces.)
static func _boulder(at: Vector3, sz: Vector3, rng: RandomNumberGenerator, mat := STONE) -> void:
	var cuts := []
	for i in 11:
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.35, 1), rng.randf_range(-1, 1)).normalized()
		cuts.append([n, rng.randf_range(0.52, 0.8)])
	var secs := []
	for k in 7:
		var th := lerpf(-0.42 * PI, 0.47 * PI, k / 6.0)
		var ring := PackedVector3Array()
		for j in 12:
			var a := TAU * j / 12.0
			var q := Vector3(cos(a) * cos(th), sin(th), sin(a) * cos(th))
			for c: Array in cuts:
				var over := q.dot(c[0]) - float(c[1])
				if over > 0.0:
					q -= (c[0] as Vector3) * over
			ring.append(q * 0.5 * sz)
		secs.append(ring)
	var o := K.loft("boulder", secs, {"mats": _m([mat]), "level": 0, "caps": "quad", "rail_auto": false})
	K._all_sharp(o)   # (broken stone: every facet flat)
	K.place(o, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at + Vector3(0, sz.y * 0.36, 0)))


## A sandbag at c, turned `yaw`: plump in the middle, pinched at its ends.
static func _bag(c: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var L := 0.62 + rng.randf_range(-0.04, 0.05)
	var secs := []
	for q in [[-0.5, 0.35], [-0.4, 0.86], [0.0, 1.0], [0.4, 0.86], [0.5, 0.35]]:
		var ring := PackedVector3Array()
		var k: float = q[1]
		for p in [[-0.17, -0.02], [-0.14, 0.09], [0.0, 0.125], [0.14, 0.09], [0.17, -0.02], [0.13, -0.1], [0.0, -0.11], [-0.13, -0.1]]:
			ring.append(Vector3(float(q[0]) * L, float(p[1]) * k, float(p[0]) * k))
		secs.append(ring)
	var o := K.loft("bag", secs, {"mats": _m([CANVAS if rng.randf() < 0.7 else HIDE]), "level": 0, "caps": "quad", "rail_auto": false})
	K.place(o, Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.08, 0.08)), c))


## A barricade facing +z: variant 0 two concrete blocks with red bars painted on, a plate of hull steel braced up on them, a lamp;
## 1 a bow of sandbags three high round an ammunition case, a sheet standing in it.
static func _barrier(rng: RandomNumberGenerator, v: int) -> Vector3:
	if v == 0:
		for s in [-1.0, 1.0]:
			var cx: float = s * 0.82
			var yaw := rng.randf_range(-0.05, 0.05)
			var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(cx, 0, 0))
			var secs := []
			for x in [-0.78, 0.78]:
				var ring := PackedVector3Array()
				for q in [[-0.42, -0.1], [0.42, -0.1], [0.42, 0.14], [0.2, 0.42], [0.15, 0.95], [-0.15, 0.95], [-0.2, 0.42], [-0.42, 0.14]]:
					ring.append(xf * Vector3(x, float(q[1]), float(q[0])))
				secs.append(ring)
			K.loft("block", secs, {"mats": _m([CONC]), "level": 0, "caps": "quad"})
			for sz in [-1.0, 1.0]:
				for k in 2:
					var x0 := -0.5 + k * 0.6
					var f := func(x: float, y: float) -> Vector3: return xf * Vector3(x, y, float(sz) * (lerpf(0.2, 0.15, (y - 0.42) / 0.53) + 0.006))
					patch(f.call(x0, 0.46), f.call(x0 + 0.24, 0.46), f.call(x0 + 0.5, 0.9), f.call(x0 + 0.26, 0.9), xf.basis * Vector3(0, 0, sz), 0.006, FLAG)
			hbox("lug", xf * Vector3(0, 0.98, 0), Vector3(0.3, 0.07, 0.12), STEELR, yaw)
		obox("plate", Vector3(-0.35, 1.02, 0.27), Vector3(0, 0.12, 1).normalized(), Vector3(1.5, 1.0, 0.05), SHEET)
		obox("plate2", Vector3(0.95, 0.94, 0.27), Vector3(0.05, 0.1, 1).normalized(), Vector3(0.95, 0.8, 0.05), SHEETR)
		for x in [-0.95, 0.25, 1.25]:
			bar("strut", Vector3(x, 1.38, 0.22), Vector3(x, 0.02, -0.62), 0.07, 0.07, STEELR)
			bolt(Vector3(x, 1.3, 0.3), Vector3.BACK, 0.035)
		hbox("lamp", Vector3(-1.45, 1.05, 0.0), Vector3(0.2, 0.2, 0.2), GUN)
		hbox("lamp_lit", Vector3(-1.45, 1.05, 0.0), Vector3(0.21, 0.08, 0.21), BEAM)
		return Vector3(3.3, 1.6, 1.0)
	for r in 3:
		var n := 6 - (r % 2)
		for i in n:
			var a := ((i + 0.5) / n - 0.5) * 1.5
			_bag(Vector3(sin(a) * 2.2, 0.1 + r * 0.2, cos(a) * 2.2 - 1.75), a, rng)
	for i in 3:   # (a second row against the first's foot)
		var a := (i - 1) * 0.3
		_bag(Vector3(sin(a) * 2.6, 0.1, cos(a) * 2.6 - 1.75), a, rng)
	obox("sheet", Vector3(-0.72, 0.85, 0.26), Vector3(-0.3, 0.1, 1).normalized(), Vector3(1.0, 0.9, 0.04), SHEETR)
	_rugged(Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.35, 0, -0.35)), Vector3(0.9, 0.5, 0.5))
	pole("stake", Vector3(-1.3, 0, 0.2), Vector3(-1.3, 1.7, 0.2), 0.035, 0.03, STEELR, 6, 0)
	_banner(rng, Vector3(-1.28, 1.66, 0.22), Vector3.RIGHT, 0.5, 0.62, Vector3.BACK)
	return Vector3(3.2, 1.7, 1.5)


## The camp's machines, on skids: variant 0 a generator - louvred flanks, a caged fan, an exhaust stack, a lit panel, two fuel
## cells; 1 a signal set - a cabinet of screens under a dish on its own mast, guyed.
static func _generator(rng: RandomNumberGenerator, v: int) -> Vector3:
	for sz in [-1.0, 1.0]:
		bar("skid", Vector3(-1.25, 0.08, float(sz) * 0.5), Vector3(1.25, 0.08, float(sz) * 0.5), 0.16, 0.16, STEELR)
	if v == 0:
		hbox("body", Vector3(-0.15, 0.72, 0), Vector3(1.9, 1.05, 1.0), GUN)
		hbox("hood", Vector3(-0.15, 1.3, 0), Vector3(1.8, 0.14, 0.86), SHEETR)
		for sx in [-1.12, 0.82]:
			for sz in [-1.0, 1.0]:
				hbox("edge", Vector3(sx + (0.02 if sx < 0.0 else -0.02), 0.72, float(sz) * 0.48), Vector3(0.1, 1.09, 0.1), STEELR)
		for sz in [-1.0, 1.0]:
			hbox("well", Vector3(-0.45, 0.8, float(sz) * 0.502), Vector3(1.0, 0.62, 0.02), DARK)
			for k in 6:
				obox("louvre", Vector3(-0.45, 0.56 + k * 0.1, float(sz) * 0.52), Vector3(0, 0.7, float(sz)).normalized(), Vector3(0.98, 0.075, 0.015), STEELR)
			hbox("hatch", Vector3(0.42, 0.75, float(sz) * 0.51), Vector3(0.5, 0.7, 0.03), PANEL)
			hbox("haz", Vector3(-0.15, 0.27, float(sz) * 0.51), Vector3(1.7, 0.1, 0.02), HAZARD)
		hbox("panel", Vector3(0.42, 0.95, 0.535), Vector3(0.34, 0.2, 0.03), DISPLAY_A)
		hbox("lit", Vector3(0.42, 0.72, 0.535), Vector3(0.34, 0.05, 0.02), BEAM)
		K.tube("fan", Vector3(-1.1, 0.75, 0), Vector3(-1.24, 0.75, 0), 0.42, 0.42, 14, {"mats": _m([STEELR, DARK]), "level": 0, "slots": {"side": 0, "cap_a": 0, "cap_b": 1}})
		for k in 4:
			var b := Basis(Vector3.RIGHT, k * PI * 0.25)
			K.box("cage", Vector3(0.02, 0.82, 0.03), Transform3D(b, Vector3(-1.255, 0.75, 0)), {"mats": _m([STEELR]), "level": 0})
		K.tube("stack", Vector3(0.4, 1.34, -0.2), Vector3(0.4, 2.1, -0.2), 0.1, 0.1, 8, {"mats": _m([RUST]), "level": 0})
		K.tube("cowl", Vector3(0.4, 2.08, -0.2), Vector3(0.4, 2.22, -0.2), 0.15, 0.13, 8, {"mats": _m([STEELR]), "level": 0})
		_cell(Transform3D(Basis(), Vector3(1.12, 0.16, 0.26)), 0.22, 0.95)
		_cell(Transform3D(Basis(), Vector3(1.12, 0.16, -0.26)), 0.22, 0.95, PLATE, RED)
		rope([Vector3(0.6, 0.4, 0.5), Vector3(0.9, 0.05, 0.85), Vector3(0.4, 0.04, 1.2), Vector3(-0.5, 0.04, 1.1)], 0.035, 0.0, CHAR)
		return Vector3(2.7, 2.3, 1.7)
	hbox("cab", Vector3(-0.3, 0.86, 0), Vector3(1.5, 1.4, 0.8), GUN)
	hbox("cab_top", Vector3(-0.3, 1.6, 0.05), Vector3(1.64, 0.1, 1.0), STEELR)
	_display(Vector3(-0.3, 1.2, 0.46), Vector3.BACK, 0.9, 0.42)
	hbox("desk", Vector3(-0.3, 0.72, 0.6), Vector3(1.4, 0.07, 0.45), STEELR)
	for k in 5:
		hbox("key", Vector3(-0.8 + k * 0.25, 0.77, 0.62), Vector3(0.14, 0.03, 0.2), [BEAM, GUN, SCREEN, GUN, BEAM][k])
	for k in 3:
		hbox("drawer", Vector3(-0.78 + k * 0.48, 0.42, 0.41), Vector3(0.42, 0.42, 0.03), SHEET)
	pole("mast", Vector3(0.85, 0.1, 0), Vector3(0.85, 4.6, 0), 0.07, 0.045, STEELR, 8, 0)
	for k in 3:
		pipe(Vector3(0.85, 1.0 + k * 0.9, 0), Vector3(0.45, 0.6 + k * 0.45, 0), 0.02)
		K.tube("clamp", Vector3(0.85, 1.4 + k * 1.1, 0), Vector3(0.85, 1.5 + k * 1.1, 0), 0.1, 0.1, 8, {"mats": _m([GUN]), "level": 0})
	_dish(Vector3(0.85, 3.7, 0.14), 0.75, Vector3(0.35, 0.55, 0.8))
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		pipe(Vector3(0.85, 4.3, 0), Vector3(0.85 + cos(a) * 0.95, 0.0, sin(a) * 1.0), 0.01, ROPE)
	hbox("beacon", Vector3(0.85, 4.65, 0), Vector3(0.1, 0.14, 0.1), LAMP)
	return Vector3(2.9, 4.8, 1.9)


## The hoses and cables that run over the ground: thick lines in lazy loops between two junction boxes. Walked over.
static func _cable(rng: RandomNumberGenerator, v: int) -> Vector3:
	var L := 4.6 if v == 0 else 3.4
	for k in 3:
		var path := PackedVector3Array()
		var amp := rng.randf_range(0.35, 0.8)
		var ph := rng.randf() * TAU
		for i in 17:
			var t := i / 16.0
			var e := sin(PI * t)
			path.append(Vector3(lerpf(-L, L, t), 0.035 + 0.02 * k, (k - 1) * 0.14 + e * amp * sin(t * (6.0 + k) + ph)))
		var r: float = [0.06, 0.04, 0.03][k]
		var prof := PackedVector2Array()
		for i in 6:
			prof.append(Vector2(cos(TAU * i / 6.0), sin(TAU * i / 6.0)) * r)
		K.sweep("hose", prof, path, {"mats": _m([[CHAR, DARK, STEELR][k]]), "level": 0, "caps": "open"})
	for s in [-1.0, 1.0]:
		hbox("jbox", Vector3(s * L, 0.2, 0), Vector3(0.5, 0.42, 0.6), GUN, 0.1 * s)
		hbox("jlid", Vector3(s * L, 0.43, 0), Vector3(0.54, 0.06, 0.64), STEELR, 0.1 * s)
		hbox("jlamp", Vector3(s * L, 0.27, 0.31), Vector3(0.24, 0.05, 0.02), BEAM, 0.1 * s)
	if v == 1:   # (a coil left lying)
		var path := PackedVector3Array()
		for i in 49:
			var a := TAU * i / 16.0
			path.append(Vector3(0.6 + cos(a) * (0.5 + 0.03 * (i / 16)), 0.05 + i * 0.0022, 0.9 + sin(a) * (0.5 + 0.03 * (i / 16))))
		K.sweep("coil", PackedVector2Array([Vector2(0.045, 0), Vector2(0, 0.045), Vector2(-0.045, 0), Vector2(0, -0.045)]), path, {"mats": _m([CHAR]), "level": 0, "caps": "open"})
	return Vector3(L * 2.0 + 0.5, 0.5, 2.4)


## Field crates in groups, as the camp's stores stand about: variant 0 a big one, a small one on it and one beside; 1 a stack of
## four; 2 long arms cases beside a tall one; 3 fuel cells on a manifold and a crate; 4 an open case of glowing power cells.
static func _crate(rng: RandomNumberGenerator, s: float, v: int) -> Vector3:
	var at := func(x: float, y: float, z: float, yaw: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z) * s)
	match v:
		0:
			_rugged(at.call(-0.25, 0.0, 0.0, 0.05), Vector3(1.75, 1.15, 1.1) * s)
			_rugged(at.call(-0.5, 1.15, 0.05, 0.3), Vector3(0.85, 0.5, 0.6) * s, true, STEELR)
			_rugged(at.call(1.05, 0.0, 0.2, -0.25), Vector3(0.75, 0.7, 0.75) * s, true, SHEET)
			return Vector3(2.7, 1.7, 1.4) * s
		1:
			_rugged(at.call(-0.62, 0.0, 0.0, 0.0), Vector3(1.15, 0.9, 1.0) * s)
			_rugged(at.call(0.62, 0.0, 0.05, 0.06), Vector3(1.15, 0.9, 1.0) * s, false, STEELR)
			_rugged(at.call(-0.1, 0.9, 0.0, -0.2), Vector3(1.2, 0.75, 0.85) * s)
			_rugged(at.call(0.5, 0.0, 0.9, 0.5), Vector3(0.7, 0.5, 0.55) * s, true, SHEET)
			return Vector3(2.5, 1.7, 2.0) * s
		2:
			for k in 3:
				_rugged(at.call(0.25 + 0.04 * k, 0.32 * k, 0.1, 0.04 * k - 0.03), Vector3(1.65, 0.32, 0.6) * s, k == 1, [GUN, STEELR, GUN][k])
			_rugged(at.call(-1.0, 0.0, 0.0, 0.12), Vector3(0.8, 1.25, 0.8) * s)
			_rifle(0.75 * s, 0.52 * s, -0.12)
			return Vector3(2.5, 1.5, 1.4) * s
		3:
			for k in 3:
				_cell(Transform3D(Basis(), Vector3((k - 1) * s * 0.6 + 0.3, 0.08, -0.15)), s * 0.27, s * (0.98 - 0.1 * (k % 2)), PANEL, [HAZARD, RED, HAZARD][k])
			bar("manifold", Vector3(-s * 0.6 + 0.3, s * 0.72, -0.15), Vector3(s * 0.6 + 0.3, s * 0.72, -0.15), 0.06, 0.06, IRON)
			hbox("skid", Vector3(0.3, 0.05, -0.15), Vector3(s * 1.95, 0.1, s * 0.75), STEELR)
			_rugged(at.call(-0.85, 0.0, 0.55, 0.4), Vector3(0.95, 0.65, 0.65) * s)
			return Vector3(2.6, 1.3, 1.8) * s
		_:
			var xf := Transform3D(Basis(Vector3.UP, 0.2), Vector3(-0.35 * s, 0, 0))
			xbox("tray", xf, Vector3(0, 0.12, 0), Vector3(s * 1.2, 0.24, s * 0.8), GUN)
			for sz in [-1.0, 1.0]:
				xbox("wall", xf, Vector3(0, 0.38, sz * s * 0.38), Vector3(s * 1.2, 0.34, 0.05), GUN)
				xbox("lip", xf, Vector3(0, 0.55, sz * s * 0.38), Vector3(s * 1.24, 0.05, 0.09), STEELR)
			for sx in [-1.0, 1.0]:
				xbox("end", xf, Vector3(sx * s * 0.58, 0.38, 0), Vector3(0.05, 0.34, s * 0.8), STEELR)
			xbox("foam", xf, Vector3(0, 0.36, 0), Vector3(s * 1.1, 0.1, s * 0.7), DARK)
			for i in 6:
				var cx := (i % 3 - 1) * s * 0.34
				var cz := (i / 3 - 0.5) * s * 0.34
				K.tube("pcell", xf * Vector3(cx, 0.36, cz), xf * Vector3(cx, 0.62, cz), 0.1, 0.1, 8, {"mats": _m([STEELR, CORE]), "level": 0, "slots": {"side": 0, "cap_a": 0, "cap_b": 1}})
			K.box("lid", Vector3(s * 1.2, 0.06, s * 0.75), Transform3D(xf.basis * Basis(Vector3.RIGHT, 1.35), xf * Vector3(0, 0.42, -s * 0.52)), {"mats": _m([STEELR]), "level": 0})
			_rugged(at.call(0.95, 0.0, 0.1, -0.2), Vector3(0.95, 0.75, 0.75) * s)
			_rugged(at.call(0.95, 0.75, 0.1, 0.15), Vector3(0.6, 0.4, 0.5) * s, true, SHEET)
			return Vector3(2.6, 1.2, 1.4) * s


## Boulders the camp was built round: angular, broken, a big one and its pieces.
static func _rock_pile(rng: RandomNumberGenerator, r: float, v: int) -> Vector3:
	_boulder(Vector3(0, -0.1, 0), Vector3(r * 2.1, r * (1.5 + 0.25 * v), r * 1.8), rng)
	for i in 3 + v:
		var a := TAU * i / (3 + v) + rng.randf_range(-0.4, 0.4)
		var d := r * rng.randf_range(0.95, 1.2)
		var s := r * rng.randf_range(0.35, 0.75)
		_boulder(Vector3(cos(a) * d, -0.06, sin(a) * d), Vector3(s * 1.4, s, s * 1.2), rng)
	return Vector3(r * 3.2, r * 1.6, r * 3.0)


## Weapon racks. Variant 0: rifles stood in a lit rack before a backboard of sheet, under a strip of red cloth, ammunition cases at
## its ends; 1: an armourer's bench - a vice of a worktop, a rifle on it, tools on the board behind, parts bins below.
static func _rack(rng: RandomNumberGenerator, v: int) -> Vector3:
	var L := 2.4
	for s in [-1.0, 1.0]:
		var x: float = s * (L * 0.5)
		bar("post", Vector3(x, 0.0, -0.2), Vector3(x, 2.15, -0.2), 0.1, 0.1, STEELR)
		bar("foot", Vector3(x, 0.05, -0.55), Vector3(x, 0.05, 0.5), 0.14, 0.1, STEELR)
		bar("stay", Vector3(x, 0.1, -0.52), Vector3(x, 1.2, -0.2), 0.06, 0.06, STEELR)
	hbox("board", Vector3(0, 1.1, -0.22), Vector3(L - 0.1, 1.5, 0.04), SHEET)
	bar("top", Vector3(-L * 0.5 - 0.1, 2.12, -0.2), Vector3(L * 0.5 + 0.1, 2.12, -0.2), 0.1, 0.1, STEELR)
	_awning(rng, Vector3(0, 2.2, -0.3), Vector3(0, 1.95, 0.6), Vector3.RIGHT, L + 0.3, 0.06, 0.08)
	for s in [-1.0, 1.0]:
		pipe(Vector3(s * L * 0.5, 1.7, -0.2), Vector3(s * L * 0.5, 1.98, 0.56), 0.025)
	strip(Vector3(-L * 0.4, 1.86, -0.14), Vector3(L * 0.4, 1.86, -0.14), BEAM, 0.05)
	if v == 0:
		hbox("rest", Vector3(0, 0.1, 0.02), Vector3(L - 0.1, 0.12, 0.34), GUN)
		hbox("bar_low", Vector3(0, 1.24, -0.1), Vector3(L - 0.1, 0.07, 0.12), STEELR)
		for k in 6:
			var x := -0.95 + k * 0.38
			_rifle(x, 0.0, rng.randf_range(-0.1, -0.05))
			hbox("notch", Vector3(x + 0.09, 1.24, -0.02), Vector3(0.03, 0.09, 0.1), GUN)
		_rugged(Transform3D(Basis(Vector3.UP, 1.45), Vector3(L * 0.5 + 0.45, 0, 0.1)), Vector3(0.9, 0.45, 0.5))
		_rugged(Transform3D(Basis(Vector3.UP, 0.2), Vector3(-0.5, 0, 0.62)), Vector3(0.7, 0.34, 0.4), true, STEELR)
		return Vector3(3.3, 2.3, 1.6)
	hbox("bench", Vector3(0, 0.92, 0.18), Vector3(L - 0.05, 0.08, 0.75), PLANK)
	for s in [-1.0, 1.0]:
		hbox("leg", Vector3(s * (L * 0.5 - 0.12), 0.45, 0.45), Vector3(0.1, 0.9, 0.1), STEELR)
	for k in 3:
		_rugged(Transform3D(Basis(Vector3.UP, 0.04 * k), Vector3(-0.72 + k * 0.72, 0.0, 0.15)), Vector3(0.6, 0.5 + 0.08 * (k % 2), 0.5), k != 1, [GUN, SHEET, STEELR][k])
	var lie := Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, 0.15), Vector3(0.55, 1.0, 0.25))
	xbox("receiver", lie, Vector3(0.02, 0.4, 0), Vector3(0.09, 0.4, 0.13), IRON)
	xbox("stock", lie, Vector3(0.02, 0.05, 0), Vector3(0.07, 0.34, 0.1), DARK)
	xbox("cell", lie, Vector3(0.068, 0.42, 0), Vector3(0.012, 0.2, 0.05), CORE)
	K.tube("barrel", lie * Vector3(0.02, 0.6, 0), lie * Vector3(0.02, 1.1, 0), 0.024, 0.02, 6, {"mats": _m([STEEL]), "level": 0})
	hbox("vice", Vector3(0.95, 1.06, 0.3), Vector3(0.2, 0.2, 0.22), GUN)
	for k in 7:   # (tools hung on the board)
		var x := -0.95 + k * 0.3
		hbox("tool", Vector3(x, 1.5 - 0.05 * (k % 3), -0.18), Vector3(0.05, 0.3 + 0.06 * (k % 2), 0.03), [STEEL, IRON, RED][k % 3])
		hbox("tool_head", Vector3(x, 1.64 + 0.02 * (k % 2), -0.18), Vector3(0.13, 0.06, 0.04), [IRON, STEEL, IRON][k % 3])
	return Vector3(2.8, 2.3, 1.5)


## The spoils. Variant 0: open crates of bullion and power cells before a stack under a red tarpaulin; 1: a ship's engine bell and
## torn hull plate on a pallet, a crate and cells beside it.
static func _loot(rng: RandomNumberGenerator, v: int) -> Vector3:
	hbox("pallet", Vector3(0, 0.07, 0), Vector3(2.5, 0.05, 1.9), PLANK)
	for z in [-0.75, 0.0, 0.75]:
		hbox("bearer", Vector3(0, 0.02, z), Vector3(2.4, 0.08, 0.14), PLANK)
	if v == 0:
		_rugged(Transform3D(Basis(), Vector3(-0.45, 0.1, -0.45)), Vector3(1.2, 0.9, 0.8))
		_rugged(Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.65, 0.1, -0.45)), Vector3(0.9, 0.6, 0.75), true, STEELR)
		_awning(rng, Vector3(-0.35, 1.08, -0.45), Vector3(-1.2, 0.35, -0.4), Vector3(0, 0, 1), 1.05, 0.02, 0.02)
		_awning(rng, Vector3(-0.4, 1.08, -0.45), Vector3(0.95, 0.8, -0.45), Vector3(0, 0, 1), 1.05, 0.05, 0.03)
		for t in 2:   # (two trays: ingots in one, cells in the other)
			var xf := Transform3D(Basis(Vector3.UP, 0.15 - 0.4 * t), Vector3(-0.6 + t * 1.15, 0.1, 0.5))
			xbox("tray", xf, Vector3(0, 0.13, 0), Vector3(0.95, 0.26, 0.6), GUN)
			for sz in [-1.0, 1.0]:
				xbox("side", xf, Vector3(0, 0.32, sz * 0.28), Vector3(0.99, 0.16, 0.05), STEELR)
			for sx in [-1.0, 1.0]:
				xbox("end", xf, Vector3(sx * 0.47, 0.32, 0), Vector3(0.05, 0.16, 0.6), STEELR)
			for i in 8:
				var x := (i % 4 - 1.5) * 0.21
				var z := (i / 4 - 0.5) * 0.24
				if t == 0:
					xbox("ingot", xf, Vector3(x, 0.32 + rng.randf_range(0.0, 0.05), z), Vector3(0.15, 0.1, 0.21), BRONZE)
				else:
					K.tube("pcell", xf * Vector3(x, 0.26, z), xf * Vector3(x, 0.44, z), 0.07, 0.07, 8, {"mats": _m([STEELR, CORE]), "level": 0, "slots": {"side": 0, "cap_a": 0, "cap_b": 1}})
			if t == 0:
				for i in 3:
					xbox("ingot", xf, Vector3((i - 1) * 0.24, 0.45, 0.0), Vector3(0.15, 0.1, 0.21), BRONZE)
		return Vector3(2.6, 1.3, 2.0)
	var bell := PackedVector3Array([Vector3(0.2, 0, 0), Vector3(0.24, 0.1, 0), Vector3(0.34, 0.34, 0), Vector3(0.52, 0.66, 0), Vector3(0.72, 0.92, 0), Vector3(0.68, 0.94, 0),
		Vector3(0.48, 0.66, 0), Vector3(0.3, 0.34, 0), Vector3(0.18, 0.12, 0), Vector3(0.14, 0, 0)])
	var o := K.revolve("bell", bell, Vector3.UP, 16, {"mats": _m([STEELR, CHAR]), "level": 1, "caps": "open", "slot_of": func(i: int, _j: int) -> int: return 1 if i >= 5 else 0})
	var bx := Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, PI), Vector3(-0.5, 1.03, 0.05))
	K.place(o, bx)
	for y in [0.2, 0.45]:   # (its stiffening rings)
		K.tube("ring", bx * Vector3(0, y, 0), bx * Vector3(0, y + 0.06, 0), 0.32 + y * 0.35, 0.34 + y * 0.35, 16, {"mats": _m([STEEL]), "level": 0, "caps": "open"})
	K.tube("mount", Vector3(-0.5, 1.0, 0.05), Vector3(-0.5, 1.3, 0.05), 0.22, 0.26, 10, {"mats": _m([GUN]), "level": 0})
	for k in 3:
		var a := TAU * k / 3.0
		pipe(Vector3(-0.5 + cos(a) * 0.26, 1.22, 0.05 + sin(a) * 0.26), Vector3(-0.5 + cos(a) * 0.5, 0.55, 0.05 + sin(a) * 0.5), 0.03, STEEL)
	obox("plate", Vector3(0.45, 0.62, -0.72), Vector3(0.1, 0.35, 1).normalized(), Vector3(1.5, 1.05, 0.06), PLATE)
	obox("plate_red", Vector3(0.62, 0.68, -0.65), Vector3(0.1, 0.35, 1).normalized(), Vector3(0.5, 1.06, 0.03), RED)
	for k in 4:
		obox("rib", Vector3(-0.1 + k * 0.36, 0.6, -0.79), Vector3(0.1, 0.35, 1).normalized(), Vector3(0.06, 1.12, 0.08), STEEL)
	_rugged(Transform3D(Basis(Vector3.UP, -0.2), Vector3(0.7, 0.1, 0.4)), Vector3(0.95, 0.6, 0.65))
	_cell(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.95, 0.88, 0.4)), 0.19, 0.6, PANEL, HAZARD)
	return Vector3(2.6, 1.4, 2.0)


## A market awning: variant 0 a canopy slung from two tall back posts down to two low front posts over a stall table; 1 two
## canopies off a ridge pole; 2 a tarp thrown over a pole and a crate stack.
static func _tent(rng: RandomNumberGenerator, R: float, v: int) -> Vector3:
	var hw := R * 0.7
	var hd := R * 0.55
	match v:
		0:
			for sx in [-1.0, 1.0]:
				pole("post_b", Vector3(sx * hw, 0, -hd), Vector3(sx * hw, 3.3, -hd), 0.07, 0.055, STEELR, 6, 0)
				pole("post_f", Vector3(sx * hw, 0, hd), Vector3(sx * hw, 2.3, hd), 0.06, 0.05, STEELR, 6, 0)
				hbox("foot", Vector3(sx * hw, 0.05, -hd), Vector3(0.3, 0.1, 0.3), CONC)
				hbox("foot", Vector3(sx * hw, 0.05, hd), Vector3(0.28, 0.1, 0.28), CONC)
			pipe(Vector3(-hw, 3.25, -hd), Vector3(hw, 3.25, -hd), 0.04)
			pipe(Vector3(-hw, 2.25, hd), Vector3(hw, 2.25, hd), 0.04)
			_awning(rng, Vector3(0, 3.2, -hd), Vector3(0, 2.22, hd + 0.35), Vector3.RIGHT, hw * 2.0 + 0.5, 0.3, 0.22)
			_counter(rng, Vector3(0, 0, hd * 0.3), hw * 1.4, 0.6, 2)
			for sx in [-1.0, 1.0]:
				strip(Vector3(sx * hw * 0.55, 2.12, -hd * 0.4), Vector3(sx * hw * 0.55, 1.95, hd * 0.8), BEAM, 0.05)
				pipe(Vector3(sx * hw, 2.9, hd), Vector3(sx * (hw + 1.2), 0.0, hd + 1.4), 0.012, ROPE)
			_crate_box(Vector3(-hw * 0.6, 0, -hd * 0.5), Vector3(0.8, 0.6, 0.6), 0.2)
			_crate_box(Vector3(hw * 0.5, 0, -hd * 0.55), Vector3(0.7, 0.9, 0.6), -0.15)
			_tent_fit(rng, hw, hd, 2.9)
			return Vector3(hw * 2.0 + 1.4, 3.4, hd * 2.0 + 1.0)
		1:
			var rid := 3.5
			pole("mast_a", Vector3(-hw, 0, 0), Vector3(-hw, rid, 0), 0.07, 0.055, STEELR, 6, 0)
			pole("mast_b", Vector3(hw, 0, 0), Vector3(hw, rid, 0), 0.07, 0.055, STEELR, 6, 0)
			pipe(Vector3(-hw, rid - 0.02, 0), Vector3(hw, rid - 0.02, 0), 0.035)
			for sz in [-1.0, 1.0]:
				pole("low", Vector3(-hw - 0.2, 0, sz * (hd + 0.6)), Vector3(-hw - 0.2, 1.9, sz * (hd + 0.6)), 0.05, 0.045, STEELR, 6, 0)
				pole("low", Vector3(hw + 0.2, 0, sz * (hd + 0.6)), Vector3(hw + 0.2, 1.9, sz * (hd + 0.6)), 0.05, 0.045, STEELR, 6, 0)
				_awning(rng, Vector3(0, rid - 0.03, 0.0), Vector3(0, 1.95, sz * (hd + 0.75)), Vector3.RIGHT, hw * 2.0 + 0.7, 0.35, 0.2)
			_counter(rng, Vector3(0.1, 0, 0), hw * 1.2, 0.7, 3)
			strip(Vector3(-hw * 0.6, 2.6, -0.3), Vector3(hw * 0.6, 2.6, -0.3), BEAM, 0.05)
			_pennant(rng, Vector3(hw, rid, 0.0), 1.1)
			_tent_fit(rng, hw, hd * 0.9, 2.4)
			return Vector3(hw * 2.0 + 1.0, rid + 1.2, hd * 2.0 + 2.0)
		_:
			# a tarp over a pole and crates, pegged out on the ground
			pole("pole", Vector3(0, 0, 0), Vector3(0, 2.0, 0), 0.05, 0.04, STEELR, 6, 0)
			_crate_box(Vector3(R * 0.45, 0, 0.0), Vector3(0.9, 0.7, 0.7), 0.3)
			_crate_box(Vector3(R * 0.45 + 0.1, 0.7, 0.0), Vector3(0.7, 0.5, 0.6), -0.2)
			_crate_box(Vector3(-R * 0.4, 0, R * 0.2), Vector3(0.8, 0.6, 0.6), 0.5)
			_awning(rng, Vector3(0, 1.95, 0.0), Vector3(R * 0.9, 0.4, 0.2), Vector3(0, 0, 1), R * 0.9, 0.12, 0.12)
			_awning(rng, Vector3(0, 1.95, 0.0), Vector3(-R * 0.8, 0.25, 0.1), Vector3(0, 0, 1), R * 0.9, 0.1, 0.1)
			for sz in [-1.0, 1.0]:
				pole("peg", Vector3(R * 0.9, 0.0, sz * R * 0.46), Vector3(R * 0.9, 0.35, sz * R * 0.46), 0.03, 0.03, STEELR, 4, 0)
				pipe(Vector3(0, 1.9, 0), Vector3(R * 0.9, 0.4, sz * R * 0.46), 0.012, ROPE)
			return Vector3(R * 2.2, 2.1, R * 1.1)


## What a tent holds besides its counter: a windbreak of cloth laced along its back, a rug, stools, a lantern hung in it.
static func _tent_fit(rng: RandomNumberGenerator, hw: float, hd: float, h: float) -> void:
	cloth("windbreak", Vector3(-hw, h * 0.86, -hd), Vector3.RIGHT, Vector3.DOWN, hw * 2.0, h * 0.8, DYED, 7, 0.09, 0.0, 0.014, rng.randf() * TAU, 0)
	pipe(Vector3(-hw, h * 0.87, -hd), Vector3(hw, h * 0.87, -hd), 0.02, ROPE)
	hbox("rug", Vector3(0, 0.015, -hd * 0.3), Vector3(hw * 1.5, 0.03, hd * 0.95), HIDE, 0.05)
	for sx in [-0.42, 0.38]:
		K.tube("stool", Vector3(sx * hw, 0.4, hd * 0.95), Vector3(sx * hw, 0.46, hd * 0.95), 0.19, 0.19, 10, {"mats": _m([PLANK]), "level": 0})
		for k in 3:
			var a := TAU * k / 3.0
			pipe(Vector3(sx * hw + cos(a) * 0.05, 0.4, hd * 0.95 + sin(a) * 0.05), Vector3(sx * hw + cos(a) * 0.2, 0.0, hd * 0.95 + sin(a) * 0.2), 0.018)
	pipe(Vector3(0, h, 0), Vector3(0, h - 0.45, 0), 0.008, CHAR)
	hbox("lantern", Vector3(0, h - 0.55, 0), Vector3(0.14, 0.18, 0.14), LANTERN)
	for y in [-0.45, -0.66]:
		hbox("lantern_cap", Vector3(0, h + y, 0), Vector3(0.2, 0.04, 0.2), GUN)


# --- shacks: stall buildings on a scaffold --------------------------------------------------------------------------



# --- the mast: the lord's scaffold tower ----------------------------------------------------------------------------



# --- lean-to stalls ---------------------------------------------------------------------------------------------------



# --- the palisade: concrete footings, steel panels with mesh, lamp posts, razor wire --------------------------------

## One fence panel (x -len/2 .. len/2; the post at its -x end; +z outward, 0.84 m thick at the foot): a battered concrete footing with
## red bars painted on, a steel frame of chain-link over a dado of sheet, a stepped post with a buttress each side and a lamp block
## (its top at 2.9 m, the wall's top), barbed wire coiled on top (above the wall's solid top), a sagging cable. Variant 0: an amber
## strip lamp and an antenna; 1: a skull banner on the mesh.
static func _stakes(rng: RandomNumberGenerator, len: float, v: int) -> Vector3:
	var x0 := -len * 0.5
	var x1 := len * 0.5
	var xm := (x0 + x1) * 0.5
	var fh := 0.9
	# the footing (sunk FOOT_DEEP into the ground: no gap under it where the ground's drawn lower), its faces leaning in
	var secs := []
	for x in [x0, x1]:
		var ring := PackedVector3Array()
		for q in [[-0.42, -FOOT_DEEP], [0.42, -FOOT_DEEP], [0.42, 0.16], [0.27, 0.42], [0.23, fh], [-0.23, fh], [-0.27, 0.42], [-0.42, 0.16]]:
			ring.append(Vector3(x, float(q[1]), float(q[0])))
		secs.append(ring)
	K.loft("footing", secs, {"mats": _m([CONC]), "level": 0, "caps": "quad"})
	for sz in [-1.0, 1.0]:
		var f := func(x: float, y: float) -> Vector3: return Vector3(x, y, float(sz) * (lerpf(0.27, 0.23, (y - 0.42) / 0.48) + 0.006))
		for k in 2:   # (two red bars, slanting)
			var bx := xm - 0.25 + k * 0.52 + (0.3 if v == 1 else 0.0) - 0.15
			patch(f.call(bx, 0.45), f.call(bx + 0.27, 0.45), f.call(bx + 0.55, 0.86), f.call(bx + 0.28, 0.86), Vector3(0, 0, sz), 0.006, FLAG)
	K.box("cap", Vector3(len, 0.09, 0.54), Transform3D(Basis(), Vector3(xm, fh + 0.02, 0)), {"mats": _m([STEELR]), "level": 0})
	# the frame: top and middle rails, studs; below the middle a dado of sheet, above it the mesh
	var top := 2.55
	K.box("toprail", Vector3(len, 0.2, 0.26), Transform3D(Basis(), Vector3(xm, top, 0)), {"mats": _m([STEELR]), "level": 0})
	K.box("midrail", Vector3(len, 0.12, 0.2), Transform3D(Basis(), Vector3(xm, 1.45, 0)), {"mats": _m([STEELR]), "level": 0})
	K.box("dado", Vector3(len - 0.3, 0.48, 0.06), Transform3D(Basis(), Vector3(xm + 0.15, 1.18, 0)), {"mats": _m([SHEET if v == 0 else SHEETR]), "level": 0})
	# (chain-link of real wire, seen through: two sets of slanting wires)
	var my0 := 1.48
	var my1 := top - 0.08
	var mh := my1 - my0
	var step := 0.17
	var nw := int((len - 0.3 + mh) / step)
	for dirw in [0, 1]:
		for i in range(1, nw):
			var t0 := x0 + 0.3 - mh + i * step
			var pa := Vector2(t0, my0)
			var pb := Vector2(t0 + mh, my1)
			if pa.x < x0 + 0.3:
				pa = Vector2(x0 + 0.3, my0 + (x0 + 0.3 - t0))
			if pb.x > x1:
				pb = Vector2(x1, my0 + (x1 - t0))
			if dirw == 1:
				pa.x = x0 + 0.3 + x1 - pa.x
				pb.x = x0 + 0.3 + x1 - pb.x
			K.tube("wire", Vector3(pa.x, pa.y, 0.006 - 0.012 * dirw), Vector3(pb.x, pb.y, 0.006 - 0.012 * dirw), 0.009, 0.009, 3, {"mats": _m([BLADE]), "level": 0, "caps": "open"})
	for i in 2:
		K.box("stud", Vector3(0.1, top - fh - 0.1, 0.17), Transform3D(Basis(), Vector3(x0 + 0.95 + i * 0.85, (top + fh) * 0.5, 0)), {"mats": _m([GUN]), "level": 0})
	rope([Vector3(x0 + 0.6, 2.42, 0.13), Vector3(x1 - 0.5, 2.42, 0.13)], 0.02, 0.26, CHAR)   # (a cable drooping across the mesh)
	for sz in [-1.0, 1.0]:
		var z: float = sz
		pipe(Vector3(x0, 0.2, z * 0.46), Vector3(x1, 0.2, z * 0.46), 0.045, STEELR)   # (a conduit along the foot, in clamps)
		for cx in [x0 + 0.62, xm + 0.35, x1 - 0.5]:
			hbox("clamp", Vector3(float(cx), 0.2, z * 0.45), Vector3(0.14, 0.24, 0.16), GUN)
		obox("joint", Vector3(xm + 0.72, 0.66, z * 0.253), Vector3(0, 0.12, z).normalized(), Vector3(0.025, 0.42, 0.012), DARK)   # (between two castings)
		for bx in [x0 + 0.42, x1 - 0.42]:   # (brackets where the rails meet the posts)
			obox("bracket", Vector3(float(bx), top, z * 0.14), Vector3(0, 0, z), Vector3(0.22, 0.3, 0.03), GUN)
			bolt(Vector3(float(bx), top + 0.07, z * 0.155), Vector3(0, 0, z), 0.03)
			bolt(Vector3(float(bx), top - 0.07, z * 0.155), Vector3(0, 0, z), 0.03)
		obox("inset", Vector3(x0, 2.1, z * 0.225), Vector3(0, 0, z), Vector3(0.14, 0.62, 0.012), FLAG)
	# the post at the -x end: a stepped concrete base, a buttress each side, the steel shaft, the head
	K.box("post_base", Vector3(0.7, 0.6 + FOOT_DEEP, 0.96), Transform3D(Basis(), Vector3(x0, (0.6 - FOOT_DEEP) * 0.5, 0)), {"mats": _m([CONC]), "level": 0})
	K.box("post_base2", Vector3(0.52, 0.55, 0.66), Transform3D(Basis(), Vector3(x0, 0.85, 0)), {"mats": _m([CONC]), "level": 0})
	K.box("shaft", Vector3(0.36, 1.5, 0.44), Transform3D(Basis(), Vector3(x0, 1.8, 0)), {"mats": _m([STEELR]), "level": 0})
	for sz in [-1.0, 1.0]:
		var z: float = sz
		var bs := []   # (the buttress: a wedge of concrete up to the shaft, a slot of light let into it)
		for dx in [-0.17, 0.17]:
			var ring := PackedVector3Array()
			for q in [[0.2, 0.3], [0.78, 0.3], [0.78, 0.62], [0.4, 1.75], [0.2, 1.75], [0.2, 1.0]]:
				ring.append(Vector3(x0 + float(dx), float(q[1]), float(q[0]) * z))
			bs.append(ring)
		K.loft("buttress", bs, {"mats": _m([CONC]), "level": 0, "caps": "quad"})
		K.box("buttress_foot", Vector3(0.44, 0.36 + FOOT_DEEP, 0.5), Transform3D(Basis(), Vector3(x0, (0.36 - FOOT_DEEP) * 0.5, z * 0.62)), {"mats": _m([CONC]), "level": 0})
		var sl := Vector3(0, 0.38, 1.13 * z).normalized()
		obox("slot", Vector3(x0, 1.2, z * 0.592), sl, Vector3(0.14, 0.5, 0.03), DARK)
		var su := sl.cross(Vector3.RIGHT).normalized() * (1.0 if sl.cross(Vector3.RIGHT).y > 0.0 else -1.0)
		var rc := Vector3(x0, 1.2, z * 0.604)
		pipe(rc - su * 0.22, rc + su * 0.02, 0.04, BRONZE)   # (the ram in it, that takes a blow)
		pipe(rc + su * 0.02, rc + su * 0.21, 0.022, BLADE)
		obox("slot_lit", rc + su * 0.33 + sl * 0.012, sl, Vector3(0.09, 0.05, 0.02), BEAM)
		for y in [1.95, 2.25]:
			K.box("fin", Vector3(0.42, 0.07, 0.5), Transform3D(Basis(), Vector3(x0, y, 0)), {"mats": _m([GUN]), "level": 0})
	if v == 0:
		K.box("head", Vector3(0.66, 0.46, 0.62), Transform3D(Basis(), Vector3(x0, 2.67, 0)), {"mats": _m([GUN]), "level": 0})
		K.box("head_lip", Vector3(0.74, 0.08, 0.7), Transform3D(Basis(), Vector3(x0, 2.48, 0)), {"mats": _m([STEELR]), "level": 0})
		for sz in [-1.0, 1.0]:
			K.box("head_well", Vector3(0.5, 0.2, 0.02), Transform3D(Basis(), Vector3(x0, 2.7, sz * 0.312)), {"mats": _m([DARK]), "level": 0})
			K.box("head_lamp", Vector3(0.42, 0.12, 0.02), Transform3D(Basis(), Vector3(x0, 2.7, sz * 0.322)), {"mats": _m([BEAM]), "level": 0})
			K.box("lamp_well", Vector3(0.94, 0.17, 0.04), Transform3D(Basis(), Vector3(xm + 0.2, 2.36, sz * 0.13)), {"mats": _m([GUN]), "level": 0})
			K.box("lamp_strip", Vector3(0.8, 0.09, 0.02), Transform3D(Basis(), Vector3(xm + 0.2, 2.36, sz * 0.156)), {"mats": _m([BEAM]), "level": 0})
		K.box("head_cap", Vector3(0.44, 0.06, 0.4), Transform3D(Basis(), Vector3(x0, 2.93, 0)), {"mats": _m([STEELR]), "level": 0})
		pole("antenna", Vector3(x0, 2.93, 0), Vector3(x0, 3.7, 0), 0.03, 0.012, STEELR, 4, 0)
	else:
		K.box("head", Vector3(0.52, 0.32, 0.54), Transform3D(Basis(), Vector3(x0, 2.6, 0)), {"mats": _m([GUN]), "level": 0})
		K.box("head_cap", Vector3(0.6, 0.07, 0.62), Transform3D(Basis(), Vector3(x0, 2.79, 0)), {"mats": _m([STEELR]), "level": 0})
		K.box("head_lamp", Vector3(0.3, 0.1, 0.02), Transform3D(Basis(), Vector3(x0, 2.6, 0.28)), {"mats": _m([BEAM]), "level": 0})
		pole("antenna", Vector3(x0, 2.8, 0), Vector3(x0, 3.2, 0), 0.025, 0.01, STEELR, 4, 0)
		_banner(rng, Vector3(xm - 0.22, top + 0.02, 0.15), Vector3.RIGHT, 0.86, 1.35, Vector3.BACK)
	# the barbed wire coiled along the top, a sagging cable above it
	var path := PackedVector3Array()
	var turns := 7.0
	var steps := 56
	for i in steps + 1:
		var t := float(i) / steps
		var a := TAU * turns * t
		path.append(Vector3(x0 + 0.3 + (len - 0.3) * t, top + 0.34 + sin(a) * 0.2, cos(a) * 0.2))
	var prof := PackedVector2Array([Vector2(0.012, 0), Vector2(0, 0.012), Vector2(-0.012, 0), Vector2(0, -0.012)])
	K.sweep("wire", prof, path, {"mats": _m([BLADE]), "level": 0, "caps": "open"})
	rope([Vector3(x0, 2.8, 0.14), Vector3(x1, 2.8, 0.14)], 0.02, 0.28, CHAR)
	return Vector3(len, 3.7, 1.7)


## A gate leaf (one of two sliding along the palisade's line): x across (-GATE_LEN/2..+GATE_LEN/2), z its thickness (+z outward):
## a slab of sheet set deep in a heavy frame, a big X of girders across it with a hub and corner plates on both faces, a hazard
## board along its foot, hinge and latch blocks, rollers on a rail.
static func _gate(_rng: RandomNumberGenerator) -> Vector3:
	var L := GATE_LEN
	var hx := L * 0.5
	var H := GATE_H
	K.box("slab", Vector3(L - 0.1, H - 0.14, 0.08), Transform3D(Basis(), Vector3(0, 0.1 + (H - 0.14) * 0.5, 0)), {"mats": _m([SHEET]), "level": 0})
	var ya := 1.0
	var yb := H - 0.32
	var ym := (ya + yb) * 0.5
	for sz in [-1.0, 1.0]:
		var z: float = sz * 0.1
		for sx in [-1.0, 1.0]:
			K.box("stile", Vector3(0.26, H - 0.06, 0.16), Transform3D(Basis(), Vector3(sx * (hx - 0.14), 0.08 + (H - 0.06) * 0.5, z)), {"mats": _m([GUN]), "level": 0})
		for q in [[H - 0.1, 0.26], [0.84, 0.2], [0.2, 0.22]]:
			K.box("rail", Vector3(L - 0.5, float(q[1]), 0.15), Transform3D(Basis(), Vector3(0, float(q[0]), z)), {"mats": _m([GUN]), "level": 0})
		var ax := hx - 0.34
		bar("brace_a", Vector3(-ax, ya, z), Vector3(ax, yb, z), 0.13, 0.2, STEELR)
		bar("brace_b", Vector3(-ax, yb, z), Vector3(ax, ya, z), 0.125, 0.2, STEELR)
		bar("ridge_a", Vector3(-ax, ya, z + sz * 0.07), Vector3(ax, yb, z + sz * 0.07), 0.03, 0.07, GUN)
		bar("ridge_b", Vector3(-ax, yb, z + sz * 0.068), Vector3(ax, ya, z + sz * 0.068), 0.03, 0.07, GUN)
		K.box("cross", Vector3(0.46, 0.46, 0.1), Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(0, ym, z + sz * 0.05)), {"mats": _m([GUN]), "level": 0})
		K.tube("hub", Vector3(0, ym, z + sz * 0.09), Vector3(0, ym, z + sz * 0.14), 0.15, 0.13, 10, {"mats": _m([STEELR]), "level": 0})
		K.tube("hub_lamp", Vector3(0, ym, z + sz * 0.14), Vector3(0, ym, z + sz * 0.15), 0.07, 0.07, 10, {"mats": _m([BEAM]), "level": 0})
		for sx in [-1.0, 1.0]:
			for yy in [ya, yb]:
				K.box("gusset", Vector3(0.36, 0.36, 0.07), Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(sx * (hx - 0.3), yy, z + sz * 0.06)), {"mats": _m([STEELR]), "level": 0})
				bolt(Vector3(sx * (hx - 0.3), yy, z + sz * 0.095), Vector3(0, 0, sz), 0.045)
		K.box("hazard_f", Vector3(L - 0.5, 0.42, 0.05), Transform3D(Basis(), Vector3(0, 0.52, z)), {"mats": _m([GUN]), "level": 0})
		K.box("hazard", Vector3(L - 0.72, 0.28, 0.025), Transform3D(Basis(), Vector3(0, 0.52, z + sz * 0.035)), {"mats": _m([HAZARD]), "level": 0})
		K.box("lamp", Vector3(0.7, 0.07, 0.02), Transform3D(Basis(), Vector3(0, H - 0.1, z + sz * 0.085)), {"mats": _m([BEAM]), "level": 0})
	for sx in [-1.0, 1.0]:
		for yy in [0.6, 1.5, 2.3]:
			K.box("hinge", Vector3(0.18, 0.26, 0.42), Transform3D(Basis(), Vector3(sx * (hx - 0.05), yy, 0)), {"mats": _m([STEELR]), "level": 0})
		for sz in [-1.0, 1.0]:
			var z: float = sz
			for yy in [0.6, 2.3]:   # (the hinge's strap across the stile, its pin)
				obox("hinge_strap", Vector3(sx * (hx - 0.26), yy, z * 0.19), Vector3(0, 0, z), Vector3(0.42, 0.13, 0.03), GUN)
				pipe(Vector3(sx * (hx - 0.03), yy - 0.18, z * 0.2), Vector3(sx * (hx - 0.03), yy + 0.18, z * 0.2), 0.045, GUN)
			for yy in [0.12, 0.36, 1.05, 1.32, 1.72, 2.0, 2.52]:
				bolt(Vector3(sx * (hx - 0.2), yy, z * 0.18), Vector3(0, 0, z), 0.032)
			pipe(Vector3(sx * (hx - 0.33), 1.16, z * 0.2), Vector3(sx * (hx - 0.33), 1.84, z * 0.2), 0.035, BRONZE)   # (the bolts' rod)
			for yy in [1.2, 1.5, 1.8]:
				obox("keeper", Vector3(sx * (hx - 0.33), yy, z * 0.19), Vector3(0, 0, z), Vector3(0.13, 0.07, 0.06), GUN)
	for sz in [-1.0, 1.0]:   # (the slab's plates: seams between them)
		for k in 5:
			K.box("seam", Vector3(0.022, H - 1.3, 0.012), Transform3D(Basis(), Vector3((k - 2) * 0.42, 1.68, float(sz) * 0.043)), {"mats": _m([DARK]), "level": 0})
	for sx in [-0.7, 0.7]:
		pole("roller", Vector3(sx * hx, 0.09, -0.09), Vector3(sx * hx, 0.09, 0.09), 0.09, 0.09, DARK, 10, 1)
	return Vector3(L, H, 0.52)


## The lamp tower at a gate: a stepped, tapering concrete foot with red bars, a tall steel shaft with ribs up its corners and lit
## slits, a wide lamp block with big amber windows under a lipped cap, aerials, a skull banner on its outer face. +z faces out of the camp.
static func _gatepost(rng: RandomNumberGenerator) -> Vector3:
	var H := 4.2
	K.box("foot", Vector3(1.15, 0.45 + FOOT_DEEP, 1.15), Transform3D(Basis(), Vector3(0, (0.45 - FOOT_DEEP) * 0.5, 0)), {"mats": _m([CONC]), "level": 0})
	var secs := []
	for q in [[0.45, 0.52], [1.3, 0.4], [1.55, 0.34]]:
		var r: float = q[1]
		secs.append(PackedVector3Array([Vector3(-r, float(q[0]), -r), Vector3(r, float(q[0]), -r), Vector3(r, float(q[0]), r), Vector3(-r, float(q[0]), r)]))
	K.loft("foot2", secs, {"mats": _m([CONC]), "level": 0, "caps": "quad", "rail_auto": false})
	for rot in 4:
		var bs := Basis(Vector3.UP, rot * PI * 0.5)
		var f := func(x: float, y: float) -> Vector3: return bs * Vector3(x, y, lerpf(0.52, 0.4, (y - 0.45) / 0.85) + 0.006)
		patch(f.call(-0.3, 0.52), f.call(-0.05, 0.52), f.call(0.25, 1.0), f.call(0.0, 1.0), bs * Vector3.BACK, 0.006, FLAG)
		K.box("rib", Vector3(0.12, H - 1.4, 0.12), Transform3D(bs, bs * Vector3(0.24, 1.4 + (H - 1.4) * 0.5, 0.24)), {"mats": _m([GUN]), "level": 0})
		if rot != 0:
			K.box("slit_well", Vector3(0.2, 1.0, 0.02), Transform3D(bs, bs * Vector3(0, 2.6, 0.255)), {"mats": _m([DARK]), "level": 0})
			K.box("slit", Vector3(0.1, 0.86, 0.02), Transform3D(bs, bs * Vector3(0, 2.6, 0.266)), {"mats": _m([BEAM]), "level": 0})
		K.box("window_well", Vector3(0.84, 0.3, 0.03), Transform3D(bs, bs * Vector3(0, H + 0.2, 0.555)), {"mats": _m([DARK]), "level": 0})
		K.box("window", Vector3(0.72, 0.18, 0.02), Transform3D(bs, bs * Vector3(0, H + 0.2, 0.574)), {"mats": _m([BEAM]), "level": 0})
		K.box("corbel", Vector3(0.14, 0.34, 0.26), Transform3D(bs, bs * Vector3(0, H - 0.32, 0.36)), {"mats": _m([STEELR]), "level": 0})
	K.box("shaft", Vector3(0.5, H - 1.3, 0.5), Transform3D(Basis(), Vector3(0, 1.3 + (H - 1.3) * 0.5, 0)), {"mats": _m([STEELR]), "level": 0})
	for sy in [1.75, 3.4]:
		K.box("band", Vector3(0.66, 0.12, 0.66), Transform3D(Basis(), Vector3(0, sy, 0)), {"mats": _m([STEELR]), "level": 0})
	K.box("block_lip", Vector3(1.22, 0.1, 1.22), Transform3D(Basis(), Vector3(0, H - 0.12, 0)), {"mats": _m([STEELR]), "level": 0})
	_cb("block", Transform3D(), Vector3(0, H + 0.2, 0), Vector3(1.12, 0.68, 1.12), GUN, 0.12)
	for rot in 4:
		var bb := Basis(Vector3.UP, rot * PI * 0.5)
		for sx in [-0.38, 0.38]:
			for sy in [-0.12, 0.5]:
				bolt(bb * Vector3(float(sx), H + 0.02 + float(sy) * 0.72, 0.56), bb * Vector3.BACK, 0.035)
		pipe(bb * Vector3(0.17, 1.6, 0.3), bb * Vector3(0.17, H - 0.2, 0.3), 0.026, CHAR)
	K.box("block_cap", Vector3(1.24, 0.12, 1.24), Transform3D(Basis(), Vector3(0, H + 0.58, 0)), {"mats": _m([STEELR]), "level": 0})
	K.box("crown", Vector3(0.7, 0.24, 0.7), Transform3D(Basis(), Vector3(0, H + 0.76, 0)), {"mats": _m([GUN]), "level": 0})
	K.tube("turret", Vector3(0.2, H + 0.85, 0.15), Vector3(0.2, H + 1.2, 0.15), 0.12, 0.09, 8, {"mats": _m([STEELR]), "level": 0})
	pole("antenna", Vector3(-0.2, H + 0.85, -0.1), Vector3(-0.2, H + 2.3, -0.1), 0.035, 0.01, STEELR, 4, 0)
	pole("antenna", Vector3(0.05, H + 0.85, -0.2), Vector3(0.05, H + 1.7, -0.2), 0.025, 0.01, STEELR, 4, 0)
	_banner(rng, Vector3(-0.42, 3.72, 0.3), Vector3.RIGHT, 0.84, 1.75, Vector3.BACK)
	return Vector3(1.3, H + 2.3, 1.3)


# --- the big pieces (VERSION 6): the lord's compound, the stall buildings, the stalls ---------------------------------

const DISPLAY := "pirate.display"
const DISPLAY_A := "pirate.display_amber"


## A solid box: drawn (rusted / gunmetal ...) and recorded in `sol` as [centre xz, half xz, y0, y1] in the piece's frame - the
## director's collision boxes, exactly the drawn ones.
static func _sb(sol: Array, id: String, c: Vector3, size: Vector3, mat: String) -> void:
	K.box(id, size, Transform3D(Basis(), c), {"mats": _m([mat]), "level": 0})
	sol.append([Vector2(c.x, c.z), Vector2(size.x * 0.5, size.z * 0.5), c.y - size.y * 0.5, c.y + size.y * 0.5])


## A wall-mounted display: framed, with mounts behind and an amber under-light, its lit screen facing `out`.
static func _display(c: Vector3, out: Vector3, w: float, h: float, mat := DISPLAY) -> void:
	obox("disp_frame", c, out, Vector3(w + 0.26, h + 0.26, 0.14), GUN)
	obox("disp", c + out * 0.075, out, Vector3(w, h, 0.02), mat)
	var side := Vector3.UP.cross(out).normalized()
	for s in [-1.0, 1.0]:
		var sf: float = s
		obox("disp_mount", c - out * 0.15 + side * sf * w * 0.32, out, Vector3(0.16, h * 0.8, 0.22), STEELR)
	obox("disp_light", c - Vector3(0, h * 0.5 + 0.2, 0) + out * 0.05, out, Vector3(w * 0.5, 0.05, 0.03), BEAM)


## An axis-aligned crate with its collision box (no yaw, so the box is the drawn one).
static func _crate_s(sol: Array, c: Vector3, size: Vector3, amber := true) -> void:
	sol.append([Vector2(c.x, c.z), Vector2(size.x * 0.5, size.z * 0.5), c.y, c.y + size.y])
	_rugged(Transform3D(Basis(), c), size, amber)


## A rugged field crate on its floor point (frame xf): a chamfered shell on skids, a deep lid with a gasket line, corner armour,
## pressed ribs on every side, over-centre latches, and in each long side a recessed handle lit amber (`amber`). `skin` its shell.
static func _rugged(xf: Transform3D, size: Vector3, amber := true, skin := GUN) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var H := size.y
	var big := minf(size.x, H) > 0.45   # (a small one: no fittings nobody would see)
	var k := clampf(minf(H, size.z) * 0.13, 0.03, 0.12)   # (how deep its edges are cut)
	var lid := H * 0.7
	var ARM := GUN if skin == STEELR else STEELR   # (its fittings stand out from its shell)
	_cb("shell", xf, Vector3(0, (0.05 + lid) * 0.5, 0), Vector3(size.x - 0.05, lid - 0.05, size.z - 0.05), skin, k, false)
	xbox("gasket", xf, Vector3(0, lid + 0.012, 0), Vector3(size.x - 0.12, 0.03, size.z - 0.12), DARK)
	_cb("lid", xf, Vector3(0, (lid + 0.024 + H - 0.03) * 0.5, 0), Vector3(size.x, H - lid - 0.054, size.z), skin, k)
	for sx in [-1.0, 1.0]:
		var x: float = sx
		xbox("skid", xf, Vector3(x * hx * 0.62, 0.03, 0), Vector3(0.12, 0.06, size.z - 0.06), DARK)
		# a strap over the lid and down both long sides to a latch
		var px := x * size.x * 0.31
		xbox("strap", xf, Vector3(px, H - 0.022, 0), Vector3(size.x * 0.09, 0.03, size.z - k * 1.7), ARM)
		for sz in [-1.0, 1.0]:
			var z: float = sz
			xbox("strap", xf, Vector3(px, (lid + H) * 0.5, z * (hz + 0.004)), Vector3(size.x * 0.09, H - lid - k * 1.6, 0.03), ARM)
			xbox("strap", xf, Vector3(px, lid * 0.5, z * (hz - 0.016)), Vector3(size.x * 0.09, lid - 0.1, 0.026), ARM)
			xbox("latch", xf, Vector3(px, lid, z * (hz + 0.008)), Vector3(size.x * 0.065, 0.13, 0.045), GUN if ARM == STEELR else STEELR)
			_cb("shoe", xf, Vector3(x * (hx - 0.07), 0.1, z * (hz - 0.07)), Vector3(0.17, 0.16, 0.17), ARM, 0.04, false)
		if big:   # (a carrying handle in each end, pressed bands round it)
			for y in [0.24, 0.76]:
				xbox("band", xf, Vector3(x * (hx - 0.02), lid * float(y), 0), Vector3(0.025, 0.045, size.z - k * 2.6), ARM)
			var hw := size.z * 0.2
			var a := xf * Vector3(x * (hx - 0.03), lid * 0.58, -hw)
			var b := xf * Vector3(x * (hx - 0.03), lid * 0.58, hw)
			var out := xf.basis * Vector3(x * 0.075, -0.02, 0)
			pipe(a, a + out, 0.02, GUN)
			pipe(b, b + out, 0.02, GUN)
			pipe(a + out, b + out, 0.022, GUN)
	if big:   # (the lid's grab bars)
		for sz in [-1.0, 1.0]:
			var z := float(sz) * hz * 0.42
			var a := xf * Vector3(-size.x * 0.13, H - 0.03, z)
			var b := xf * Vector3(size.x * 0.13, H - 0.03, z)
			var up := xf.basis * Vector3(0, 0.055, 0)
			pipe(a, a + up, 0.02, GUN)
			pipe(b, b + up, 0.02, GUN)
			pipe(a + up, b + up, 0.022, GUN)
		xbox("lid_plate", xf, Vector3(0, H - 0.024, 0), Vector3(size.x * 0.4, 0.022, size.z * 0.5), ARM)
	for sz in [-1.0, 1.0]:   # (the lit recess: a heavy frame, a dark well, the bar of light in it; under it a stencilled plate)
		var z: float = sz
		var w := size.x * 0.42
		var y := lid * 0.68
		var h := clampf(lid * 0.24, 0.1, 0.22)
		_cb("well_frame", Transform3D(xf.basis * Basis(Vector3.RIGHT, PI * 0.5 * z), xf * Vector3(0, y, z * (hz - 0.02))), Vector3.ZERO, Vector3(w, 0.045, h), ARM, 0.03, false)
		xbox("well", xf, Vector3(0, y, z * (hz + 0.004)), Vector3(w * 0.86, h * 0.62, 0.012), DARK)
		xbox("well_lit", xf, Vector3(0, y, z * (hz + 0.012)), Vector3(w * 0.76, h * 0.36, 0.016), BEAM if amber else GUN)
		if big:
			xbox("plate", xf, Vector3(-size.x * 0.06, lid * 0.3, z * (hz - 0.018)), Vector3(w * 0.7, lid * 0.24, 0.022), ARM)
			xbox("stencil", xf, Vector3(-size.x * 0.06, lid * 0.3, z * (hz - 0.004)), Vector3(w * 0.4, 0.025, 0.006), CHAR)


## A deck slab (walkable: a floor for the director) with its collision box; a front lip.
static func _deck_s(sol: Array, c: Vector3, w: float, d: float) -> void:
	_sb(sol, "deck", c, Vector3(w, 0.12, d), STEELR)
	K.box("deck_beam", Vector3(w, 0.2, 0.08), Transform3D(Basis(), c + Vector3(0, -0.14, d * 0.5 - 0.1)), {"mats": _m([GUN]), "level": 0})
	K.box("deck_beam", Vector3(w, 0.2, 0.08), Transform3D(Basis(), c + Vector3(0, -0.14, -d * 0.5 + 0.1)), {"mats": _m([GUN]), "level": 0})


## A stair from a (foot) to b (top) w wide: each tread a floor (a collision slab), two stringers, a handrail on each side.
static func _stair_s(sol: Array, a: Vector3, b: Vector3, w: float) -> void:
	var run := b - a
	var n := maxi(3, int(absf(run.y) / 0.2))
	var hz := Vector3(run.x, 0, run.z)
	var along_x := absf(hz.x) > absf(hz.z)
	var side := Vector3.UP.cross(hz.normalized()).normalized()
	for i in n:
		var t := (i + 1.0) / n
		var p := a + run * t
		var step_len := absf(hz.x if along_x else hz.z) / n
		var size := Vector3(step_len + 0.02, 0.1, w) if along_x else Vector3(w, 0.1, step_len + 0.02)
		_sb(sol, "tread", Vector3(p.x, p.y - 0.05, p.z), size, STEELR)
	for s in [-1.0, 1.0]:
		var sf: float = s
		bar("stringer", a + side * sf * (w * 0.5 + 0.03) - Vector3(0, 0.1, 0), b + side * sf * (w * 0.5 + 0.03) - Vector3(0, 0.1, 0), 0.05, 0.2, GUN)
		pipe(a + side * sf * (w * 0.5 + 0.03) + Vector3(0, 0.95, 0), b + side * sf * (w * 0.5 + 0.03) + Vector3(0, 0.95, 0), 0.03)
		for k in 4:
			var q := a.lerp(b, (k + 0.5) / 4.0) + side * sf * (w * 0.5 + 0.03)
			pipe(q - Vector3(0, 0.15, 0), q + Vector3(0, 0.95, 0), 0.025)


## A glass lean-to roof from the high edge (centre a) to the low (b), w across, panes about 1.5 m. Solid (`sol` given):
## a stair of thin flat boxes down its slope, like the awning's - each step under a walker's STEP, so it's a roof you
## stand on and bump into, never sink through (2026-12-16: you sank into the stalls' roofs).
static func _glass_roof_n(a: Vector3, b: Vector3, w: float, sol = null) -> void:
	var wd := Vector3.RIGHT
	var nrm := (b - a).normalized().cross(wd).normalized()
	if nrm.y < 0.0:
		nrm = -nrm
	var n := maxi(2, int(w / 1.5))
	for i in n:
		var x0 := (float(i) / n - 0.5) * w + 0.03
		var x1 := (float(i + 1) / n - 0.5) * w - 0.03
		K.panel("pane", a + wd * x0 + nrm * 0.04, a + wd * x1 + nrm * 0.04, b + wd * x1 + nrm * 0.04, b + wd * x0 + nrm * 0.04, 0.025, {"mats": _m([[GLASS, GLASS, SHEET, GLASS, STEELR][(i * 3 + int(absf(a.x) * 7.0)) % 5]]), "level": 0})
		if i % 3 == 1:   # (a sheet laid over a hole, weighted down)
			var p0 := a.lerp(b, 0.3) + wd * (x0 - 0.1) + nrm * 0.075
			var p1 := a.lerp(b, 0.78) + wd * (x0 - 0.02) + nrm * 0.075
			K.panel("roof_patch", p0, p0 + wd * (x1 - x0) * 0.8, p1 + wd * (x1 - x0) * 0.75, p1, 0.02, {"mats": _m([SHEETR if i % 2 == 0 else SHEET]), "level": 0})
	for i in n + 1:
		var x := (float(i) / n - 0.5) * w
		bar("rafter", a + wd * x + nrm * 0.03, b + wd * x + nrm * 0.03, 0.07, 0.11, GUN)
	bar("purlin", a - wd * w * 0.5, a + wd * w * 0.5, 0.08, 0.1, STEELR)
	bar("lip", b - wd * w * 0.5, b + wd * w * 0.5, 0.08, 0.12, STEELR)
	if sol is Array:
		var rows := maxi(2, int(ceil(Vector2(b.x - a.x, b.z - a.z).length() / 0.6)))
		for i in rows:
			var c0 := a.lerp(b, float(i) / rows)
			var c1 := a.lerp(b, float(i + 1) / rows)
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for q: Vector3 in [c0 - wd * w * 0.5, c0 + wd * w * 0.5, c1 - wd * w * 0.5, c1 + wd * w * 0.5]:
				lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.z))
				hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.z))
			var y1 := maxf(c0.y, c1.y) + 0.08
			sol.append([(lo + hi) * 0.5, (hi - lo) * 0.5, y1 - 0.2, y1])


## A long stall under a glass roof: a back wall carrying big displays, posts and braces, a counter with desk monitors, amber strip
## lamps under the eaves. x0..x1 across, zb the back wall, zf the posts' line, H the back wall's height. Collision: wall, counter, posts.
static func _stall_block(rng: RandomNumberGenerator, sol: Array, x0: float, x1: float, zb: float, zf: float, H: float, amb := false) -> void:
	var W := x1 - x0
	var xm := (x0 + x1) * 0.5
	var Hf := H - 1.5
	_wb(sol, "wall", x0, x1, 0.0, H, zb - 0.1, zb + 0.1, GUN)
	var cnt := maxi(1, int(W / 7.0))
	for i in cnt:
		var cx := x0 + W * (i + 0.5) / cnt
		_display(Vector3(cx, 3.0 if H > 4.0 else 2.8, zb + 0.17), Vector3.BACK, 1.1, 0.7, DISPLAY_A if (amb and i % 2 == 1) else DISPLAY)
	for i in maxi(2, int(W / 3.4)):
		var cx := x0 + W * (i + 0.5) / maxi(2, int(W / 3.4))
		K.box("poster", Vector3(0.9, 0.55, 0.03), Transform3D(Basis(), Vector3(cx, H - 0.7, zb + 0.12)), {"mats": _m([CANR]), "level": 0})
	for i in cnt:   # (the wall between the screens, worked at)
		var wa := x0 + W * i / cnt + 0.3
		var wm := x0 + W * (i + 0.5) / cnt
		_wall_kit(rng, wa, wm - 0.8, 0.95, zb + 0.1)
		_wall_kit(rng, wm + 0.8, wa + W / cnt - 0.6, 0.95, zb + 0.1)
	var np := maxi(2, int(round(W / 3.2)))
	for i in np + 1:
		var x := x0 + W * i / np
		_post(sol, x, zf, 0.0, Hf, 0.18, 0.0)
		pipe(Vector3(x, Hf, zf), Vector3(x, H - 0.3, zb + 0.12), 0.045)
		if i < np:   # (knees to the header)
			pipe(Vector3(x, Hf - 0.75, zf), Vector3(x + 0.7, Hf, zf), 0.035)
			pipe(Vector3(x + W / np, Hf - 0.75, zf), Vector3(x + W / np - 0.7, Hf, zf), 0.035)
	bar("header", Vector3(x0, Hf + 0.05, zf), Vector3(x1, Hf + 0.05, zf), 0.18, 0.2, GUN)
	bar("topbar", Vector3(x0, H + 0.1, zb + 0.15), Vector3(x1, H + 0.1, zb + 0.15), 0.18, 0.2, GUN)
	_glass_roof_n(Vector3(xm, H + 0.05, zb + 0.2), Vector3(xm, Hf + 0.1, zf + 0.5), W, sol)
	for i in np:
		var cx := x0 + W * (i + 0.5) / np
		strip(Vector3(cx - 0.8, Hf - 0.18, zf - 0.35), Vector3(cx + 0.8, Hf - 0.18, zf - 0.35), BEAM, 0.07)
		strip(Vector3(cx - 0.8, H - 0.5, zb + 1.0), Vector3(cx + 0.8, H - 0.5, zb + 1.0), BEAM, 0.06)
	var zc := zf - 1.1
	_sb(sol, "counter", Vector3(xm, 0.5, zc), Vector3(W - 0.5, 1.0, 0.9), GUN)
	_sb(sol, "counter_top", Vector3(xm, 1.05, zc), Vector3(W - 0.3, 0.08, 1.05), STEELR)
	for i in 3 * np:
		var x := x0 + 0.4 + (W - 0.8) * (i + 0.5) / (3 * np)
		K.box("cpanel", Vector3((W - 0.8) / (3 * np) - 0.12, 0.62, 0.03), Transform3D(Basis(), Vector3(x, 0.5, zc + 0.46)), {"mats": _m([STEELR if i % 2 == 0 else CONC]), "level": 0})
	for i in np:
		var cx := x0 + W * (i + 0.5) / np
		if i % 2 == 0:
			_monitor(Vector3(cx, 1.45, zc - 0.25), Vector3.BACK, 0.45, 0.3)
		_clutter(rng, Vector3(cx - W / np * 0.26, 1.09, zc + 0.12), W / np * 0.42, 0.6)
		_clutter(rng, Vector3(cx + W / np * 0.26, 1.09, zc + 0.12), W / np * 0.42, 0.6)
		_hang(Vector3(x0 + W * (i + 0.12) / np, Hf - 0.08, zf - 0.2), 0.18)
		for sx in [-0.32, 0.32]:   # (struts under the counter's edge)
			bar("strut", Vector3(cx + W / np * float(sx), 0.35, zc + 0.47), Vector3(cx + W / np * float(sx), 0.98, zc + 0.56), 0.06, 0.05, STEELR)
	rope([Vector3(x0, Hf - 0.1, zf + 0.12), Vector3(x1, Hf - 0.1, zf + 0.12)], 0.018, 0.22, CHAR)








## A sci-fi lamp post: a steel pole on a concrete foot with a hazard band, an arm and a lit head with an amber strip. Thin collision.
static func _lamp_post(rng: RandomNumberGenerator, sol: Array, v: int) -> Vector3:
	_sb(sol, "foot", Vector3(0, 0.25, 0), Vector3(0.6, 0.5, 0.6), CONC)
	K.box("foot_stripes", Vector3(0.62, 0.3, 0.62), Transform3D(Basis(), Vector3(0, 0.22, 0)), {"mats": _m([CONCR]), "level": 0})
	K.box("band", Vector3(0.28, 0.3, 0.28), Transform3D(Basis(), Vector3(0, 0.65, 0)), {"mats": _m([HAZARD]), "level": 0})
	_sb(sol, "pole", Vector3(0, 2.0, 0), Vector3(0.18, 3.0, 0.18), STEELR)
	for y in [1.2, 2.4]:
		K.box("collar", Vector3(0.26, 0.1, 0.26), Transform3D(Basis(), Vector3(0, y, 0)), {"mats": _m([GUN]), "level": 0})
	K.box("box", Vector3(0.3, 0.5, 0.18), Transform3D(Basis(), Vector3(0, 1.0, 0.16)), {"mats": _m([GUN]), "level": 0})
	K.box("box_lamp", Vector3(0.1, 0.06, 0.02), Transform3D(Basis(), Vector3(0, 1.1, 0.26)), {"mats": _m([BEAM]), "level": 0})
	K.box("arm", Vector3(0.9, 0.12, 0.12), Transform3D(Basis(), Vector3(0.35, 3.45, 0)), {"mats": _m([STEELR]), "level": 0})
	pipe(Vector3(0, 2.9, 0), Vector3(0.7, 3.45, 0), 0.04)
	K.box("head", Vector3(0.8, 0.22, 0.42), Transform3D(Basis(), Vector3(0.75, 3.52, 0)), {"mats": _m([GUN]), "level": 0})
	K.box("head_strip", Vector3(0.64, 0.04, 0.3), Transform3D(Basis(), Vector3(0.75, 3.39, 0)), {"mats": _m([BEAM]), "level": 0})
	K.box("head_cap", Vector3(0.5, 0.08, 0.3), Transform3D(Basis(), Vector3(0.75, 3.66, 0)), {"mats": _m([STEELR]), "level": 0})
	pole("antenna", Vector3(-0.04, 3.5, 0), Vector3(-0.04, 4.3, 0), 0.025, 0.01, STEELR, 4, 0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			bolt(Vector3(sx * 0.22, 0.5, sz * 0.22), Vector3.UP, 0.04)
	K.tube("lens", Vector3(0.75, 3.3, 0), Vector3(0.75, 3.4, 0), 0.13, 0.13, 10, {"mats": _m([BEAM]), "level": 0})
	K.tube("cable", Vector3(0.0, 0.5, 0.1), Vector3(0.0, 2.9, 0.1), 0.02, 0.02, 6, {"mats": _m([CHAR]), "level": 0})
	for y in [0.8, 1.8, 2.6]:
		K.tube("ring", Vector3(0, y, 0), Vector3(0, y + 0.05, 0), 0.14, 0.14, 8, {"mats": _m([GUN]), "level": 0})
	if v == 1:
		K.box("arm2", Vector3(0.9, 0.12, 0.12), Transform3D(Basis(), Vector3(-0.35, 3.1, 0)), {"mats": _m([STEELR]), "level": 0})
		K.box("head2", Vector3(0.7, 0.2, 0.38), Transform3D(Basis(), Vector3(-0.7, 3.17, 0)), {"mats": _m([GUN]), "level": 0})
		K.box("head2_strip", Vector3(0.56, 0.04, 0.26), Transform3D(Basis(), Vector3(-0.7, 3.06, 0)), {"mats": _m([BEAM]), "level": 0})
	_light(sol, Vector3(0.75, 3.2, 0), 2.6, 12.0)
	return Vector3(2.0, 4.3, 0.8)




# --- walls with doorways, interiors, lights (VERSION 7) ---------------------------------------------------------------

## A light for the director to place: warm amber by default. Stored in the same list as the collision boxes (["L", pos, colour, energy, range]).
static func _light(sol: Array, p: Vector3, energy := 1.8, rng_m := 10.0, col := Color(1.0, 0.7, 0.38)) -> void:
	sol.append(["L", p, col, energy, rng_m])


## A solid block from corner (x0, y0, z0) to (x1, y1, z1).
static func _wb(sol: Array, id: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat: String) -> void:
	_sb(sol, id, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), mat)
	if id == "wall" and y1 - y0 > 2.0:
		if x1 - x0 > z1 - z0:
			_clad(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3.BACK, y1 - y0)
			_clad(Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3.FORWARD, y1 - y0)
		else:
			_clad(Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3.RIGHT, y1 - y0)
			_clad(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3.LEFT, y1 - y0)


## A wall face dressed as salvage: a skirting of plate, a girder along its top, stiles every ~1.6 m, and between them sheets
## of whatever was to hand - corrugated, red-painted, a hull plate bolted over another, a louvred vent. a -> b runs along the
## face's foot, `out` its normal, h its height. Nothing stands out further than 7 cm (the wall's own box is what's solid).
static func _clad(a: Vector3, b: Vector3, out: Vector3, h: float) -> void:
	var L := a.distance_to(b)
	if L < 0.5:
		return
	var al := (b - a) / L
	var n := maxi(1, int(round(L / 1.6)))
	var w := L / n
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i((a + b) * 10.0) + Vector3i(out * 3.0))
	obox("skirt", (a + b) * 0.5 + Vector3(0, 0.2, 0) + out * 0.03, out, Vector3(L, 0.4, 0.07), STEELR)
	obox("girder", (a + b) * 0.5 + Vector3(0, h - 0.14, 0) + out * 0.03, out, Vector3(L, 0.24, 0.08), STEELR)
	for i in n + 1:
		var q := a + al * clampf(i * w, 0.05, L - 0.05)
		obox("stile", q + Vector3(0, h * 0.5, 0) + out * 0.025, out, Vector3(0.09, h - 0.3, 0.06), STEELR)
	for i in n:
		var c := a + al * ((i + 0.5) * w)
		var y0 := 0.42
		var y1 := h - 0.28
		var cut := lerpf(y0, y1, rng.randf_range(0.42, 0.62))
		var k := rng.randi() % 6
		var low: String = [SHEET, SHEETR, GUN, SHEET, STEELR, SHEET][k]
		var high: String = [GUN, SHEET, SHEET, SHEETR, SHEET, SHEET][k]
		obox("sheet", c + Vector3(0, (y0 + cut) * 0.5, 0) + out * 0.012, out, Vector3(w - 0.1, cut - y0, 0.03), low)
		obox("sheet", c + Vector3(0, (cut + y1) * 0.5, 0) + out * 0.02, out, Vector3(w - 0.1, y1 - cut + 0.08, 0.03), high)
		if k == 2:   # (a louvred vent)
			obox("vent", c + Vector3(0, y1 - 0.45, 0) + out * 0.04, out, Vector3(w * 0.5, 0.5, 0.03), DARK)
			for j in 5:
				obox("louvre", c + Vector3(0, y1 - 0.62 + j * 0.09, 0) + out * 0.055, (out + Vector3.UP * 0.7).normalized(), Vector3(w * 0.5, 0.06, 0.015), STEELR)
		elif k == 4:   # (a plate bolted over a hole)
			var pc := c + Vector3(rng.randf_range(-0.1, 0.1), lerpf(y0, cut, 0.55), rng.randf_range(-0.1, 0.1)) + out * 0.045
			pc -= out * (pc - c - out * 0.045).dot(out)
			obox("patch", pc, out, Vector3(w * 0.62, 0.62, 0.025), SHEETR)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					bolt(pc + al * float(sx) * w * 0.26 + Vector3.UP * float(sy) * 0.25 + out * 0.012, out, 0.025)
		elif k == 5:   # (a conduit up it, clipped, to a junction box)
			pipe(c + Vector3(0, y0, 0) + al * w * 0.3 + out * 0.05, c + Vector3(0, y1, 0) + al * w * 0.3 + out * 0.05, 0.022, CHAR)
			obox("jbox", c + Vector3(0, 1.5, 0) + al * w * 0.3 + out * 0.055, out, Vector3(0.2, 0.28, 0.05), GUN)
			obox("jlamp", c + Vector3(0, 1.57, 0) + al * w * 0.3 + out * 0.083, out, Vector3(0.05, 0.03, 0.01), BEAM)


## A wall along x (from x0 to x1) centred on z, `th` thick, y 0..h; gaps = [[g0, g1, sill, head], ...] sorted: a doorway when sill = 0
## (open from the ground to `head`), a window otherwise (solid below `sill`). Each doorway has a frame and a hazard-striped lintel.
static func _wall_x(sol: Array, x0: float, x1: float, z: float, th: float, h: float, gaps: Array, mat := GUN) -> void:
	var cur := x0
	var sorted_gaps := gaps.duplicate()
	sorted_gaps.sort_custom(func(a, b): return float(a[0]) < float(b[0]))   # (the wall is laid from one end: gaps in order)
	for g: Array in sorted_gaps:
		var g0: float = g[0]
		var g1: float = g[1]
		var sill: float = g[2]
		var head: float = g[3]
		if g0 - cur > 0.02:
			_wb(sol, "wall", cur, g0, 0.0, h, z - th * 0.5, z + th * 0.5, mat)
		if sill > 0.0:
			_wb(sol, "sill", g0, g1, 0.0, sill, z - th * 0.5, z + th * 0.5, mat)
			K.box("sill_cap", Vector3(g1 - g0 + 0.1, 0.06, th + 0.14), Transform3D(Basis(), Vector3((g0 + g1) * 0.5, sill, z)), {"mats": _m([STEELR]), "level": 0})
		_wb(sol, "head", g0, g1, head, h, z - th * 0.5, z + th * 0.5, mat)
		for e in [g0 - 0.07, g1 + 0.07]:
			var ef: float = e
			K.box("jamb", Vector3(0.14, head - sill, th + 0.1), Transform3D(Basis(), Vector3(ef, (sill + head) * 0.5, z)), {"mats": _m([STEELR]), "level": 0})
		K.box("lintel_band", Vector3(g1 - g0 + 0.3, 0.22, th + 0.12), Transform3D(Basis(), Vector3((g0 + g1) * 0.5, head - 0.11, z)), {"mats": _m([HAZARD]), "level": 0})
		cur = g1
	if x1 - cur > 0.02:
		_wb(sol, "wall", cur, x1, 0.0, h, z - th * 0.5, z + th * 0.5, mat)


## The same along z (at x, from z0 to z1).
static func _wall_z(sol: Array, x: float, z0: float, z1: float, th: float, h: float, gaps: Array, mat := GUN) -> void:
	var cur := z0
	var sorted_gaps := gaps.duplicate()
	sorted_gaps.sort_custom(func(a, b): return float(a[0]) < float(b[0]))   # (the wall is laid from one end: gaps in order)
	for g: Array in sorted_gaps:
		var g0: float = g[0]
		var g1: float = g[1]
		var sill: float = g[2]
		var head: float = g[3]
		if g0 - cur > 0.02:
			_wb(sol, "wall", x - th * 0.5, x + th * 0.5, 0.0, h, cur, g0, mat)
		if sill > 0.0:
			_wb(sol, "sill", x - th * 0.5, x + th * 0.5, 0.0, sill, g0, g1, mat)
		_wb(sol, "head", x - th * 0.5, x + th * 0.5, head, h, g0, g1, mat)
		for e in [g0 - 0.07, g1 + 0.07]:
			var ef: float = e
			K.box("jamb", Vector3(th + 0.1, head - sill, 0.14), Transform3D(Basis(), Vector3(x, (sill + head) * 0.5, ef)), {"mats": _m([STEELR]), "level": 0})
		K.box("lintel_band", Vector3(th + 0.12, 0.22, g1 - g0 + 0.3), Transform3D(Basis(), Vector3(x, head - 0.11, (g0 + g1) * 0.5)), {"mats": _m([HAZARD]), "level": 0})
		cur = g1
	if z1 - cur > 0.02:
		_wb(sol, "wall", x - th * 0.5, x + th * 0.5, 0.0, h, cur, z1, mat)


## A deck / roof / ceiling slab from (x0, z0) to (x1, z1) at height y (its top y + 0.06), walkable.
static func _deck_rect(sol: Array, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	_wb(sol, "slab", x0, x1, y - 0.06, y + 0.06, z0, z1, STEELR)


## A floor pad inside a building (not solid: the ground's own height holds the walker).
static func _pad(x0: float, x1: float, z0: float, z1: float, mat := CONC) -> void:
	K.box("floor", Vector3(x1 - x0, 0.3, z1 - z0), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, -0.14, (z0 + z1) * 0.5)), {"mats": _m([mat]), "level": 0})


## The tower's ground floor: a hall behind a front doorway (2.4 x 2.9 m), a back room through a doorway in the partition, side doorways
## to the wings, the stair along the back wall up to the first deck (rise 0.2 m a step, 2.2 m free at its foot and its top, an opening in
## the deck above it), crates and counters against the walls only, lights. Walls 0.3 thick, 4.9 m high.
static func _tower_hall(rng: RandomNumberGenerator, sol: Array, z0: float, hw: float, hd: float) -> void:
	var th := 0.3
	var hh := 4.94
	var xin := hw - 0.15
	var zfr := z0 + hd - 0.2
	var zbk := z0 - hd + 0.2
	var zp := z0 - 0.4   # (the partition's z)
	_pad(-xin, xin, zbk, zfr)
	_wall_x(sol, -xin - th * 0.5, xin + th * 0.5, zfr, th, hh, [[-1.2, 1.2, 0.0, 2.9]])
	_wall_x(sol, -xin - th * 0.5, xin + th * 0.5, zbk, th, hh, [])
	_wall_x(sol, -xin, xin, zp, 0.25, hh, [[-1.2, 1.2, 0.0, 2.9]])
	for sgn in [-1.0, 1.0]:
		var s: float = sgn
		_wall_z(sol, s * (xin + th * 0.5), zbk - th * 0.5, zfr + th * 0.5, th, hh, [[zbk + 2.0, zbk + 4.4, 0.0, 2.9]])
	# the stair: along the back wall inside the back room, 1.4 m wide, from x = -4.5 up to x = 5.0
	var zs := zbk + th * 0.5 + 0.9
	_stair_s(sol, Vector3(-4.5, 0.0, zs), Vector3(5.0, 5.06, zs), 1.4)
	# the hall: counters along the side walls (the middle left clear), a screen on the partition
	_sb(sol, "hall_counter", Vector3(-xin + 0.9, 0.5, zp + 2.6), Vector3(1.6, 1.0, 3.4), GUN)
	_sb(sol, "hall_counter", Vector3(xin - 0.9, 0.5, zp + 2.6), Vector3(1.6, 1.0, 3.4), GUN)
	_monitor(Vector3(-xin + 0.9, 1.45, zp + 2.6), Vector3.BACK, 0.45, 0.3)
	_monitor(Vector3(xin - 0.9, 1.45, zp + 2.0), Vector3.BACK, 0.45, 0.3)
	_crate_s(sol, Vector3(xin - 0.9, 1.0, zp + 3.4), Vector3(0.8, 0.6, 0.8))
	_display(Vector3(-4.0, 2.2, zp + 0.125 + 0.14), Vector3.BACK, 1.1, 0.7, DISPLAY)
	_crate_s(sol, Vector3(xin - 1.0, 0.0, zp + 0.9), Vector3(1.4, 1.1, 1.0))
	# the back room: crates and a desk in the corners
	_crate_s(sol, Vector3(xin - 1.0, 0.0, zp - 1.0), Vector3(1.4, 1.1, 1.0))
	_sb(sol, "desk", Vector3(-xin + 0.8, 0.5, zp - 1.4), Vector3(1.0, 1.0, 1.6), GUN)
	_monitor(Vector3(-xin + 0.8, 1.45, zp - 1.4), Vector3.RIGHT, 0.45, 0.3)
	strip(Vector3(-xin + 0.5, 3.4, zfr - 0.4), Vector3(xin - 0.5, 3.4, zfr - 0.4), BEAM, 0.07)
	strip(Vector3(-xin + 0.5, 3.4, zbk + 0.4), Vector3(xin - 0.5, 3.4, zbk + 0.4), BEAM, 0.07)
	_light(sol, Vector3(-3.0, 4.2, zp + 3.0), 2.4, 11.0)
	_light(sol, Vector3(3.0, 4.2, zp + 3.0), 2.4, 11.0)
	_light(sol, Vector3(0.0, 4.2, zp - 2.5), 2.4, 11.0)
	_light(sol, Vector3(0.0, 3.0, zfr + 1.2), 1.8, 9.0)


## The lord's scaffold tower, 14 x 12 m and 20 m tall: an open frame of rusted pipe (legs, rings, cross-braces), the ground hall inside
## (above), decks with railings at every level, stairs zigzagging up the back (landing platforms at each deck: 2.4 m, a 1.4 m flight rising
## 0.2 m a step), an enclosed core with one screen, a cabin on a cantilevered platform, the skull banner on the front, rooftop masts.
static func _tower(rng: RandomNumberGenerator, sol: Array, z0: float, w: float, d: float, lv: Array) -> void:
	var hw := w * 0.5
	var hd := d * 0.5
	var zf := z0 + hd
	var zk := z0 - hd
	var top: float = lv[lv.size() - 1]
	var xs := [-hw, -hw / 3.0, hw / 3.0, hw]
	for xv in xs:
		var x: float = xv
		for zv in [zf, zk]:
			var z: float = zv
			_sb(sol, "leg", Vector3(x, top * 0.5, z), Vector3(0.3, top, 0.3), STEELR)
			_sb(sol, "pad", Vector3(x, 0.1, z), Vector3(0.7, 0.2, 0.7), CONC)
	for k in lv.size():
		var y: float = lv[k]
		for zv in [zf, zk]:
			var z: float = zv
			bar("ring", Vector3(-hw, y, z), Vector3(hw, y, z), 0.2, 0.2, STEELR)
		for xv in [-hw, hw]:
			var x: float = xv
			bar("ring", Vector3(x, y, zk), Vector3(x, y, zf), 0.2, 0.2, STEELR)
		if k + 1 < lv.size():
			var y2: float = lv[k + 1]
			for i in 3:
				var xa: float = xs[i]
				var xb: float = xs[i + 1]
				if k > 0 and i == 1:   # (the ground storey is the hall's walls, the outer bays above are walled in)
					pipe(Vector3(xa, y, zf), Vector3(xb, y2, zf), 0.06)
					pipe(Vector3(xb, y, zf), Vector3(xa, y2, zf), 0.06)
				if (i + k) % 2 == 0:
					pipe(Vector3(xa, y, zk), Vector3(xb, y2, zk), 0.06)
					pipe(Vector3(xb, y, zk), Vector3(xa, y2, zk), 0.06)
				else:
					pipe(Vector3(xa, y, zk), Vector3(xb, y2, zk), 0.06)
			for xv in [-hw, hw]:
				var x: float = xv
				pipe(Vector3(x, y, zk), Vector3(x, y2, zf), 0.06)
				if k % 2 == 0:
					pipe(Vector3(x, y, zf), Vector3(x, y2, zk), 0.06)
			bar("mid", Vector3(-hw, (y + y2) * 0.5, zk), Vector3(hw, (y + y2) * 0.5, zk), 0.12, 0.12, STEELR)
			K.box("plate", Vector3(2.4, 1.6, 0.06), Transform3D(Basis(), Vector3(-hw / 3.0 * 2.0 * (1.0 if k % 2 == 0 else -1.0), y + 2.0, zk - 0.1)), {"mats": _m([GUN]), "level": 0})
	# the outer bays walled in with salvage, a gap under each deck; the middle one open on its deck behind the banner, a window in some
	for k in range(1, lv.size() - 1):
		var ya: float = lv[k] + 0.06
		var hs: float = [0.0, 3.4, 3.9, 2.6][k]
		for i in [0, 2]:
			var xa: float = float(xs[i]) + 0.15
			var xb: float = float(xs[i + 1]) - 0.15
			if k == 3 and i == 0:
				continue   # (left open: a look-out's balcony)
			_wb(sol, "wall", xa, xb, ya, ya + hs, zf - 0.1, zf + 0.1, GUN)
			var xc := (xa + xb) * 0.5
			obox("win_frame", Vector3(xc, ya + 1.75, zf + 0.15), Vector3.BACK, Vector3(1.7, 0.8, 0.12), STEELR)
			obox("win", Vector3(xc, ya + 1.75, zf + 0.2), Vector3.BACK, Vector3(1.5, 0.6, 0.04), LANTERN if (i + k) % 2 == 0 else GLASS)
			for bx in [-0.36, 0.0, 0.36]:
				pipe(Vector3(xc + float(bx), ya + 1.42, zf + 0.25), Vector3(xc + float(bx), ya + 2.08, zf + 0.25), 0.02)
			for bx in [-1.0, 1.0]:   # (the braces over it, short)
				pipe(Vector3(xc + float(bx) * 2.1, ya + hs, zf), Vector3(xc + float(bx) * 1.2, float(lv[k + 1]) - 0.1, zf), 0.05)
		if k > 1:   # (behind: the middle bay)
			_wb(sol, "wall", float(xs[1]) + 0.15, float(xs[2]) - 0.15, ya, ya + hs, zk - 0.1, zk + 0.1, GUN)
		for s in [-1.0, 1.0]:   # (the sides' rear half)
			var x: float = s * hw
			if k != 2 or s < 0.0:
				_wb(sol, "wall", x - 0.1, x + 0.1, ya, ya + hs, zk + 2.8, z0 + 2.0, GUN)
	# a cargo pod hung off the left side of the third storey, a pressure tank on the cabin's roof
	var py: float = lv[3]
	_deck_s(sol, Vector3(-hw - 2.0, py - 0.1, z0 + 1.6), 4.0, 5.0)
	_sb(sol, "pod", Vector3(-hw - 2.0, py + 1.35, z0 + 1.6), Vector3(3.1, 2.6, 4.2), PANEL)
	for zz in 7:
		for s in [-1.0, 1.0]:
			K.box("pod_rib", Vector3(0.07, 2.3, 0.14), Transform3D(Basis(), Vector3(-hw - 2.0 + float(s) * 1.57, py + 1.35, z0 - 0.2 + zz * 0.6)), {"mats": _m([PANEL]), "level": 0})
	for s in [-1.0, 1.0]:
		for t in [-1.0, 1.0]:
			K.box("pod_edge", Vector3(0.18, 2.72, 0.18), Transform3D(Basis(), Vector3(-hw - 2.0 + float(s) * 1.52, py + 1.35, z0 + 1.6 + float(t) * 2.06)), {"mats": _m([STEELR]), "level": 0})
		K.box("pod_edge", Vector3(3.2, 0.16, 0.2), Transform3D(Basis(), Vector3(-hw - 2.0, py + 1.35 + float(s) * 1.26, z0 + 3.68)), {"mats": _m([STEELR]), "level": 0})
		pipe(Vector3(-hw - 3.8, py - 0.3, z0 + 1.6 + float(s) * 2.3), Vector3(-hw - 0.1, py - 3.6, z0 + 1.6 + float(s) * 2.3), 0.08)
		pipe(Vector3(-hw - 3.6, py + 2.7, z0 + 1.6 + float(s) * 2.0), Vector3(-hw, py + 4.7, z0 + 1.6 + float(s) * 2.0), 0.03, CHAR)
	obox("pod_hazard", Vector3(-hw - 2.0, py + 0.5, z0 + 3.72), Vector3.BACK, Vector3(2.7, 0.3, 0.03), HAZARD)
	obox("pod_lamp", Vector3(-hw - 2.0, py + 1.9, z0 + 3.72), Vector3.BACK, Vector3(1.6, 0.16, 0.03), BEAM)
	_tank(Vector3(hw + 3.0, float(lv[2]) + 4.35, z0), 0.95, 4.2)
	# its head: a lattice of posts and beams over the roof, a crow's nest under sheet, a dish
	for i in 4:
		var x: float = xs[i]
		var up: float = [3.4, 2.5, 3.0, 4.2][i]
		_sb(sol, "head_leg", Vector3(x, top + up * 0.5, zk), Vector3(0.2, up, 0.2), STEELR)
		if i in [1, 2]:
			_sb(sol, "head_leg", Vector3(x, top + 1.25, zf), Vector3(0.2, 2.5, 0.2), STEELR)
	bar("head_beam", Vector3(-hw - 0.4, top + 2.4, zk), Vector3(hw + 0.4, top + 2.4, zk), 0.18, 0.2, STEELR)
	bar("head_beam", Vector3(-hw / 3.0 - 0.6, top + 2.4, zf), Vector3(hw / 3.0 + 0.6, top + 2.4, zf), 0.18, 0.2, STEELR)
	for i in 3:
		pipe(Vector3(xs[i], top + 0.1, zk), Vector3(xs[i + 1], top + 2.3, zk), 0.05)
	corrugated(Vector3(0, top + 2.75, zk - 0.3), Vector3(0, top + 2.5, zf + 0.6), 6.4, Vector3.RIGHT, SHEET, 14)
	sol.append([Vector2(0, z0), Vector2(3.2, hd + 0.3), top + 2.45, top + 2.75])
	_dish(Vector3(hw - 1.2, top + 1.5, z0 + 1.0), 1.5, Vector3(0.5, 0.6, 0.7))
	pole("dish_leg", Vector3(hw - 1.2, top, z0 + 1.0), Vector3(hw - 1.2, top + 1.5, z0 + 1.0), 0.12, 0.09, STEELR, 8, 0)
	# its rigging: gussets where legs and beams meet, ropes swagged from mast to mast, boxes of gear clamped up them, torn cloth
	for k in range(1, lv.size()):
		for i in 4:
			var gx: float = xs[i]
			var gy: float = lv[k]
			obox("gusset", Vector3(gx, gy, zf + 0.17), Vector3.BACK, Vector3(0.62, 0.62, 0.05), GUN)
			for sx in [-0.22, 0.22]:
				for sy in [-0.22, 0.22]:
					bolt(Vector3(gx + float(sx), gy + float(sy), zf + 0.195), Vector3.BACK, 0.045)
			hbox("leg_band", Vector3(gx, gy - 2.4, zf), Vector3(0.42, 0.16, 0.42), GUN)
	for i in 3:
		rope([Vector3(xs[i], top + 2.4, zk), Vector3(xs[i + 1], top + 2.4, zk)], 0.03, 0.8, CHAR)
	rope([Vector3(-hw, top + 3.8, zf), Vector3(-hw / 3.0, top + 2.4, zf)], 0.03, 0.9, CHAR)
	rope([Vector3(hw / 3.0, top + 2.4, zf), Vector3(hw, top + 3.8, zf)], 0.03, 0.9, CHAR)
	rope([Vector3(-hw, top + 3.4, zf), Vector3(-hw, top + 2.6, zk)], 0.03, 1.1, CHAR)
	rope([Vector3(hw, top + 3.4, zf), Vector3(hw, top + 2.6, zk)], 0.03, 1.1, CHAR)
	for q in [[-hw - 0.3, top + 1.2, zf], [hw + 0.32, top + 2.2, zf], [hw + 0.3, top + 2.9, zk], [-hw - 0.32, lv[3] + 3.4, zf], [hw + 0.32, lv[3] + 1.6, zf]]:
		var gp := Vector3(float(q[0]), float(q[1]), float(q[2]))
		_cb("gear", Transform3D(), gp, Vector3(0.5, 1.15, 0.55), BRONZE, 0.05)
		obox("gear_lamp", gp + Vector3(0, 0.28, 0.285), Vector3.BACK, Vector3(0.22, 0.1, 0.02), BEAM)
		for sy in [-0.4, 0.05]:
			obox("gear_rib", gp + Vector3(0, float(sy), 0.28), Vector3.BACK, Vector3(0.42, 0.05, 0.02), DARK)
	for k in 14:   # (torn strips off the decks' front edges)
		var rk := rng.randi_range(2, 4)
		var rx := rng.randf_range(-hw, hw)
		if rk >= 3 and absf(rx) < 3.8:
			continue
		var rp := Vector3(rx, float(lv[rk]) - 0.02, zf + 0.27)
		var rl := rng.randf_range(0.6, 2.2)
		var rw := rng.randf_range(0.2, 0.5)
		K.panel("strip_rag", rp, rp + Vector3(rw, 0, 0), rp + Vector3(rw * 0.6, -rl, 0.06), rp + Vector3(rw * 0.25, -rl * 0.8, 0.04), 0.012, {"mats": _m([CANR if k % 3 != 0 else CANVAS]), "level": 0})
	for sx in [-1.0, 1.0]:   # (ducts up the front corners, clipped to the legs)
		var dx: float = float(sx) * (hw - 0.42)
		pipe(Vector3(dx, 0.2, zf + 0.2), Vector3(dx, top - 0.2, zf + 0.2), 0.085, GUN)
		for k in 7:
			hbox("clip", Vector3(dx, 1.6 + k * 2.8, zf + 0.16), Vector3(0.26, 0.08, 0.24), STEELR)
	# over the hall's door: a canopy of sheet on two posts, the house's sign
	corrugated(Vector3(0, 3.95, zf + 0.1), Vector3(0, 3.45, zf + 2.4), 5.0, Vector3.RIGHT, SHEETR, 10)
	sol.append([Vector2(0, zf + 1.25), Vector2(2.5, 1.15), 3.4, 3.95])
	for s in [-1.0, 1.0]:
		_sb(sol, "canopy_post", Vector3(float(s) * 2.35, 1.72, zf + 2.2), Vector3(0.16, 3.44, 0.16), STEELR)
		strip(Vector3(float(s) * 1.6, 3.42, zf + 0.6), Vector3(float(s) * 1.6, 3.3, zf + 2.0), BEAM, 0.06)
	_sign(rng, Vector3(0, 4.45, zf + 0.35), Vector3.BACK, 3.6, 0.62)
	var sx := -4.5
	# decks above the ground hall, railings round them (the back edge open where a stair platform joins)
	for k in range(1, lv.size()):
		var y: float = lv[k]
		if k == 1:   # (the hall's ceiling: the slab round the stair's opening, x 1.2..5.0, z zk+0.5..zk+2.0)
			_deck_rect(sol, -hw - 0.25, 0.0, zk - 0.25, zf + 0.25, y)
			_deck_rect(sol, 0.0, 5.0, zk + 2.0, zf + 0.25, y)
			_deck_rect(sol, 0.0, 5.0, zk - 0.25, zk + 0.5, y)
			_deck_rect(sol, 5.0, hw + 0.25, zk - 0.25, zf + 0.25, y)
		else:
			_deck_s(sol, Vector3(0, y, z0), w + 0.5, d + 0.5)
		var pf: float = -1.0 if k % 2 == 1 else 1.0   # (the platform's side at this deck)
		_railing(Vector3(-hw - 0.25, y + 0.06, zf + 0.25), Vector3(hw + 0.25, y + 0.06, zf + 0.25))
		_railing(Vector3(-hw - 0.25, y + 0.06, zk - 0.25), Vector3(-hw - 0.25, y + 0.06, zf + 0.25))
		_railing(Vector3(hw + 0.25, y + 0.06, zk - 0.25), Vector3(hw + 0.25, y + 0.06, zf + 0.25))
	# (the back railing of each deck, in the part the platform doesn't use)
	for k in range(1, lv.size()):
		var y: float = lv[k]
		var left := k % 2 == 1
		if left:
			_railing(Vector3(-hw + 2.4, y + 0.06, zk - 0.25), Vector3(hw + 0.25, y + 0.06, zk - 0.25))
		else:
			_railing(Vector3(-hw - 0.25, y + 0.06, zk - 0.25), Vector3(hw - 2.4, y + 0.06, zk - 0.25))
	# the stairs up the back: platform at each deck (alternating left / right), a flight from one to the next
	var zs := zk - 1.4
	for k in range(1, lv.size()):
		var y: float = lv[k] + 0.06
		var left := k % 2 == 1
		var px: float = -(hw - 1.2) if left else (hw - 1.2)
		_deck_s(sol, Vector3(px, lv[k], zs), 2.4, 2.3)
		for xv in [px - 1.1, px + 1.1]:
			var xx: float = xv
			_sb(sol, "plat_leg", Vector3(xx, (lv[k] - 0.12) * 0.5, zs - 1.05), Vector3(0.2, lv[k] - 0.12, 0.2), STEELR)
		_railing(Vector3(px - 1.2, y, zs - 1.15), Vector3(px + 1.2, y, zs - 1.15))
		_railing(Vector3(px - 1.2 if not left else px + 1.2, y, zs - 1.15), Vector3(px - 1.2 if not left else px + 1.2, y, zs + 0.0))
		if k + 1 < lv.size():
			var xa: float = px + (1.2 if left else -1.2)
			var xb: float = -xa
			_stair_s(sol, Vector3(xa, y, zs), Vector3(xb, lv[k + 1] + 0.06, zs), 1.4)
	_tower_hall(rng, sol, z0, hw, hd)
	# the enclosed core above the hall: a shaft with one small screen
	var cz := zk + 2.2
	_sb(sol, "core", Vector3(-2.5, (5.1 + top - 0.3) * 0.5, cz), Vector3(5.0, top - 0.3 - 5.1, 3.0), GUN)
	for k in range(1, lv.size() - 1):   # (clad storey by storey)
		var ya: float = lv[k] + 0.06
		var hs: float = float(lv[k + 1]) - ya - 0.1
		_clad(Vector3(-5.0, ya, cz + 1.5), Vector3(0.0, ya, cz + 1.5), Vector3.BACK, hs)
		_clad(Vector3(0.0, ya, cz + 1.5), Vector3(0.0, ya, cz - 1.5), Vector3.RIGHT, hs)
		_clad(Vector3(-5.0, ya, cz - 1.5), Vector3(-5.0, ya, cz + 1.5), Vector3.LEFT, hs)
	_display(Vector3(-1.0, 8.0, cz + 1.5 + 0.14), Vector3.BACK, 1.1, 0.7, DISPLAY)
	for yy in [7.0, 12.0, 17.0]:
		strip(Vector3(-4.7, yy, cz + 1.52), Vector3(-0.3, yy, cz + 1.52), BEAM, 0.08)
	_light(sol, Vector3(0, lv[2] + 2.6, zf - 1.2), 2.4, 14.0)
	_light(sol, Vector3(0, lv[3] + 2.6, zf - 1.2), 2.4, 14.0)
	_light(sol, Vector3(0, lv[4] + 2.4, zf - 1.4), 2.4, 14.0)
	# the cabin on a platform out to the right at the second level, braced back to the tower
	var cy: float = lv[2]
	_deck_s(sol, Vector3(hw + 2.8, cy, z0), 5.6, 5.4)
	pipe(Vector3(hw + 5.4, cy - 0.3, z0 - 2.6), Vector3(hw + 0.1, cy - 4.0, z0 - 2.6), 0.07)
	pipe(Vector3(hw + 5.4, cy - 0.3, z0 + 2.6), Vector3(hw + 0.1, cy - 4.0, z0 + 2.6), 0.07)
	_sb(sol, "cabin", Vector3(hw + 3.0, cy + 1.6, z0), Vector3(4.6, 3.1, 3.8), GUN)
	K.box("cabin_roof", Vector3(4.8, 0.14, 4.0), Transform3D(Basis(), Vector3(hw + 3.0, cy + 3.22, z0)), {"mats": _m([STEELR]), "level": 0})
	_clad(Vector3(hw + 0.7, cy + 0.06, z0 + 1.9), Vector3(hw + 5.3, cy + 0.06, z0 + 1.9), Vector3.BACK, 3.05)
	_clad(Vector3(hw + 5.3, cy + 0.06, z0 - 1.9), Vector3(hw + 0.7, cy + 0.06, z0 - 1.9), Vector3.FORWARD, 3.05)
	_clad(Vector3(hw + 5.3, cy + 0.06, z0 + 1.9), Vector3(hw + 5.3, cy + 0.06, z0 - 1.9), Vector3.RIGHT, 3.05)
	for wx in [1.9, 3.9]:   # (its lit windows, barred)
		obox("win_frame", Vector3(hw + float(wx), cy + 1.9, z0 + 1.96), Vector3.BACK, Vector3(1.2, 0.8, 0.06), GUN)
		obox("win", Vector3(hw + float(wx), cy + 1.9, z0 + 1.985), Vector3.BACK, Vector3(1.0, 0.6, 0.03), LANTERN)
		for bx in [-0.25, 0.0, 0.25]:
			pipe(Vector3(hw + float(wx) + float(bx), cy + 1.55, z0 + 2.03), Vector3(hw + float(wx) + float(bx), cy + 2.25, z0 + 2.03), 0.014)
	_railing(Vector3(hw + 0.4, cy + 0.06, z0 + 2.65), Vector3(hw + 5.6, cy + 0.06, z0 + 2.65))
	_railing(Vector3(hw + 0.4, cy + 0.06, z0 - 2.65), Vector3(hw + 5.6, cy + 0.06, z0 - 2.65))
	_railing(Vector3(hw + 5.6, cy + 0.06, z0 - 2.65), Vector3(hw + 5.6, cy + 0.06, z0 + 2.65))
	_light(sol, Vector3(hw + 3.0, cy + 2.2, z0 + 2.4), 1.8, 9.0)
	# the great banner off the front of the top storeys
	_banner(rng, Vector3(-3.5, top - 0.6, zf + 0.5), Vector3.RIGHT, 7.0, 10.5, Vector3.BACK)
	# rooftop: corner masts with pennants, an antenna mast on the core, floodlights
	for xv in [-hw, hw]:
		var x: float = xv
		pole("mast", Vector3(x, top, zf), Vector3(x, top + 4.0, zf), 0.09, 0.06, STEELR, 6, 0)
		_pennant(rng, Vector3(x, top + 3.6, zf), 0.4, Vector3.RIGHT if x < 0.0 else Vector3.LEFT)
		pole("mast", Vector3(x, top, zk), Vector3(x, top + 3.0, zk), 0.08, 0.05, STEELR, 6, 0)
	pole("antenna", Vector3(-0.8, top - 0.3, cz), Vector3(-0.8, top + 5.4, cz), 0.08, 0.02, STEELR, 6, 0)
	pole("antenna_b", Vector3(-3.2, top - 0.3, cz), Vector3(-3.2, top + 3.2, cz), 0.06, 0.02, STEELR, 6, 0)
	for xv in [-4.0, 0.0, 4.0]:
		var x: float = xv
		K.box("flood", Vector3(0.7, 0.3, 0.4), Transform3D(Basis(), Vector3(x, top + 0.55, zf - 0.3)), {"mats": _m([BEAM]), "level": 0})
	for k in range(2, lv.size() - 1):
		var y: float = lv[k]
		strip(Vector3(-hw + 0.6, y + 1.1, zf + 0.3), Vector3(hw - 0.6, y + 1.1, zf + 0.3), BEAM, 0.08)


## The lord's building, about 48 x 16 m and 26 m tall: the tower in the middle, a wing of stalls on each side under glass roofs
## (walk in from the tower's hall by a doorway, out by the end wall's), red awnings slung from the tower to tall posts and along the
## stall fronts, crates against the walls, pennants, cables. Front +z.
static func _mast(rng: RandomNumberGenerator, sol: Array) -> Vector3:
	var lv := [0.3, 5.0, 10.0, 15.0, 20.0]
	var z0 := -1.0
	_tower(rng, sol, z0, 14.0, 12.0, lv)
	for sgn in [-1.0, 1.0]:
		var s: float = sgn
		var xa := 7.2
		var xb := 17.0
		var xc := 23.0
		var ia := minf(s * xa, s * xb)
		var ib := maxf(s * xa, s * xb)
		_stall_block(rng, sol, ia, ib, -7.0, 1.5, 6.0, false)
		var oa := minf(s * (xb + 0.2), s * xc)
		var ob := maxf(s * (xb + 0.2), s * xc)
		_stall_block(rng, sol, oa, ob, -7.0, 1.5, 4.8, true)
		_wall_z(sol, s * (xc + 0.1), -7.0, 1.6, 0.2, 4.8, [[-4.6, -2.2, 0.0, 2.9]])
		_light(sol, Vector3(s * 12.0, 4.2, -3.0), 2.2, 12.0)
		_light(sol, Vector3(s * 20.0, 3.6, -3.0), 2.0, 11.0)
		_light(sol, Vector3(s * 12.0, 3.4, 3.2), 2.0, 12.0)
		_light(sol, Vector3(s * 20.0, 3.4, 3.2), 1.8, 11.0)
		_lookout(rng, sol, s * (xc - 1.7), -5.85, 2.7, 1.9, 8.2)
		for zv in [-1.6, 6.2]:
			var zz: float = zv
			_post(sol, s * (xc + 0.5), zz, 0.0, 8.4, 0.3, 1.1)
			pipe(Vector3(s * (xc + 0.5), 8.3, zz), Vector3(s * (xc + 3.5), 0.0, zz + (1.2 if zz > 0.0 else -1.2)), 0.02, ROPE)
		_pennant(rng, Vector3(s * (xc + 0.5), 8.4, 6.2), 2.4, Vector3.RIGHT if s < 0.0 else Vector3.LEFT)
		_awning(rng, Vector3(s * 7.3, 11.4, 2.3), Vector3(s * (xc + 0.5), 8.1, 2.3), Vector3(0, 0, 1), 7.8, 1.2, 0.5, sol, 0.14)
		for k in 5:
			var px: float = s * (8.5 + k * 3.7)
			_post(sol, px, 6.0, 0.0, 3.8, 0.2, 0.7)
		_awning(rng, Vector3(s * 15.6, 4.8, 1.6), Vector3(s * 15.6, 3.7, 6.1), Vector3.RIGHT, 16.4, 0.35, 0.28, sol)
		pipe(Vector3(s * 7.4, 3.8, 6.0), Vector3(s * 23.0, 3.8, 6.0), 0.05)
		# crates along the wing fronts, against the stalls' counters (the walk line z ~ 4 stays clear)
		_crate_s(sol, Vector3(s * 9.0, 0.0, 2.8), Vector3(1.6, 1.1, 1.1))
		_crate_s(sol, Vector3(s * 9.0, 1.1, 2.8), Vector3(1.2, 0.8, 1.0))
		_crate_s(sol, Vector3(s * 13.6, 0.0, 2.8), Vector3(1.3, 1.0, 1.0))
		_crate_s(sol, Vector3(s * 19.6, 0.0, 2.8), Vector3(1.7, 1.2, 1.2))
		_crate_s(sol, Vector3(s * 19.6, 1.2, 2.8), Vector3(1.1, 0.8, 1.0))
		_crate_s(sol, Vector3(s * 22.0, 0.0, 2.6), Vector3(1.0, 0.9, 1.0))
	_crate_s(sol, Vector3(-4.8, 0.0, 6.4), Vector3(1.8, 1.3, 1.3))
	_crate_s(sol, Vector3(4.6, 0.0, 6.6), Vector3(1.4, 1.0, 1.1))
	_crate_s(sol, Vector3(4.7, 1.0, 6.6), Vector3(1.0, 0.7, 0.9))
	for sgn in [-1.0, 1.0]:
		var s: float = sgn
		for k in 4:   # (guy ropes from post to post)
			rope([Vector3(s * (8.5 + k * 3.7), 4.4, 6.0), Vector3(s * (12.2 + k * 3.7), 4.4, 6.0)], 0.022, 0.45, CHAR)
		rope([Vector3(s * 23.5, 9.3, -1.6), Vector3(s * 23.5, 9.3, 6.2)], 0.03, 0.9, CHAR)
		rope([Vector3(s * 23.5, 6.0, -1.6), Vector3(s * 23.5, 6.0, 6.2)], 0.022, 0.6, CHAR)
		rope([Vector3(s * 7.0, 20.5, 5.0), Vector3(s * 23.5, 8.3, 6.2)], 0.04, 1.8, CHAR)
		rope([Vector3(s * 7.0, 22.8, -7.0), Vector3(s * 22.6, 10.6, -6.8)], 0.04, 2.2, CHAR)
		_sign(rng, Vector3(s * 12.0, 5.0, 2.1), Vector3.BACK, 2.6, 0.5)
	return Vector3(49.0, 26.0, 16.0)


## A stall building 22 m wide you can walk into: a front wall with a doorway (2.4 x 2.9 m) and two shop windows (a counter and a glass
## roof outside each), a hall behind it, a doorway in a partition to a back room, a side doorway, the stair along the back wall up to
## the roof deck (clear at its foot and top, an opening in the roof), lights inside and out. Variant 0 a red awning, 1 a cabin and
## a screen on the roof, 2 the skull banner.
static func _shack(rng: RandomNumberGenerator, sol: Array, rr: float, v: int) -> Vector3:
	var W := rr * 7.857   # (22 m)
	var hw := W * 0.5
	var zb := -6.5
	var zf := 4.5
	var H := 4.2
	var th := 0.3
	var zp := -0.5
	_pad(-hw, hw, zb, zf)
	_wall_x(sol, -hw - th * 0.5, hw + th * 0.5, zb, th, H, [])
	_wall_x(sol, -hw - th * 0.5, hw + th * 0.5, zf, th, H, [[-8.0, -3.4, 1.1, 2.9], [-1.2, 1.2, 0.0, 2.9], [3.4, 8.0, 1.1, 2.9]])
	_wall_x(sol, -hw, hw, zp, 0.25, H, [[-1.2, 1.2, 0.0, 2.9], [-8.0, -6.0, 0.0, 2.9]])
	_wall_z(sol, -hw - th * 0.5, zb - th * 0.5, zf + th * 0.5, th, H, [])
	_wall_z(sol, hw + th * 0.5, zb - th * 0.5, zf + th * 0.5, th, H, [[zb + 2.4, zb + 4.8, 0.0, 2.9]])
	# the roof slab with an opening over the stair: the stair runs along the back wall from x = -8.5 to x = -1.0
	var yr := H + 0.06
	var zs := zb + th * 0.5 + 0.9
	_deck_rect(sol, -hw - 0.35, -6.0, zb - 0.35, zf + 0.35, yr)
	_deck_rect(sol, -6.0, -1.0, zs + 0.8, zf + 0.35, yr)
	_deck_rect(sol, -6.0, -1.0, zb - 0.35, zs - 0.8, yr)
	_deck_rect(sol, -1.0, hw + 0.35, zb - 0.35, zf + 0.35, yr)
	_stair_s(sol, Vector3(-8.5, 0.0, zs), Vector3(-1.0, yr + 0.06, zs), 1.4)
	# the outside: a counter and a glass roof at each window
	for sgn in [-1.0, 1.0]:
		var s: float = sgn
		var cx: float = s * 5.7
		_sb(sol, "counter", Vector3(cx, 0.52, zf + 0.7), Vector3(4.6, 1.04, 0.8), GUN)
		_sb(sol, "counter_top", Vector3(cx, 1.08, zf + 0.7), Vector3(4.8, 0.08, 0.95), STEELR)
		_monitor(Vector3(cx - 1.0, 1.5, zf + 0.7), Vector3.BACK, 0.45, 0.3)
		_clutter(rng, Vector3(cx + 0.8, 1.12, zf + 0.75), 2.8, 0.6)
		_clutter(rng, Vector3(cx - 1.9, 1.12, zf + 0.75), 0.7, 0.6)
		_hang(Vector3(cx - 2.1, 3.1, zf + 1.45), 0.2)
		_hang(Vector3(cx + 2.1, 3.1, zf + 1.45), 0.2)
		for k in 4:
			K.box("cpanel", Vector3(1.0, 0.6, 0.03), Transform3D(Basis(), Vector3(cx - 1.65 + k * 1.1, 0.5, zf + 1.12)), {"mats": _m([STEELR if k % 2 == 0 else CONC]), "level": 0})
		_glass_roof_n(Vector3(cx, H - 0.1, zf + 0.2), Vector3(cx, 3.2, zf + 1.7), 5.0, sol)
		for px in [cx - 2.4, cx + 2.4]:
			var pf: float = px
			_post(sol, pf, zf + 1.65, 0.0, 3.2, 0.16, 0.0)
		strip(Vector3(cx - 1.8, 3.0, zf + 1.4), Vector3(cx + 1.8, 3.0, zf + 1.4), BEAM, 0.07)
		_light(sol, Vector3(cx, 2.8, zf + 1.1), 1.8, 10.0)
		_crate_s(sol, Vector3(s * (hw + 1.2), 0.0, 2.4), Vector3(1.5, 1.1, 1.1))
		_crate_s(sol, Vector3(s * (hw + 1.2), 1.1, 2.4), Vector3(1.0, 0.8, 0.9))
	# inside: shelves and crates against the walls of the hall, a desk and crates in the back room
	_display(Vector3(5.0, 2.3, zp + 0.125 + 0.14), Vector3.BACK, 1.1, 0.7, DISPLAY)
	_sb(sol, "shelf", Vector3(-hw + 0.5, 1.0, zp + 3.2), Vector3(0.6, 2.0, 3.6), GUN)
	_sb(sol, "shelf", Vector3(hw - 0.5, 1.0, zp + 3.2), Vector3(0.6, 2.0, 3.6), GUN)
	_crate_s(sol, Vector3(-hw + 1.6, 0.0, zf - 0.9), Vector3(1.2, 0.9, 0.9))
	_crate_s(sol, Vector3(hw - 1.7, 0.0, zf - 0.9), Vector3(1.3, 1.0, 0.9))
	_sb(sol, "desk", Vector3(5.0, 0.5, zb + 0.9), Vector3(3.0, 1.0, 0.8), GUN)
	_monitor(Vector3(5.0, 1.45, zb + 0.9), Vector3.BACK, 0.45, 0.3)
	_crate_s(sol, Vector3(hw - 1.0, 0.0, zp - 1.2), Vector3(1.4, 1.0, 1.1))
	_crate_s(sol, Vector3(9.0, 0.0, zb + 0.9), Vector3(1.3, 1.0, 0.9))
	strip(Vector3(-8.0, 3.5, zf - 0.4), Vector3(8.0, 3.5, zf - 0.4), BEAM, 0.07)
	strip(Vector3(-hw + 0.6, 3.5, zb + 0.4), Vector3(hw - 0.6, 3.5, zb + 0.4), BEAM, 0.07)
	_light(sol, Vector3(-5.0, 3.6, zp + 3.2), 2.4, 11.0)
	_light(sol, Vector3(5.0, 3.6, zp + 3.2), 2.4, 11.0)
	_light(sol, Vector3(-5.0, 3.6, zp - 2.8), 2.2, 11.0)
	_light(sol, Vector3(6.0, 3.6, zp - 2.8), 2.2, 11.0)
	_light(sol, Vector3(hw + 0.8, 2.8, zb + 3.6), 1.6, 8.0)
	# the roof deck
	for pr in [[Vector3(-hw - 0.35, 0, zf + 0.35), Vector3(hw + 0.35, 0, zf + 0.35)], [Vector3(-hw - 0.35, 0, zb - 0.35), Vector3(hw + 0.35, 0, zb - 0.35)],
			[Vector3(-hw - 0.35, 0, zb - 0.35), Vector3(-hw - 0.35, 0, zf + 0.35)], [Vector3(hw + 0.35, 0, zb - 0.35), Vector3(hw + 0.35, 0, zf + 0.35)]]:
		var ra: Vector3 = pr[0]
		var rb: Vector3 = pr[1]
		_railing(Vector3(ra.x, yr + 0.06, ra.z), Vector3(rb.x, yr + 0.06, rb.z))
	for k in 6:
		var px: float = -hw + 0.4 + k * (W - 0.8) / 5.0
		_sb(sol, "roof_leg", Vector3(px, H * 0.5, zf + 0.35), Vector3(0.2, H, 0.2), STEELR)
		_sb(sol, "roof_post", Vector3(px, yr + 1.45, zf + 0.35), Vector3(0.13, 2.9, 0.13), STEELR)
		if k < 5:   # (a knee brace to the beam)
			pipe(Vector3(px, yr + 2.1, zf + 0.35), Vector3(px + 0.8, yr + 2.85, zf + 0.35), 0.04)
	bar("roof_top", Vector3(-hw, yr + 2.9, zf + 0.35), Vector3(hw, yr + 2.9, zf + 0.35), 0.16, 0.16, STEELR)
	_sign(rng, Vector3(0, 3.55, zf + 0.42), Vector3.BACK, 3.4, 0.62)
	# the roof lived on: a sail slung over its open half to posts at the back, a tank, a dish, stores
	var sx0 := -9.6 if v == 1 else 1.4
	for px in [sx0, sx0 + 8.2]:
		_post(sol, float(px), zb + 0.5, yr + 0.05, yr + 3.25, 0.16, 0.6)
	_awning(rng, Vector3(sx0 + 4.1, yr + 3.25, zb + 0.5), Vector3(sx0 + 4.1, yr + 2.85, zf + 0.35), Vector3.RIGHT, 8.4, 0.35, 0.35, sol, 0.12)
	_tank(Vector3(-8.6 if v != 1 else 9.2, yr + 1.35, 1.2), 0.85, 3.4 if v != 1 else 2.6)
	sol.append([Vector2(-8.6 if v != 1 else 9.2, 1.2), Vector2(1.5 if v != 1 else 1.2, 0.8), yr, yr + 2.0])
	pole("dish_leg", Vector3(-4.6, yr, zf - 0.6), Vector3(-4.6, yr + 1.6, zf - 0.6), 0.08, 0.06, STEELR, 8, 0)
	_dish(Vector3(-4.6, yr + 1.6, zf - 0.6), 0.95, Vector3(-0.3, 0.6, 0.75))
	_crate_s(sol, Vector3(-1.9, yr + 0.06, 2.6), Vector3(1.5, 1.0, 1.0))
	_crate_s(sol, Vector3(-1.9, yr + 1.06, 2.6), Vector3(0.9, 0.55, 0.7))
	_crate_s(sol, Vector3(0.1, yr + 0.06, 2.9), Vector3(1.1, 0.8, 0.9), false)
	_light(sol, Vector3(4.0, yr + 2.6, 0.0), 1.8, 12.0)
	if v == 0:
		for k in 5:
			var px: float = -hw + 1.8 + k * (W - 3.6) / 4.0
			_post(sol, px, zf + 3.6, 0.0, 3.4, 0.18, 0.55)
		_awning(rng, Vector3(0, yr - 0.5, zf + 2.0), Vector3(0, 3.1, zf + 3.7), Vector3.RIGHT, W + 0.6, 0.4, 0.32, sol)
		for sd in [-1.0, 1.0]:
			var sf: float = sd
			_pennant(rng, Vector3(sf * (hw + 0.1), yr + 0.06, zb - 0.3), 2.2, Vector3.RIGHT if sf < 0.0 else Vector3.LEFT)
		return Vector3(W + 4.0, yr + 3.2, 14.0)
	if v == 1:
		_sb(sol, "cabin", Vector3(5.0, yr + 1.4, zb + 2.0), Vector3(5.0, 2.7, 3.0), GUN)
		K.box("cabin_roof", Vector3(5.2, 0.14, 3.2), Transform3D(Basis(), Vector3(5.0, yr + 2.82, zb + 2.0)), {"mats": _m([STEELR]), "level": 0})
		_display(Vector3(5.0, yr + 1.6, zb + 3.5 + 0.14), Vector3.BACK, 1.1, 0.7, DISPLAY_A)
	else:
		_banner(rng, Vector3(-3.5, yr + 5.6, zf + 0.5), Vector3.RIGHT, 4.2, 6.2, Vector3.BACK)
	_pennant(rng, Vector3(-hw - 0.1, yr + 0.06, zb - 0.3), 2.4)
	_pennant(rng, Vector3(hw + 0.1, yr + 0.06, zb - 0.3), 2.4, Vector3.LEFT)
	return Vector3(W + 4.0, yr + 5.0, 13.0)


## A free-standing stall 12 m wide: a long counter under a glass roof, displays on the back wall, a doorway in one end wall into the space
## behind the counter, crates at its ends.
static func _lean_to(rng: RandomNumberGenerator, sol: Array, v: int) -> Vector3:
	var W := 12.0
	var hw := W * 0.5
	_stall_block(rng, sol, -hw, hw, -3.4, 2.2, 4.2, v == 1)
	_wall_z(sol, -hw - 0.05, -3.4, 1.0, 0.2, 3.4, [[-2.6, -0.2, 0.0, 2.9]])
	_wall_z(sol, hw + 0.05, -3.4, 1.0, 0.2, 3.4, [])
	_light(sol, Vector3(-2.5, 3.2, -1.2), 2.2, 11.0)
	_light(sol, Vector3(2.5, 3.2, -1.2), 2.2, 11.0)
	_sign(rng, Vector3(0, 3.35, 2.42), Vector3.BACK, 3.0, 0.5)
	_banner(rng, Vector3(-hw - 0.5, 3.0, 2.36), Vector3.RIGHT, 0.95, 1.7, Vector3.BACK)
	_awning(rng, Vector3(0, 3.1, 2.4), Vector3(0, 2.6, 4.6), Vector3.RIGHT, W * 0.8, 0.25, 0.2, sol)
	for si in 2:
		var s: float = -1.0 if si == 0 else 1.0
		_sb(sol, "awn_post", Vector3(s * hw * 0.8, 1.3, 4.5), Vector3(0.16, 2.6, 0.16), STEELR)
		_crate_s(sol, Vector3(s * (hw + 1.2), 0.0, 1.4), Vector3(1.4, 1.0, 1.1))
	if v == 1:
		_crate_s(sol, Vector3(hw + 1.2, 1.0, 1.4), Vector3(1.0, 0.7, 0.9))
	return Vector3(W + 4.0, 4.4, 9.0)
