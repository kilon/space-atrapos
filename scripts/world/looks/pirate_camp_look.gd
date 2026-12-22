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

const VERSION := 11                      # (bumped when a piece's look changes: standing camps rebuild their props)
const PALETTE_NAME := "pirates"
const LAYERS := [["body", "Camp piece"]]
const KINDS := ["tent", "shack", "crate", "barrels", "rock", "mast", "fire", "rack", "lean_to", "loot", "stakes", "gatepost", "gate", "lamp_post"]
const VARIANTS := {"tent": 3, "shack": 3, "crate": 5, "barrels": 2, "rock": 3, "mast": 1, "fire": 1, "rack": 2, "lean_to": 2,
	"loot": 2, "stakes": 2, "gatepost": 1, "gate": 1, "lamp_post": 2}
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
	var m := waves * 8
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
	return K.loft("sheet", secs, {"mats": _m([mat]), "level": 0, "caps": "quad"})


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


## A shipping container in frame xf (floor centre; long axis x, doors at +x): ribbed hull, corner castings, a door seam
## with locking rods, hazard stripe, a red band and a glowing tag.
static func _container(xf: Transform3D, L: float, H: float, D: float, v: int) -> void:
	var skin: String = [GUN, GUN, STEELR, GUN][v % 4]
	xbox("hull", xf, Vector3(0, H * 0.5, 0), Vector3(L, H, D), skin, 0.03)
	var n := int(L / 0.2)
	for i in n:
		var x := -L * 0.5 + 0.2 * (i + 0.5)
		for s in [-1.0, 1.0]:
			xbox("rib", xf, Vector3(x, H * 0.5, s * (D * 0.5 + 0.008)), Vector3(0.07, H - 0.16, 0.025), skin)
	for sx in [-1.0, 1.0]:
		for sy in [0.06, H - 0.06]:
			for sz in [-1.0, 1.0]:
				xbox("casting", xf, Vector3(sx * (L * 0.5 - 0.05), sy, sz * (D * 0.5 - 0.05)), Vector3(0.12, 0.12, 0.12), IRON)
	xbox("seam", xf, Vector3(L * 0.5 + 0.006, H * 0.5, 0), Vector3(0.02, H - 0.1, 0.025), DARK)
	for z in [-D * 0.25, D * 0.25]:
		K.tube("rod", xf * Vector3(L * 0.5 + 0.03, 0.1, z), xf * Vector3(L * 0.5 + 0.03, H - 0.1, z), 0.016, 0.016, 4, {"mats": _m([STEEL]), "level": 0})
		xbox("lock", xf, Vector3(L * 0.5 + 0.04, H * 0.5, z), Vector3(0.04, 0.1, 0.05), STEEL)
	xbox("hazard", xf, Vector3(L * 0.5 + 0.006, 0.18, 0), Vector3(0.02, 0.12, D - 0.2), HAZARD)
	xbox("amber", xf, Vector3(-L * 0.1, H * 0.55, D * 0.5 + 0.02), Vector3(L * 0.4, 0.12, 0.02), BEAM)
	xbox("tag", xf, Vector3(-L * 0.25, H * 0.72, D * 0.5 + 0.02), Vector3(0.22, 0.08, 0.015), SCREEN)


## A wall of mismatched plates: c the wall's centre, out its (horizontal) normal; plates overlapping `skip`
## (Rect2 in wall coordinates: x along, y up from c) are left out.
static func _wall(rng: RandomNumberGenerator, c: Vector3, out: Vector3, width: float, height: float, cols: int, rows: int, skip := Rect2()) -> void:
	var along := Vector3.UP.cross(out).normalized()
	var pw := width / cols
	var ph := height / rows
	for i in cols:
		for j in rows:
			var u := -width * 0.5 + pw * (i + 0.5)
			var yy := -height * 0.5 + ph * (j + 0.5)
			if skip.size != Vector2.ZERO and skip.intersects(Rect2(u - pw * 0.5, yy - ph * 0.5, pw, ph)):
				continue
			var mat: String = [PANEL, PLATE, RUST, DYED, IRON, PLATE, RUST, PANEL][rng.randi() % 8]
			if rng.randf() < 0.07:
				mat = HAZARD
			var p := c + along * u + Vector3.UP * yy + out * 0.02
			obox("plate", p, out, Vector3(pw - 0.05, ph - 0.05, 0.035), mat)
			if rng.randf() < 0.6:
				for s in [-1.0, 1.0]:
					bolt(p + along * s * (pw * 0.5 - 0.07) + Vector3.UP * s * (ph * 0.5 - 0.07) + out * 0.02, out, 0.022)



# --- tents: pressurised hab domes -----------------------------------------------------------------------------------

static func _dome_pt(Rd: float, H: float, az: float, th: float) -> Vector3:
	return Vector3(cos(az) * Rd * cos(th), 0.22 + H * sin(th), sin(az) * Rd * cos(th))




static func _prof_r(prof: Array, t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	for k in prof.size() - 1:
		if t <= float(prof[k + 1][0]):
			var u := inverse_lerp(float(prof[k][0]), float(prof[k + 1][0]), t)
			return lerpf(float(prof[k][1]), float(prof[k + 1][1]), u)
	return float(prof[prof.size() - 1][1])


# --- shacks: prefab hab blocks ---------------------------------------------------------------------------------------



# --- crates: cargo containers and cases ---------------------------------------------------------------------------------

## variant 0 a shipping container, 1 two stacked with a fuel cell, 2 an armoured equipment case, 3 fuel cells on a manifold,
## 4 an open case of glowing power cells.
static func _crate(rng: RandomNumberGenerator, s: float, v: int) -> Vector3:
	match v:
		0:
			_container(Transform3D(Basis(Vector3.UP, 0.15), Vector3.ZERO), s * 1.7, s * 1.15, s, 0)
			return Vector3(s * 2.0, s * 1.4, s * 1.2)
		1:
			_container(Transform3D(Basis(Vector3.UP, 0.0), Vector3.ZERO), s * 1.6, s * 0.95, s * 0.9, 1)
			_container(Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.0, s * 0.95, 0.0)), s * 1.2, s * 0.8, s * 0.8, 2)
			_cell(Transform3D(Basis(), Vector3(s * 0.5, 0, s * 0.85)), s * 0.24, s * 0.8)
			return Vector3(s * 2.1, s * 2.0, s * 1.8)
		2:
			var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), Vector3.ZERO)
			xbox("case", xf, Vector3(0, 0.34, 0), Vector3(s * 1.25, 0.68, s * 0.8), PANEL, 0.05)
			xbox("lid_seam", xf, Vector3(0, 0.46, s * 0.4 + 0.002), Vector3(s * 1.2, 0.02, 0.012), DARK)
			xbox("stripe", xf, Vector3(0, 0.22, s * 0.4 + 0.012), Vector3(s * 1.1, 0.12, 0.012), HAZARD)
			for sx in [-1.0, 1.0]:
				xbox("latch", xf, Vector3(sx * s * 0.42, 0.46, s * 0.4 + 0.03), Vector3(0.14, 0.12, 0.05), STEEL)
				xbox("bumper", xf, Vector3(sx * (s * 0.625 - 0.04), 0.34, 0), Vector3(0.12, 0.7, s * 0.84), IRON, 0.02)
			xbox("handle", xf, Vector3(0, 0.7, 0), Vector3(s * 0.5, 0.06, 0.07), STEEL)
			xbox("tag", xf, Vector3(-s * 0.2, 0.3, s * 0.4 + 0.012), Vector3(0.2, 0.08, 0.012), SCREEN)
			xbox("red", xf, Vector3(s * 0.25, 0.3, s * 0.4 + 0.012), Vector3(0.28, 0.1, 0.012), RED)
			_cell(Transform3D(Basis(Vector3.UP, 0.0), Vector3(s * 0.9, 0, -s * 0.2)), s * 0.2, s * 0.6, PANEL, RED)
			return Vector3(s * 1.7, s * 0.9, s * 1.1)
		3:
			for k in 3:
				_cell(Transform3D(Basis(), Vector3((k - 1) * s * 0.62, 0, 0)), s * 0.27, s * (0.95 - 0.1 * (k % 2)), PANEL, [HAZARD, RED, HAZARD][k])
			bar("manifold", Vector3(-s * 0.62, s * 0.7, s * 0.0), Vector3(s * 0.62, s * 0.7, 0.0), 0.06, 0.06, IRON)
			hbox("skid", Vector3(0, 0.04, 0), Vector3(s * 1.9, 0.08, s * 0.7), IRON, 0.0, 0.02)
			return Vector3(s * 2.0, s * 1.2, s * 0.9)
		_:
			var xf := Transform3D(Basis(Vector3.UP, 0.2), Vector3.ZERO)
			xbox("tray", xf, Vector3(0, 0.12, 0), Vector3(s * 1.2, 0.24, s * 0.8), PANEL, 0.03)
			for sz in [-1.0, 1.0]:
				xbox("wall", xf, Vector3(0, 0.38, sz * s * 0.38), Vector3(s * 1.2, 0.34, 0.05), PANEL)
			for sx in [-1.0, 1.0]:
				xbox("end", xf, Vector3(sx * s * 0.58, 0.38, 0), Vector3(0.05, 0.34, s * 0.8), PLATE)
			for i in 6:
				var cx := (i % 3 - 1) * s * 0.34
				var cz := (i / 3 - 0.5) * s * 0.34
				K.tube("pcell", xf * Vector3(cx, 0.24, cz), xf * Vector3(cx, 0.62, cz), 0.1, 0.1, 8, {"mats": _m([IRON, CORE, STEEL]), "level": 0, "slots": {"side": 0, "cap_a": 0, "cap_b": 1}})
			xbox("lid", xf, Vector3(0, 0.3, -s * 0.45), Vector3(s * 1.2, 0.05, s * 0.5), PLATE)
			return Vector3(s * 1.6, s * 0.9, s * 1.2)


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


static func _rock_pile(rng: RandomNumberGenerator, r: float, v: int) -> Vector3:
	lump(Vector3(0, -0.12, 0), Vector3(r * 2.0, r * 1.35, r * 1.8), rng, STONE, 8, 2)
	for i in 2 + v % 2:
		var a := rng.randf() * TAU
		var d := r * rng.randf_range(0.85, 1.15)
		var s := r * rng.randf_range(0.4, 0.7)
		lump(Vector3(cos(a) * d, -0.1, sin(a) * d), Vector3(s * 1.5, s, s * 1.3), rng, STONE, 8, 1)
	return Vector3(r * 3.0, r * 1.3, r * 3.0)




# --- the comms mast ---------------------------------------------------------------------------------------------------

static func _leg_at(i: int, y: float, H: float) -> Vector3:
	var a := TAU * i / 3.0 + PI * 0.5
	var r := lerpf(0.95, 0.17, clampf(y / (H - 0.4), 0.0, 1.0))
	return Vector3(cos(a) * r, y, sin(a) * r)




# --- the fire: a power core --------------------------------------------------------------------------------------------

## The camp's fire: a ring of split boulders round a bed of embers, logs leaned over it burning, a kettle hung from a tripod
## of pipe; round it a log to sit on, two crates and a rolled mat. Lit (its light in `sol`); the flames, sparks and smoke
## that move are fire_fx's, set on it by the director.
static func _fire(rng: RandomNumberGenerator, sol: Array) -> Vector3:
	K.tube("ash", Vector3(0, -0.1, 0), Vector3(0, 0.06, 0), 0.98, 0.86, 14, {"mats": _m([CHAR]), "level": 0})
	K.tube("embers", Vector3(0, 0.0, 0), Vector3(0, 0.1, 0), 0.6, 0.42, 12, {"mats": _m([EMBER]), "level": 0})
	for i in 11:
		var a := TAU * i / 11.0 + rng.randf_range(-0.1, 0.1)
		lump(Vector3(cos(a) * 1.0, -0.06, sin(a) * 1.0), Vector3(rng.randf_range(0.42, 0.6), rng.randf_range(0.3, 0.46), rng.randf_range(0.36, 0.48)), rng, STONE, 7, 1)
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


## variant 0: a charging rack (five rifles in sockets under lit status lamps); 1: a weapons locker, one door swung open on
## rifles, a keypad and hazard foot.
static func _rack(rng: RandomNumberGenerator, v: int) -> Vector3:
	if v == 0:
		var L := 2.2
		hbox("base", Vector3(0, 0.07, 0.05), Vector3(L, 0.14, 0.62), IRON, 0.0, 0.02)
		hbox("base_hazard", Vector3(0, 0.07, 0.37), Vector3(L - 0.1, 0.1, 0.02), HAZARD)
		hbox("back", Vector3(0, 0.88, -0.14), Vector3(L - 0.1, 1.5, 0.05), DARK)
		for s in [-1.0, 1.0]:
			bar("post", Vector3(s * (L * 0.5 - 0.05), 0.1, -0.1), Vector3(s * (L * 0.5 - 0.05), 1.7, -0.1), 0.1, 0.1, STEEL)
		hbox("beam", Vector3(0, 1.66, 0.0), Vector3(L, 0.16, 0.34), PANEL, 0.0, 0.02)
		hbox("beam_red", Vector3(0, 1.66, 0.175), Vector3(L - 0.1, 0.05, 0.01), RED)
		for k in 5:
			var x := -0.84 + k * 0.42
			hbox("lamp", Vector3(x, 1.66, 0.19), Vector3(0.1, 0.05, 0.02), [SCREEN, SCREEN, CORE, SCREEN, LAMP][k])
			hbox("socket", Vector3(x, 0.17, 0.0), Vector3(0.14, 0.06, 0.16), STEEL)
			_rifle(x, 0.0, rng.randf_range(-0.06, -0.02))
			hbox("clamp", Vector3(x, 1.36, -0.05), Vector3(0.12, 0.05, 0.1), STEEL)
		return Vector3(2.4, 1.9, 0.9)
	hbox("body", Vector3(0, 1.0, 0), Vector3(1.4, 1.9, 0.55), PANEL, 0.0, 0.03)
	hbox("foot", Vector3(0, 0.1, 0.02), Vector3(1.44, 0.2, 0.58), IRON)
	hbox("foot_hazard", Vector3(0, 0.16, 0.31), Vector3(1.4, 0.1, 0.02), HAZARD)
	hbox("interior", Vector3(0.0, 1.1, 0.275), Vector3(1.3, 1.65, 0.03), DARK)
	for k in 3:
		_rifle(-0.3 + k * 0.3, 0.12, -0.03)
	hbox("shelf", Vector3(0, 1.62, 0.15), Vector3(1.28, 0.04, 0.26), STEEL)
	for k in 4:
		hbox("mag", Vector3(-0.45 + k * 0.3, 1.74, 0.15), Vector3(0.14, 0.16, 0.14), [CORE, IRON, CORE, IRON][k])
	hbox("door_closed", Vector3(-0.35, 1.1, 0.325), Vector3(0.66, 1.65, 0.05), PLATE, 0.0, 0.02)
	hbox("door_keypad", Vector3(-0.1, 1.15, 0.36), Vector3(0.1, 0.16, 0.03), SCREEN)
	hbox("door_red", Vector3(-0.45, 1.5, 0.355), Vector3(0.4, 0.2, 0.012), RED)
	var hinge := Vector3(0.67, 1.1, 0.3)
	var db := Basis(Vector3.UP, 1.9)
	K.box("door_open", Vector3(0.66, 1.65, 0.05), Transform3D(db, hinge + db * Vector3(-0.33, 0, 0)), {"mats": _m([PLATE]), "level": 1, "round": 0.02})
	K.box("door_open_stripe", Vector3(0.62, 0.14, 0.055), Transform3D(db, hinge + db * Vector3(-0.33, -0.7, 0)), {"mats": _m([HAZARD]), "level": 0})
	hbox("lamp", Vector3(0.0, 2.0, 0.29), Vector3(0.2, 0.06, 0.03), LAMP)
	return Vector3(1.9, 2.2, 1.3)


# --- the repair bay -----------------------------------------------------------------------------------------------------

static func _canopy_y(z: float, hd: float) -> float:
	return 2.125 + 0.325 * z / (hd + 0.2)




# --- loot: stacked salvage ---------------------------------------------------------------------------------------------

static func _hull_plate(c: Vector3, yaw: float, tilt: float, mat: String, w: float) -> void:
	var path := PackedVector3Array()
	for i in 7:
		var a := lerpf(-0.8, 0.8, i / 6.0)
		path.append(Vector3(sin(a) * 1.6, 1.6 - cos(a) * 1.6, 0))
	var prof := PackedVector2Array([Vector2(-w, -0.03), Vector2(w, -0.03), Vector2(w, 0.03), Vector2(-w, 0.03)])
	var o := K.sweep("hull_plate", prof, path, {"mats": _m([mat]), "level": 1})
	K.place(o, Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt), c))


## variant 0: hull plates and a thruster nozzle with two containers and a cable reel; 1: a wrecked reactor drum with coils,
## a dish and a broken nav screen, hull plate under it.
static func _loot(rng: RandomNumberGenerator, v: int) -> Vector3:
	if v == 0:
		_hull_plate(Vector3(-0.3, 0.05, -0.5), 0.3, -1.0, PLATE, 0.6)
		_hull_plate(Vector3(0.3, 0.03, -0.6), -0.1, 0.9, PANEL, 0.55)
		hbox("stripe", Vector3(-0.5, 0.8, -0.5), Vector3(0.5, 0.08, 0.4), RED, 0.3)
		_container(Transform3D(Basis(Vector3.UP, 0.6), Vector3(0.65, 0, 0.35)), 1.0, 0.6, 0.6, 3)
		_container(Transform3D(Basis(Vector3.UP, -0.2) * Basis(Vector3.BACK, 0.15), Vector3(0.7, 0.6, 0.3)), 0.8, 0.5, 0.5, 1)
		var nz := PackedVector3Array([Vector3(0.14, 0, 0), Vector3(0.18, 0.05, 0), Vector3(0.28, 0.27, 0), Vector3(0.42, 0.5, 0), Vector3(0.54, 0.62, 0), Vector3(0.49, 0.63, 0),
			Vector3(0.38, 0.5, 0), Vector3(0.24, 0.27, 0), Vector3(0.14, 0.08, 0), Vector3(0.12, 0, 0)])
		var o := K.revolve("nozzle", nz, Vector3.UP, 12, {"mats": _m([STEEL, CHAR]), "level": 1, "caps": "open", "slot_of": func(i: int, j: int) -> int: return 1 if i >= 5 else 0})
		K.place(o, Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, PI * 0.5 - 0.15), Vector3(-0.9, 0.5, 0.5)))
		K.tube("reel_a", Vector3(0.0, 0.0, 0.85), Vector3(0.0, 0.03, 0.85), 0.28, 0.28, 12, {"mats": _m([IRON]), "level": 0})
		K.tube("reel", Vector3(0.0, 0.03, 0.85), Vector3(0.0, 0.3, 0.85), 0.16, 0.16, 12, {"mats": _m([DARK]), "level": 0})
		K.tube("reel_b", Vector3(0.0, 0.3, 0.85), Vector3(0.0, 0.33, 0.85), 0.28, 0.28, 12, {"mats": _m([IRON]), "level": 0})
		rope([Vector3(0.1, 0.1, 0.97), Vector3(0.45, 0.04, 1.2), Vector3(0.9, 0.03, 1.0)], 0.02, 0.0, DARK)
		_cell(Transform3D(Basis(Vector3.BACK, PI * 0.5 + 0.1), Vector3(-0.3, 0.27, 1.0)), 0.26, 0.8, PANEL, HAZARD)
	else:
		_hull_plate(Vector3(0.4, 0.04, -0.4), 0.8, -1.1, PLATE, 0.6)
		var xf := Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 1.25), Vector3(-0.2, 0.45, 0.1))
		_cell(xf, 0.46, 1.1, PANEL, HAZARD)
		for k in 3:
			K.tube("coil", xf * Vector3(0, 0.3 + k * 0.22, 0), xf * Vector3(0, 0.34 + k * 0.22, 0), 0.5, 0.5, 12, {"mats": _m([STEEL]), "level": 0, "caps": "open"})
		K.tube("core_hole", xf * Vector3(0, 1.1, 0), xf * Vector3(0, 1.14, 0), 0.22, 0.2, 8, {"mats": _m([CORE]), "level": 0})
		hbox("nav", Vector3(0.8, 0.3, 0.7), Vector3(0.7, 0.5, 0.4), PANEL, 0.4, 0.03)
		hbox("nav_screen", Vector3(0.63, 0.45, 0.85), Vector3(0.5, 0.28, 0.02), SCREEN, 0.4)
		_dish(Vector3(-0.9, 0.2, 0.9), 0.4, Vector3(0.4, 0.8, 0.3))
		bar("beam", Vector3(-0.2, 0.1, 0.9), Vector3(1.0, 0.06, 1.4), 0.12, 0.12, IRON)
		rope([Vector3(0.7, 0.45, 0.6), Vector3(0.3, 0.1, 1.2), Vector3(-0.4, 0.1, 1.3)], 0.025, 0.0, DARK)
	return Vector3(2.6, 1.3, 2.2)


# --- the perimeter fence ------------------------------------------------------------------------------------------


# --- the rebuilt camp (VERSION 5): a scaffold town of rusted steel, red sailcloth, amber lamps, concrete-footed fences ----

## A pipe of rusted steel from a to b.
static func pipe(a: Vector3, b: Vector3, r := 0.045, mat := STEELR) -> Dictionary:
	return K.tube("pipe", a, b, r, r, 6, {"mats": _m([mat]), "level": 0})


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
## slope and belly-wise, the low edge ragged, rags and a fringe hanging from it.
static func _awning(rng: RandomNumberGenerator, a: Vector3, b: Vector3, wd: Vector3, w: float, sag: float, belly := 0.18, sol: Variant = null) -> void:
	var rows := 6
	var cols := 6
	var secs := []
	var th := 0.012
	var edge := []
	for j in cols + 1:
		edge.append(rng.randf_range(0.0, 0.3))
	for i in rows + 1:
		var t := float(i) / rows
		var cc := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var top := PackedVector3Array()
		var bot := PackedVector3Array()
		for j in cols + 1:
			var u := float(j) / cols
			var dip := belly * (1.0 - pow(2.0 * u - 1.0, 2.0)) * sin(PI * minf(t * 1.1, 1.0))
			var rag: float = float(edge[j]) * smoothstep(0.7, 1.0, t)
			var q := cc + wd * ((u - 0.5) * w) + Vector3.DOWN * (dip + rag)
			top.append(q + Vector3.UP * th)
			bot.append(q - Vector3.UP * th)
		bot.reverse()
		top.append_array(bot)
		secs.append(top)
	K.loft("awning", secs, {"mats": _m([CANR]), "level": 0, "caps": "quad"})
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
		var at := func(i: int, j: int) -> Vector3:
			var tt := float(i) / rows
			var uu := float(j) / cols
			var dp := belly * (1.0 - pow(2.0 * uu - 1.0, 2.0)) * sin(PI * minf(tt * 1.1, 1.0)) + float(edge[j]) * smoothstep(0.7, 1.0, tt)
			return a.lerp(b, tt) + Vector3.DOWN * (sag * 4.0 * tt * (1.0 - tt) + dp) + wd * ((uu - 0.5) * w)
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
		patch((on.call(u0, t0) as Vector3) + up, (on.call(u1, t0) as Vector3) + up, (on.call(u1, t1) as Vector3) + up, (on.call(u0, t1) as Vector3) + up, Vector3.UP, 0.012, [CANVAS, FLAG, HIDE][k % 3])
	for su in [0.0, 1.0]:
		var ln := []
		for i in rows + 1:
			ln.append(on.call(float(su), float(i) / rows))
		rope(ln, 0.022)
	# the rags: strips hanging from the low edge
	var low := b + Vector3.DOWN * sag * 0.0
	var dir := (b - a)
	dir.y = 0.0
	dir = dir.normalized()
	for k in maxi(5, int(w * 1.1)):
		var u := (k + 0.5) / maxi(5, int(w * 1.1)) + rng.randf_range(-0.03, 0.03)
		var p := low + wd * ((u - 0.5) * w) - Vector3(0, float(edge[int(u * cols)]) + 0.02, 0)
		var h := rng.randf_range(0.12, 0.42)
		K.panel("rag", p, p + wd * rng.randf_range(0.07, 0.16), p + wd * 0.05 + Vector3.DOWN * h, p + Vector3.DOWN * h * 0.8, 0.01, {"mats": _m([CANR]), "level": 0})


## A banner hung flat: top-left corner p, running along `wd` for w, down h; facing `out` (the emblem side). The pole it hangs from, and rags.
static func _banner(rng: RandomNumberGenerator, p: Vector3, wd: Vector3, w: float, h: float, out: Vector3) -> void:
	var a := p
	var b := p + wd * w
	var c := p + wd * w + Vector3.DOWN * h
	var d := p + Vector3.DOWN * h
	var bo := K.panel("banner", a, b, c, d, 0.012, {"mats": _m([BANNER]), "level": 0})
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
	pipe(p - wd * 0.05 + out * 0.02, p + wd * (w + 0.05) + out * 0.02, 0.022, STEELR)
	for k in 4:
		var u := (k + 0.5) / 4.0
		var q := p + wd * (w * u) + Vector3.DOWN * (h - 0.02) + out * 0.004
		K.panel("tatter", q - wd * 0.07, q + wd * 0.07, q + wd * 0.05 + Vector3.DOWN * rng.randf_range(0.15, 0.5), q - wd * 0.03 + Vector3.DOWN * rng.randf_range(0.1, 0.3), 0.01,
			{"mats": _m([CANR]), "level": 0})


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


# --- shacks: stall buildings on a scaffold --------------------------------------------------------------------------



# --- the mast: the lord's scaffold tower ----------------------------------------------------------------------------



# --- lean-to stalls ---------------------------------------------------------------------------------------------------



# --- the palisade: concrete footings, steel panels with mesh, lamp posts, razor wire --------------------------------

## One fence panel (x -len/2 .. len/2; the post at its -x end; +z outward, 0.56 m thick at the foot): a concrete footing with red
## hazard stripes, a steel frame holding chain-link mesh, a lamp-block post (top at 2.9 m, the wall's top), razor wire coiled on top
## (above the wall's solid top), a sagging cable. Variant 0: amber strip lamp and an antenna; 1: a skull banner on the mesh.
static func _stakes(rng: RandomNumberGenerator, len: float, v: int) -> Vector3:
	var x0 := -len * 0.5
	var x1 := len * 0.5
	var xm := (x0 + x1) * 0.5
	var fh := 0.9
	# the footing and its red stripes (sunk FOOT_DEEP into the ground: no gap under it where the ground's drawn lower)
	K.box("footing", Vector3(len, fh + FOOT_DEEP, 0.56), Transform3D(Basis(), Vector3(xm, (fh - FOOT_DEEP) * 0.5, 0)), {"mats": _m([CONC]), "level": 0})
	for sz in [-1.0, 1.0]:
		K.box("stripes", Vector3(len - 0.8, 0.56, 0.03), Transform3D(Basis(), Vector3(xm + 0.2, 0.48, sz * 0.285)), {"mats": _m([CONCR]), "level": 0})
	K.box("cap", Vector3(len, 0.08, 0.62), Transform3D(Basis(), Vector3(xm, fh + 0.02, 0)), {"mats": _m([STEELR]), "level": 0})
	# the frame: top and middle rails, studs, the mesh
	var top := 2.55
	K.box("toprail", Vector3(len, 0.16, 0.22), Transform3D(Basis(), Vector3(xm, top, 0)), {"mats": _m([STEELR]), "level": 0})
	K.box("midrail", Vector3(len, 0.1, 0.16), Transform3D(Basis(), Vector3(xm, 1.25, 0)), {"mats": _m([STEELR]), "level": 0})
	K.box("sill", Vector3(len, 0.1, 0.18), Transform3D(Basis(), Vector3(xm, fh + 0.12, 0)), {"mats": _m([STEELR]), "level": 0})
	# (chain-link of real wire, seen through: two sets of slanting wires)
	var my0 := fh + 0.15
	var my1 := top - 0.06
	var mh := my1 - my0
	var nw := int((len - 0.4 + mh) / 0.2)
	for dirw in [0, 1]:
		for i in range(1, nw):
			var t0 := x0 + 0.4 - mh + i * 0.2
			var pa := Vector2(t0, my0)
			var pb := Vector2(t0 + mh, my1)
			if pa.x < x0 + 0.4:
				pa = Vector2(x0 + 0.4, my0 + (x0 + 0.4 - t0))
			if pb.x > x1:
				pb = Vector2(x1, my0 + (x1 - t0))
			if dirw == 1:
				pa.x = x0 + 0.4 + x1 - pa.x
				pb.x = x0 + 0.4 + x1 - pb.x
			K.tube("wire", Vector3(pa.x, pa.y, 0.006 - 0.012 * dirw), Vector3(pb.x, pb.y, 0.006 - 0.012 * dirw), 0.008, 0.008, 3, {"mats": _m([BLADE]), "level": 0, "caps": "open"})
	# (a buttress each side of the post, its foot on the footing; a sheet wired over the panel's foot)
	for sz in [-1.0, 1.0]:
		bar("buttress", Vector3(x0, 0.5, float(sz) * 0.62), Vector3(x0, 2.2, float(sz) * 0.2), 0.16, 0.12, STEELR)
		K.box("buttress_foot", Vector3(0.34, 0.6 + FOOT_DEEP, 0.34), Transform3D(Basis(), Vector3(x0, (0.6 - FOOT_DEEP) * 0.5, float(sz) * 0.62)), {"mats": _m([CONC]), "level": 0})
	if v == 1:
		obox("fsheet", Vector3(xm + 0.55, my0 + 0.42, 0.05), Vector3.BACK, Vector3(1.0, 0.9, 0.03), SHEET)
	for i in 3:
		var x := x0 + 0.5 + i * (len - 0.5) / 3.0
		K.box("stud", Vector3(0.1, top - fh - 0.1, 0.15), Transform3D(Basis(), Vector3(x, (top + fh) * 0.5, 0)), {"mats": _m([GUN]), "level": 0})
	pipe(Vector3(x0 + 0.5, 1.4, 0.1), Vector3(x1 - 0.3, 1.1, 0.1), 0.015, CHAR)   # (a cable drooping across the mesh)
	# the post at the -x end: a stepped concrete base, the steel shaft, the head
	K.box("post_base", Vector3(0.62, 0.55 + FOOT_DEEP, 0.74), Transform3D(Basis(), Vector3(x0, (0.55 - FOOT_DEEP) * 0.5, 0)), {"mats": _m([CONC]), "level": 0})
	K.box("post_base2", Vector3(0.46, 0.5, 0.6), Transform3D(Basis(), Vector3(x0, 0.8, 0)), {"mats": _m([CONC]), "level": 0})
	K.box("post_dial", Vector3(0.1, 0.2, 0.02), Transform3D(Basis(), Vector3(x0, 0.52, 0.38)), {"mats": _m([BEAM]), "level": 0})
	K.box("shaft", Vector3(0.34, 1.6, 0.44), Transform3D(Basis(), Vector3(x0, 1.55, 0)), {"mats": _m([STEELR]), "level": 0})
	K.box("collar", Vector3(0.44, 0.1, 0.54), Transform3D(Basis(), Vector3(x0, 1.3, 0)), {"mats": _m([GUN]), "level": 0})
	if v == 0:
		K.box("head", Vector3(0.62, 0.46, 0.56), Transform3D(Basis(), Vector3(x0, 2.67, 0)), {"mats": _m([GUN]), "level": 0})
		for sz in [-1.0, 1.0]:
			K.box("head_lamp", Vector3(0.4, 0.12, 0.02), Transform3D(Basis(), Vector3(x0, 2.67, sz * 0.285)), {"mats": _m([BEAM]), "level": 0})
		K.box("head_cap", Vector3(0.44, 0.06, 0.4), Transform3D(Basis(), Vector3(x0, 2.93, 0)), {"mats": _m([STEELR]), "level": 0})
		pole("antenna", Vector3(x0, 2.93, 0), Vector3(x0, 3.7, 0), 0.03, 0.012, STEELR, 4, 0)
		for sz in [-1.0, 1.0]:
			K.box("lamp_strip", Vector3(0.8, 0.12, 0.02), Transform3D(Basis(), Vector3(xm + 0.2, 2.28, sz * 0.12)), {"mats": _m([BEAM]), "level": 0})
	else:
		K.box("head", Vector3(0.5, 0.3, 0.5), Transform3D(Basis(), Vector3(x0, 2.6, 0)), {"mats": _m([GUN]), "level": 0})
		K.box("head_lamp", Vector3(0.3, 0.1, 0.02), Transform3D(Basis(), Vector3(x0, 2.6, 0.26)), {"mats": _m([BEAM]), "level": 0})
		pole("antenna", Vector3(x0, 2.75, 0), Vector3(x0, 3.2, 0), 0.025, 0.01, STEELR, 4, 0)
		_banner(rng, Vector3(xm - 0.1, top - 0.08, 0.14), Vector3.RIGHT, 0.7, 1.05, Vector3.BACK)
	# the razor wire coiled along the top, a sagging cable above it
	var path := PackedVector3Array()
	var turns := 7.0
	var steps := 56
	for i in steps + 1:
		var t := float(i) / steps
		var a := TAU * turns * t
		path.append(Vector3(x0 + 0.3 + (len - 0.3) * t, top + 0.34 + sin(a) * 0.2, cos(a) * 0.2))
	var prof := PackedVector2Array([Vector2(0.012, 0), Vector2(0, 0.012), Vector2(-0.012, 0), Vector2(0, -0.012)])
	K.sweep("wire", prof, path, {"mats": _m([GUN]), "level": 0, "caps": "open"})
	rope([Vector3(x0, 2.8, 0.14), Vector3(x1, 2.8, 0.14)], 0.02, 0.28, CHAR)
	return Vector3(len, 3.7, 0.74)


## A gate leaf (one of two sliding along the palisade's line): x across (-GATE_LEN/2..+GATE_LEN/2), z its thickness (+z outward):
## a heavy steel slab in a frame with a big X-brace and corner plates on both faces, yellow and black hazard stripes along its foot,
## hinge and latch blocks, rollers on a rail.
static func _gate(rng: RandomNumberGenerator) -> Vector3:
	var L := GATE_LEN
	var hx := L * 0.5
	var H := GATE_H
	K.box("slab", Vector3(L - 0.1, H - 0.14, 0.12), Transform3D(Basis(), Vector3(0, 0.1 + (H - 0.14) * 0.5, 0)), {"mats": _m([STEELR]), "level": 0})
	for sz in [-1.0, 1.0]:
		var z: float = sz * 0.09
		# the frame bars round the leaf
		for sx in [-1.0, 1.0]:
			K.box("stile", Vector3(0.2, H - 0.1, 0.07), Transform3D(Basis(), Vector3(sx * (hx - 0.12), 0.1 + (H - 0.1) * 0.5, z)), {"mats": _m([GUN]), "level": 0})
		K.box("header", Vector3(L - 0.2, 0.2, 0.07), Transform3D(Basis(), Vector3(0, H - 0.1, z)), {"mats": _m([GUN]), "level": 0})
		K.box("rail", Vector3(L - 0.2, 0.2, 0.07), Transform3D(Basis(), Vector3(0, 0.8, z)), {"mats": _m([GUN]), "level": 0})
		K.box("sill", Vector3(L - 0.2, 0.2, 0.07), Transform3D(Basis(), Vector3(0, 0.2, z)), {"mats": _m([GUN]), "level": 0})
		# the X across the upper field, a plate at the crossing and at the corners
		var ya := 0.95
		var yb := H - 0.25
		bar("brace_a", Vector3(-hx + 0.3, ya, z + sz * 0.02), Vector3(hx - 0.3, yb, z + sz * 0.02), 0.16, 0.05, GUN)
		bar("brace_b", Vector3(-hx + 0.3, yb, z + sz * 0.02), Vector3(hx - 0.3, ya, z + sz * 0.02), 0.16, 0.05, GUN)
		K.box("cross", Vector3(0.42, 0.42, 0.06), Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(0, (ya + yb) * 0.5, z + sz * 0.03)), {"mats": _m([STEELR]), "level": 0})
		for sx in [-1.0, 1.0]:
			for yy in [ya, yb]:
				K.box("gusset", Vector3(0.32, 0.32, 0.06), Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(sx * (hx - 0.3), yy, z + sz * 0.02)), {"mats": _m([STEELR]), "level": 0})
		# the hazard stripes along the foot, the lamp strip under the header
		K.box("hazard", Vector3(L - 0.5, 0.3, 0.025), Transform3D(Basis(), Vector3(0, 0.5, z + sz * 0.045)), {"mats": _m([HAZARD]), "level": 0})
		K.box("hazard_f", Vector3(L - 0.44, 0.36, 0.01), Transform3D(Basis(), Vector3(0, 0.5, z + sz * 0.035)), {"mats": _m([GUN]), "level": 0})
	for sx in [-1.0, 1.0]:
		for yy in [0.6, 1.5, 2.3]:
			K.box("hinge", Vector3(0.16, 0.22, 0.3), Transform3D(Basis(), Vector3(sx * (hx - 0.05), yy, 0)), {"mats": _m([STEELR]), "level": 0})
	for sx in [-0.7, 0.7]:
		pole("roller", Vector3(sx * hx, 0.09, -0.09), Vector3(sx * hx, 0.09, 0.09), 0.09, 0.09, DARK, 10, 1)
	return Vector3(L, H, 0.32)


## The lamp tower at a gate: a concrete wedge foot with red stripes, a tall steel shaft with glowing amber slits, a wide lamp block
## with big amber windows, an antenna spike and a smaller mast. +z faces out of the camp.
static func _gatepost(rng: RandomNumberGenerator) -> Vector3:
	var H := 4.0
	K.box("foot", Vector3(0.9, 0.5 + FOOT_DEEP, 0.9), Transform3D(Basis(), Vector3(0, (0.5 - FOOT_DEEP) * 0.5, 0)), {"mats": _m([CONC]), "level": 0})
	K.box("foot2", Vector3(0.7, 0.8, 0.7), Transform3D(Basis(), Vector3(0, 0.9, 0)), {"mats": _m([CONC]), "level": 0})
	for sz in [-1.0, 1.0]:
		K.box("foot_stripes", Vector3(0.6, 0.5, 0.02), Transform3D(Basis(), Vector3(0, 0.25, sz * 0.455)), {"mats": _m([CONCR]), "level": 0})
	K.box("dial", Vector3(0.12, 0.28, 0.02), Transform3D(Basis(), Vector3(0, 0.9, 0.36)), {"mats": _m([BEAM]), "level": 0})
	K.box("shaft", Vector3(0.5, H - 1.3, 0.5), Transform3D(Basis(), Vector3(0, 1.3 + (H - 1.3) * 0.5, 0)), {"mats": _m([STEELR]), "level": 0})
	for sy in [1.9, 3.2]:
		K.box("band", Vector3(0.6, 0.12, 0.6), Transform3D(Basis(), Vector3(0, sy, 0)), {"mats": _m([GUN]), "level": 0})
	for rot in 4:
		var bs := Basis(Vector3.UP, rot * PI * 0.5)
		K.box("slit", Vector3(0.12, 0.9, 0.02), Transform3D(bs, bs * Vector3(0, 2.55, 0.26)), {"mats": _m([BEAM]), "level": 0})
	# the lamp block: wider than the shaft, a big window on each face
	K.box("block", Vector3(1.0, 0.7, 0.9), Transform3D(Basis(), Vector3(0, H + 0.2, 0)), {"mats": _m([GUN]), "level": 0})
	K.box("block_cap", Vector3(0.8, 0.1, 0.7), Transform3D(Basis(), Vector3(0, H + 0.6, 0)), {"mats": _m([STEELR]), "level": 0})
	for sz in [-1.0, 1.0]:
		K.box("window", Vector3(0.7, 0.2, 0.02), Transform3D(Basis(), Vector3(0, H + 0.2, sz * 0.455)), {"mats": _m([BEAM]), "level": 0})
	for sx in [-1.0, 1.0]:
		K.box("window_s", Vector3(0.02, 0.2, 0.6), Transform3D(Basis(), Vector3(sx * 0.505, H + 0.2, 0)), {"mats": _m([BEAM]), "level": 0})
	K.tube("turret", Vector3(0.3, H + 0.65, 0.2), Vector3(0.3, H + 0.95, 0.2), 0.1, 0.08, 8, {"mats": _m([GUN]), "level": 0})
	pole("antenna", Vector3(-0.2, H + 0.65, -0.1), Vector3(-0.2, H + 2.0, -0.1), 0.03, 0.01, STEELR, 4, 0)
	return Vector3(1.1, H + 2.0, 1.0)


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
## pressed ribs on every side, over-centre latches, and in each long side a recessed handle lit amber (`amber`).
static func _rugged(xf: Transform3D, size: Vector3, amber := true) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var H := size.y
	var lid := H * 0.72
	xbox("shell", xf, Vector3(0, (0.05 + lid) * 0.5, 0), Vector3(size.x - 0.05, lid - 0.05, size.z - 0.05), GUN)
	xbox("gasket", xf, Vector3(0, lid + 0.012, 0), Vector3(size.x - 0.09, 0.03, size.z - 0.09), DARK)
	xbox("lid", xf, Vector3(0, (lid + 0.024 + H - 0.02) * 0.5, 0), Vector3(size.x - 0.04, H - lid - 0.044, size.z - 0.04), GUN, 0.03)
	xbox("lid_plate", xf, Vector3(0, H - 0.012, 0), Vector3(size.x * 0.62, 0.024, size.z * 0.6), STEELR)
	for sx in [-1.0, 1.0]:
		var x: float = sx
		xbox("skid", xf, Vector3(x * hx * 0.62, 0.03, 0), Vector3(0.12, 0.06, size.z - 0.04), DARK)
		for sz in [-1.0, 1.0]:
			var z: float = sz
			xbox("armour", xf, Vector3(x * (hx - 0.05), lid * 0.5 + 0.02, z * (hz - 0.05)), Vector3(0.1, lid - 0.04, 0.1), STEELR)
			xbox("armour_lid", xf, Vector3(x * (hx - 0.06), (lid + H) * 0.5 + 0.005, z * (hz - 0.06)), Vector3(0.12, H - lid - 0.03, 0.12), STEELR)
		for k in 3:   # (the ends' ribs)
			xbox("rib", xf, Vector3(x * (hx - 0.018), lid * (0.25 + 0.24 * k), 0), Vector3(0.03, 0.05, size.z * 0.66), GUN)
	for sz in [-1.0, 1.0]:
		var z: float = sz
		var f := z * (hz - 0.018)
		for x in [-0.34, 0.34]:
			xbox("latch", xf, Vector3(x * size.x, lid, z * (hz - 0.005)), Vector3(0.09, 0.15, 0.035), STEELR)
			xbox("rib", xf, Vector3(x * size.x, lid * 0.42, f), Vector3(0.05, lid * 0.62, 0.03), GUN)
		xbox("handle_well", xf, Vector3(0, lid * 0.55, f), Vector3(size.x * 0.44, 0.2, 0.03), STEELR)
		xbox("handle_dark", xf, Vector3(0, lid * 0.55, z * (hz - 0.003)), Vector3(size.x * 0.38, 0.14, 0.012), DARK)
		xbox("handle", xf, Vector3(0, lid * 0.55 + 0.02, z * (hz + 0.012)), Vector3(size.x * 0.34, 0.045, 0.03), BEAM if amber else STEELR)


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
		K.panel("pane", a + wd * x0 + nrm * 0.04, a + wd * x1 + nrm * 0.04, b + wd * x1 + nrm * 0.04, b + wd * x0 + nrm * 0.04, 0.025, {"mats": _m([GLASS]), "level": 0})
	for i in n + 1:
		var x := (float(i) / n - 0.5) * w
		bar("rafter", a + wd * x, b + wd * x, 0.06, 0.08, GUN)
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
	var np := maxi(2, int(round(W / 3.2)))
	for i in np + 1:
		var x := x0 + W * i / np
		_sb(sol, "post", Vector3(x, Hf * 0.5, zf), Vector3(0.18, Hf, 0.18), STEELR)
		pipe(Vector3(x, Hf, zf), Vector3(x, H - 0.3, zb + 0.12), 0.045)
		hbox("post_foot", Vector3(x, 0.06, zf), Vector3(0.4, 0.12, 0.4), CONC)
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
		K.box("kit", Vector3(0.4, 0.14, 0.3), Transform3D(Basis(), Vector3(cx + 0.9, 1.16, zc)), {"mats": _m([GUN]), "level": 0})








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
				if k > 0:   # (the ground storey is the hall's walls)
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
		for zv in [-6.0, 6.0]:
			var zz: float = zv
			_sb(sol, "tall_post", Vector3(s * (xc + 0.5), 4.2, zz), Vector3(0.3, 8.4, 0.3), STEELR)
			pipe(Vector3(s * (xc + 0.5), 8.3, zz), Vector3(s * (xc + 3.5), 0.0, zz + (1.2 if zz > 0.0 else -1.2)), 0.02, ROPE)
		_pennant(rng, Vector3(s * (xc + 0.5), 8.4, -6.0), 2.4, Vector3.RIGHT if s < 0.0 else Vector3.LEFT)
		_awning(rng, Vector3(s * 7.3, 11.0, 0.0), Vector3(s * (xc + 0.5), 7.6, 0.0), Vector3(0, 0, 1), 13.0, 1.3, 0.6, sol)
		for k in 5:
			var px: float = s * (8.5 + k * 3.7)
			_sb(sol, "awn_post", Vector3(px, 1.9, 6.0), Vector3(0.2, 3.8, 0.2), STEELR)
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
	rope([Vector3(-7.0, 20.5, 5.0), Vector3(-23.5, 8.3, -6.0)], 0.04, 1.8, CHAR)
	rope([Vector3(7.0, 20.5, 5.0), Vector3(23.5, 8.3, -6.0)], 0.04, 1.8, CHAR)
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
		for k in 4:
			K.box("cpanel", Vector3(1.0, 0.6, 0.03), Transform3D(Basis(), Vector3(cx - 1.65 + k * 1.1, 0.5, zf + 1.12)), {"mats": _m([STEELR if k % 2 == 0 else CONC]), "level": 0})
		_glass_roof_n(Vector3(cx, H - 0.1, zf + 0.2), Vector3(cx, 3.2, zf + 1.7), 5.0, sol)
		for px in [cx - 2.4, cx + 2.4]:
			var pf: float = px
			_sb(sol, "roof_post", Vector3(pf, 1.6, zf + 1.65), Vector3(0.16, 3.2, 0.16), STEELR)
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
		pipe(Vector3(px, yr, zf + 0.35), Vector3(px + (W - 0.8) / 10.0, yr + 2.8, zf + 0.35), 0.05)
	bar("roof_top", Vector3(-hw, yr + 2.9, zf + 0.35), Vector3(hw, yr + 2.9, zf + 0.35), 0.16, 0.16, STEELR)
	_light(sol, Vector3(4.0, yr + 2.6, 0.0), 1.8, 12.0)
	if v == 0:
		for k in 5:
			var px: float = -hw + 1.8 + k * (W - 3.6) / 4.0
			_sb(sol, "awn_post", Vector3(px, 1.7, zf + 3.6), Vector3(0.18, 3.4, 0.18), STEELR)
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
	_awning(rng, Vector3(0, 3.1, 2.4), Vector3(0, 2.6, 4.6), Vector3.RIGHT, W * 0.8, 0.25, 0.2, sol)
	for si in 2:
		var s: float = -1.0 if si == 0 else 1.0
		_sb(sol, "awn_post", Vector3(s * hw * 0.8, 1.3, 4.5), Vector3(0.16, 2.6, 0.16), STEELR)
		_crate_s(sol, Vector3(s * (hw + 1.2), 0.0, 1.4), Vector3(1.4, 1.0, 1.1))
	if v == 1:
		_crate_s(sol, Vector3(hw + 1.2, 1.0, 1.4), Vector3(1.0, 0.7, 0.9))
	return Vector3(W + 4.0, 4.4, 9.0)
