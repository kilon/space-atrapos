class_name BuildKit
extends RefCounted
## The building kit: modular pieces that snap together on a 4 m grid - your
## own buildings (CosmosBuilds) and the towns' (CosmosTown) alike.
##
## Pieces (PIECES, by category - CATS): foundations (square, triangle, front
## steps), floors / ceilings (square, triangle, a hatch with its ladder), walls
## (full, half, an upper wall hanging from a ceiling, a sloped gable wall),
## openings (doorway, door, window with shutters, arch, a gate - its doors
## swing), roofs (sloped, hip, valley, a pyramid cap, a triangle's, flat),
## stairs (straight, spiral, a ramp, a ladder), supports (pillars - the
## empire's columns - and beams between them), fences (balustrade, fence,
## a fence's gate) and furniture (lamps that light the rooms, a wall sconce,
## a chest that keeps things, a bed, a workbench and a kiln - the ship's
## fabricator and refinery - a table, a bench, a storage jar).
## Every piece in any of four TIERS - timber, stone, marble, bronze: each its
## own look and cost and strength (how far it reaches out unsupported:
## `span`) - in any empire's STYLE (its palette, columns, frieze, roof tiles:
## CosmosTown's looks), painted (PAINTS) if you like.
##
## A piece record (saved as JSON): {t: its id, p: [x, y, z] its anchor in its
## structure's frame, r: its turn (30 degree steps), m: tier, s: style, c:
## paint, d: a foundation's depth, o: open (doors), inv: a chest's things}.
## Anchors: a plate's (foundation, floor, roof) middle at its top - a roof's
## at its foot; an edge piece's (walls, fences...) middle of its edge at its
## foot, x along the edge; a corner piece's (pillar) corner at its foot; a
## cell piece's (stairs) middle of its cell at its foot, climbing along +z; a
## free piece's (furniture) spot on the floor.
##
## emit() lays a piece's faces - its model's (TownLook.kit: an ECurve object) - into a CosmosTown.Builder (the building shader:
## each face's palette slot in its vertex colour; COLOR.a its paint) and
## returns what's solid of it (AABBs, or CosmosSolids.Prism for anything turned
## off the grid's axes or sloped), what moves (doors, shutters, gates, a hatch's
## lid: hinged leaves of their own), its lamps' lights and what you can use
## (a chest, a bed, a workbench). Plain data: built on workers.

## Free building (a sandbox: the user arg --free-build, or set live): nothing costs
## anything, nothing needs holding up (nor falls), towns are no bar. Pieces still
## fit their sockets and don't overlap.
static var free_build := "--free-build" in OS.get_cmdline_user_args()

const CELL := 4.0              # m: the grid
const WALL_H := 3.2            # m: a storey (floor to floor)
const SLAB := 0.22             # m: a floor / ceiling's thickness
const H := WALL_H - SLAB       # m: a wall's height (under the ceiling over it)
const WALL_T := 0.3
const POST := 0.5              # m: the posts where walls meet
const DOOR_W := 1.5
const DOOR_H := 2.45
const RISE := 2.0              # m: a sloped roof's rise over a cell
const TRI_R := 1.1547005       # a triangle's inradius (side CELL)
const TRI_H := 3.4641016       # its height
const FLAME := 12              # (the building shader's lit slot: a lamp's flame)
## The palette's slots (CosmosTown's, the building shader's).
enum { WALL, STONE, PALE, RED, BLACK, FRESCO, TRIM, DARK, HORNS, WOOD, JAR, ROOF }

## The tiers: [id, name, span (cells reached out from a support), toughness].
const TIERS := [
	{"id": "timber", "name": "Timber", "span": 2, "hp": 300},
	{"id": "stone", "name": "Stone", "span": 3, "hp": 800},
	{"id": "marble", "name": "Marble", "span": 3, "hp": 1100},
	{"id": "bronze", "name": "Bronze", "span": 4, "hp": 2000},
]
const STYLES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]
const STYLE_NAMES := {"minoa": "Minoan", "athens": "Athenian", "sparta": "Spartan", "mycenae": "Mycenaean", "ionia": "Ionian", "cyclades": "Cycladic"}
## Paints (0: the material's own colour).
const PAINTS := [Color(0, 0, 0, 0), Color(0.86, 0.62, 0.3), Color(0.6, 0.11, 0.08), Color(0.17, 0.34, 0.7), Color(0.95, 0.94, 0.9),
	Color(0.14, 0.13, 0.12), Color(0.3, 0.48, 0.3), Color(0.95, 0.76, 0.24), Color(0.42, 0.14, 0.38)]
const PAINT_NAMES := ["None", "Ochre", "Red", "Blue", "White", "Black", "Green", "Saffron", "Purple"]

const CATS := [["found", "Foundations"], ["floor", "Floors"], ["wall", "Walls"], ["open", "Doors & windows"], ["roof", "Roofs"],
	["stair", "Stairs"], ["support", "Supports"], ["fence", "Fences"], ["furn", "Furniture"]]
## The pieces: name, category, kind (plate / edge / corner / cell / free), shape
## (a plate's: sq / tri), units (its cost in its tier's materials) and its
## nature: found (on the ground), roof, bear (carries what's over it), post
## (posts where it meets another), hang (from the ceiling over it), mover
## (what swings), use (what it's for), light.
const PIECES := {
	"foundation": {"name": "Foundation", "cat": "found", "kind": "plate", "shape": "sq", "u": 6, "found": true},
	"foundation_tri": {"name": "Triangle foundation", "cat": "found", "kind": "plate", "shape": "tri", "u": 4, "found": true},
	"foundation_half": {"name": "Half foundation", "cat": "found", "kind": "plate", "shape": "half", "u": 3, "found": true},
	"foundation_quarter": {"name": "Quarter foundation", "cat": "found", "kind": "plate", "shape": "quarter", "u": 2, "found": true},
	"steps": {"name": "Front steps", "cat": "found", "kind": "edge", "u": 3, "outside": true},
	"floor": {"name": "Floor / ceiling", "cat": "floor", "kind": "plate", "shape": "sq", "u": 4},
	"floor_tri": {"name": "Triangle floor", "cat": "floor", "kind": "plate", "shape": "tri", "u": 3},
	"floor_half": {"name": "Half floor", "cat": "floor", "kind": "plate", "shape": "half", "u": 2},
	"floor_quarter": {"name": "Quarter floor", "cat": "floor", "kind": "plate", "shape": "quarter", "u": 1},
	"hatch": {"name": "Floor hatch", "cat": "floor", "kind": "plate", "shape": "sq", "u": 5, "mover": "hatch"},
	"wall": {"name": "Wall", "cat": "wall", "kind": "edge", "u": 4, "bear": true, "post": true},
	"half_wall": {"name": "Half wall", "cat": "wall", "kind": "edge", "u": 2, "post": true, "low": true},
	"wall_top": {"name": "Upper wall", "cat": "wall", "kind": "edge", "u": 2, "hang": true},
	"wall_slope": {"name": "Gable wall", "cat": "wall", "kind": "edge", "u": 2, "gable": true},
	"doorway": {"name": "Doorway", "cat": "open", "kind": "edge", "u": 3, "bear": true, "post": true},
	"door": {"name": "Door", "cat": "open", "kind": "edge", "u": 5, "bear": true, "post": true, "mover": "door"},
	"window": {"name": "Window", "cat": "open", "kind": "edge", "u": 4, "bear": true, "post": true, "mover": "shutters"},
	"arch": {"name": "Archway", "cat": "open", "kind": "edge", "u": 3, "bear": true, "post": true},
	"gate": {"name": "Gate", "cat": "open", "kind": "edge", "u": 8, "bear": true, "post": true, "mover": "gate"},
	"roof": {"name": "Sloped roof", "cat": "roof", "kind": "plate", "shape": "sq", "u": 4, "roof": true},
	"roof_hip": {"name": "Hip corner", "cat": "roof", "kind": "plate", "shape": "sq", "u": 4, "roof": true},
	"roof_valley": {"name": "Valley corner", "cat": "roof", "kind": "plate", "shape": "sq", "u": 4, "roof": true},
	"roof_peak": {"name": "Pyramid roof", "cat": "roof", "kind": "plate", "shape": "sq", "u": 4, "roof": true},
	"roof_tri": {"name": "Triangle roof", "cat": "roof", "kind": "plate", "shape": "tri", "u": 3, "roof": true},
	"roof_flat": {"name": "Flat roof", "cat": "roof", "kind": "plate", "shape": "sq", "u": 4},
	"stairs": {"name": "Stairs", "cat": "stair", "kind": "cell", "u": 5},
	"stairs_spiral": {"name": "Spiral stairs", "cat": "stair", "kind": "cell", "u": 6},
	"ramp": {"name": "Ramp", "cat": "stair", "kind": "cell", "u": 4},
	"ladder": {"name": "Ladder", "cat": "stair", "kind": "edge", "u": 2, "ladder": true},
	"pillar": {"name": "Pillar", "cat": "support", "kind": "corner", "u": 2, "bear": true},
	"beam": {"name": "Beam", "cat": "support", "kind": "edge", "u": 2, "bear": true, "beam": true},
	"railing": {"name": "Balustrade", "cat": "fence", "kind": "edge", "u": 2, "low": true},
	"fence": {"name": "Fence", "cat": "fence", "kind": "edge", "u": 2, "low": true},
	"fence_gate": {"name": "Fence gate", "cat": "fence", "kind": "edge", "u": 3, "low": true, "mover": "fence_gate"},
	"lamp": {"name": "Brazier", "cat": "furn", "kind": "free", "u": 2, "light": true},
	"sconce": {"name": "Wall lamp", "cat": "furn", "kind": "free", "u": 1, "light": true, "wallfix": true},
	"chest": {"name": "Chest", "cat": "furn", "kind": "free", "u": 4, "use": "chest"},
	"bed": {"name": "Bed", "cat": "furn", "kind": "free", "u": 4, "use": "bed"},
	"workbench": {"name": "Workbench", "cat": "furn", "kind": "free", "u": 5, "use": "fabricator"},
	"kiln": {"name": "Kiln", "cat": "furn", "kind": "free", "u": 6, "use": "refinery", "light": true},
	"table": {"name": "Table", "cat": "furn", "kind": "free", "u": 3},
	"bench": {"name": "Bench", "cat": "furn", "kind": "free", "u": 2},
	"pithos": {"name": "Storage jar", "cat": "furn", "kind": "free", "u": 2},
}
const CHEST_SLOTS := 12


static func info(id: String) -> Dictionary:
	return PIECES.get(id, {})


static func kind(id: String) -> String:
	return str(info(id).get("kind", ""))


static func ids_in(cat: String) -> Array:
	return PIECES.keys().filter(func(k): return PIECES[k]["cat"] == cat)


static func tier_name(m: int) -> String:
	return str(TIERS[clampi(m, 0, TIERS.size() - 1)]["name"])


static func span_of(m: int) -> int:
	return int(TIERS[clampi(m, 0, TIERS.size() - 1)]["span"])


static func hp_of(id: String, m: int) -> int:
	return roundi(float(TIERS[clampi(m, 0, TIERS.size() - 1)]["hp"]) * maxi(1, int(info(id).get("u", 1))) / 4.0)


static func title(id: String, m := -1, s := "") -> String:
	var n := str(info(id).get("name", id))
	if m >= 0:
		n = "%s %s" % [tier_name(m), n.to_lower()]
	if s != "":
		n += " (%s)" % STYLE_NAMES.get(s, s)
	return n


## What a piece costs in tier `m`: {item: units}. Timber: timber (felled trees,
## the markets); stone: building stone (dug ground); marble: stone and marble
## blocks; bronze: stone and bronze ingots (the fabricator casts them).
static func cost(id: String, m: int) -> Dictionary:
	var u := int(info(id).get("u", 1))
	match m:
		0: return {"timber": u}
		1: return {"stone": u}
		2: return {"stone": ceili(u * 0.5), "marble": ceili(u * 0.5)}
	return {"stone": ceili(u * 0.5), "bronze_ingots": ceili(u / 3.0)}


## A piece's toughness now (its record's "hp"; whole when it has none) and at full.
static func hp_now(pc: Dictionary) -> float:
	return float(pc.get("hp", hp_of(str(pc["t"]), int(pc.get("m", 1)))))


## How worn it shows: 0 (over 3/4 of its toughness left) .. 3 (under 1/4).
static func wear_level(pc: Dictionary) -> int:
	if not pc.has("hp"):
		return 0
	var f := hp_now(pc) / maxf(1.0, hp_of(str(pc["t"]), int(pc.get("m", 1))))
	return 0 if f > 0.75 else (1 if f > 0.5 else (2 if f > 0.25 else 3))


static func lockable(id: String) -> bool:
	return str(info(id).get("mover", "")) in ["door", "gate", "hatch", "fence_gate"]


## What you get back taking a piece down: half its cost (all of it within a
## minute of placing it - a mistake undone).
static func refund(pc: Dictionary, now: float) -> Dictionary:
	var full := now - float(pc.get("at", -1e9)) < 60.0
	var out := {}
	var c := cost(str(pc["t"]), int(pc.get("m", 1)))
	for k in c:
		var n := int(c[k]) if full else floori(int(c[k]) * 0.5)
		if n > 0:
			out[k] = n
	return out


static func cost_text(c: Dictionary) -> String:
	var parts := []
	for k in c:
		parts.append("%d %s" % [int(c[k]), Items.display_name(k)])
	return ", ".join(parts)


# --- Geometry -------------------------------------------------------------------------

static func yaw(r: int) -> float:
	return float(r) * PI / 6.0


static func turn(r: int) -> Basis:
	return Basis(Vector3.UP, yaw(r))


static func vec(a) -> Vector3:
	if a is Vector3:
		return a
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


## A place's key (to the quarter metre): sockets that meet are one key.
static func key(v: Vector3) -> String:
	return "%d,%d,%d" % [roundi(v.x * 4.0), roundi(v.y * 4.0), roundi(v.z * 4.0)]


## The turn (30 degree steps) whose +z is `n` (along the ground).
static func r_facing(n: Vector3) -> int:
	return posmod(roundi(atan2(n.x, n.z) / (PI / 6.0)), 12)


## The turn whose +x is `e`.
static func r_along(e: Vector3) -> int:
	return posmod(roundi(atan2(-e.z, e.x) / (PI / 6.0)), 12)


## A plate's outline, its own (x, z).
static func outline(shape: String) -> PackedVector2Array:
	if shape == "tri":
		return PackedVector2Array([Vector2(-CELL * 0.5, -TRI_R), Vector2(CELL * 0.5, -TRI_R), Vector2(0, TRI_H - TRI_R)])
	var e := extent(shape)
	if shape != "sq":   # (a half: 4 m along x, 2 m deep; a quarter: 2 x 2)
		return PackedVector2Array([Vector2(-e.x, -e.y), Vector2(e.x, -e.y), Vector2(e.x, e.y), Vector2(-e.x, e.y)])
	var h := CELL * 0.5
	return PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])


## A plate's half size (x along its first edge, y its depth): squares 2 x 2 m, halves 2 x 1, quarters 1 x 1.
static func extent(shape: String) -> Vector2:
	match shape:
		"half": return Vector2(CELL * 0.5, CELL * 0.25)
		"quarter": return Vector2(CELL * 0.25, CELL * 0.25)
		"tri": return Vector2(CELL * 0.5, TRI_R)
	return Vector2(CELL * 0.5, CELL * 0.5)


## A plate piece's corners in the frame (at its anchor's height).
static func corners(pc: Dictionary) -> Array:
	var p := vec(pc["p"])
	var b := turn(int(pc.get("r", 0)))
	var out := []
	for q in outline(str(info(str(pc["t"])).get("shape", "sq"))):
		out.append(p + b * Vector3(q.x, 0, q.y))
	return out


## Its edges: [a, b, middle, out (unit, along the ground)].
static func edges(pc: Dictionary) -> Array:
	var cs := corners(pc)
	var c := vec(pc["p"])
	var out := []
	for i in cs.size():
		var a: Vector3 = cs[i]
		var b: Vector3 = cs[(i + 1) % cs.size()]
		var m := (a + b) * 0.5
		var e := (b - a).normalized()
		var n := Vector3(e.z, 0, -e.x)
		if n.dot(m - c) < 0.0:
			n = -n
		out.append([a, b, m, n])
	return out


## An edge piece's two ends (frame, at its foot).
static func ends(pc: Dictionary) -> Array:
	var p := vec(pc["p"])
	var x := turn(int(pc.get("r", 0))) * Vector3(CELL * 0.5, 0, 0)
	return [p - x, p + x]


## How tall a piece stands over its anchor (its top - the next storey's floor for walls).
static func height(id: String) -> float:
	var I := info(id)
	if I.get("low", false):
		return 1.15
	match id:
		"steps": return 0.0
		"wall_slope": return H + RISE
		"stairs", "stairs_spiral", "ramp", "ladder": return WALL_H
	if I["kind"] in ["edge", "corner"]:
		return WALL_H
	return 0.0


# --- Materials -------------------------------------------------------------------------

static var _ghosts := {}


## The building shader in style `s`'s palette, for built pieces: CosmosTown's
## look with its trim always metal (bronze), the paints and the flames' glow.
static func material(s: String) -> ShaderMaterial:
	return CosmosTown.material(s, true)


## The preview's: "ok" green, "bad" red, "pick" amber (what you'd take down).
static func ghost_material(k: String) -> StandardMaterial3D:
	if _ghosts.has(k):
		return _ghosts[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = {"ok": Color(0.35, 1.0, 0.55, 0.38), "bad": Color(1.0, 0.25, 0.18, 0.42), "pick": Color(1.0, 0.7, 0.2, 0.45)}.get(k, Color(1, 1, 1, 0.3))
	m.render_priority = 1
	_ghosts[k] = m
	return m


# --- A piece's faces --------------------------------------------------------------------

## A piece's faces into `out` (its frame's), at its place - its model's (TownLook.kit(id): an ECurve object of every
## tier and style of it, edited in Morpheas - the variant for its tier and style); what's solid of it, what swings,
## its lights and uses: {solids, movers, lights, uses} (the model's: its parts' extras). `at_origin`: at the frame's
## middle, unturned (a preview's mesh). `leaves`: its hinged leaves made too (a town's buildings: none - their doorways
## open). Its model read now if it isn't yet (TownLook.now) on the main thread; on a worker one not read yet gives
## nothing (CosmosStructure reads them before its job).
static func emit(out, pc: Dictionary, at_origin := false, leaves := true) -> Dictionary:
	var id := str(pc["t"])
	var s := str(pc.get("s", "minoa"))
	var p := Vector3.ZERO if at_origin else vec(pc["p"])
	var r := 0 if at_origin else int(pc.get("r", 0))
	var res := {"solids": [], "movers": [], "lights": [], "uses": [], "leaves": leaves}
	var v := variant(id, int(pc.get("m", 1)), s)
	if v.is_empty():
		return res
	var vi: Dictionary = (v["body"] as Dictionary).get("info", {})
	var y := p.y
	var d := maxf(0.6, float(pc.get("d", 1.2))) if bool(info(id).get("found", false)) else 1.2
	var deform := Callable()
	if absf(d - 1.2) > 0.001:   # (a foundation's foot pushed down to the ground: its depth)
		var dd := d - 1.2
		deform = func(q: Vector3) -> Vector3: return q - Vector3(0, dd, 0) if q.y < -0.5 else q
	var lb := CosmosTown.Builder.new()
	TownLook.into(lb, v["body"], Transform3D(Basis(), Vector3(0, y, 0)), 1.0, deform)
	merge(out, lb, r, p, int(pc.get("c", 0)), wear_level(pc))
	var xf := Transform3D(turn(r), Vector3(p.x, 0.0, p.z))
	for so in vi.get("solids", []):
		res["solids"].append(place_solid(_solid_of(so, y, d), r, p))
	for l in vi.get("lights", []):
		res["lights"].append(xf * (TownLook.vec(l) + Vector3(0, y, 0)))
	for u in vi.get("uses", []):
		res["uses"].append([str(u[0]), xf * (TownLook.vec(u[1]) + Vector3(0, y, 0))])
	if leaves:
		for lf: Dictionary in v["leaves"]:
			var li: Dictionary = lf.get("info", {})
			var lx := _xf_of(li.get("xf", []))
			var b := CosmosTown.Builder.new()   # (its leaf in its own frame: hinged at its origin)
			TownLook.into(b, lf, lx.affine_inverse())
			var bx: Array = li.get("box", [0, 0, 0, 0, 0, 0])
			var mv := {"lb": b, "xf": xf * Transform3D(lx.basis, lx.origin + Vector3(0, y, 0)), "axis": TownLook.vec(li.get("axis", [0, 1, 0])),
				"angle": float(li.get("angle", 0.0)), "box": AABB(Vector3(float(bx[0]), float(bx[1]), float(bx[2])), Vector3(float(bx[3]), float(bx[4]), float(bx[5])))}
			if bool(li.get("walk", false)):
				mv["walk"] = true
			if bool(li.get("open0", false)):
				mv["open0"] = true
			res["movers"].append(mv)
	return res


static var _variants := {}    # "<id>|<tier>/<style>" -> {body, leaves}
static var _vlock := Mutex.new()


## Piece `id`'s variant for tier `m`, style `s` (`low`: a post's under a low wall) - {body: TownLook piece, leaves:
## [its leaves' pieces, in order]}; {} if its model isn't read (a worker) or has none such.
static func variant(id: String, m: int, s: String, low := false) -> Dictionary:
	var who := "%d/%s%s" % [m, s if s in STYLES else "minoa", "/low" if low else ""]
	var key := id + "|" + who
	_vlock.lock()
	var hit: Dictionary = _variants.get(key, {})
	_vlock.unlock()
	if not hit.is_empty():
		return hit
	var path := TownLook.kit(id)
	var ps := TownLook.pieces(path)
	if ps.is_empty() and OS.get_thread_caller_id() == OS.get_main_thread_id():
		TownLook.now([path])
		ps = TownLook.pieces(path)
	for k in ps:
		var pc: Dictionary = ps[k]
		if str(k).contains("#") or not (pc.get("info", {}).get("for", []) as Array).has(who):
			continue
		var leaves: Array = []
		var n := 0
		while ps.has("%s#%d" % [k, n]):
			leaves.append(ps["%s#%d" % [k, n]])
			n += 1
		hit = {"body": pc, "leaves": leaves}
		break
	if not hit.is_empty():
		_vlock.lock()
		_variants[key] = hit
		_vlock.unlock()
	return hit


## (A model saved again in Morpheas) Its variants read again.
static func forget() -> void:
	_vlock.lock()
	_variants.clear()
	_vlock.unlock()


## A solid as the model keeps it (JSON: an AABB's [x, y, z, sx, sy, sz] or ["prism", [[x, z]...], y0, y1, [[a, b, c]...],
## mode]) at height `y` - a foundation's foot at its depth `d`.
static func _solid_of(so: Array, y: float, d: float):
	if so.size() > 0 and str(so[0]) == "prism":
		var poly := PackedVector2Array()
		for q in so[1]:
			poly.append(Vector2(float(q[0]), float(q[1])))
		var planes: Array = (so[4] as Array).map(func(pl): return Vector3(float(pl[0]), float(pl[1]), float(pl[2]) + y))
		var y0 := float(so[2])
		return ["prism", poly, (y0 - (d - 1.2) if y0 < -1.0 else y0) + y, float(so[3]) + y, planes, int(so[5])]
	var a := AABB(Vector3(float(so[0]), float(so[1]) + y, float(so[2])), Vector3(float(so[3]), float(so[4]), float(so[5])))
	if float(so[1]) < -1.0 and d != 1.2:   # (a foundation's: down to its depth)
		a.position.y -= d - 1.2
		a.size.y += d - 1.2
	return a


static func _xf_of(a: Array) -> Transform3D:
	if a.size() < 12:
		return Transform3D()
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))


## `src`'s faces turned by `r` round the vertical and moved to `p` (x, z: its
## heights are already the frame's), into `dst`; painted `paint` (COLOR.a).
## `wear`: how worn it is, 0 sound - 3 nearly broken (cracks, soot: the shader). COLOR.a = 1 - (paint + 9 wear) / 64.
static func merge(dst, src, r: int, p: Vector3, paint := 0, wear := 0) -> void:
	var base: int = dst.verts.size()
	var xf := Transform3D(turn(r), Vector3(p.x, 0.0, p.z))
	dst.verts.append_array(xf * src.verts)
	dst.norms.append_array(Transform3D(turn(r), Vector3.ZERO) * src.norms)
	if paint == 0 and wear == 0:
		dst.cols.append_array(src.cols)
	else:
		var a := 1.0 - (paint + 9 * wear) / 64.0
		for c in src.cols:
			dst.cols.append(Color(c.r, c.g, c.b, a))
	var idx: PackedInt32Array = src.idx.duplicate()
	if base > 0:
		for i in idx.size():
			idx[i] += base
	dst.idx.append_array(idx)


## A solid of a piece's own (an AABB, or ["prism", outline, y0, y1, planes,
## mode] - its x, z its own) into the frame: an AABB still when turned a
## quarter, else a Prism.
static func place_solid(so, r: int, p: Vector3):
	var b := turn(r)
	var xz := Vector3(p.x, 0.0, p.z)
	if so is AABB:
		var box: AABB = so
		if r % 3 == 0:
			var a := b * box.position + xz
			var e := b * box.end + xz
			return AABB(a.min(e), (a.max(e) - a.min(e)))
		so = ["prism", PackedVector2Array([Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.position.z),
			Vector2(box.end.x, box.end.z), Vector2(box.position.x, box.end.z)]), box.position.y, box.end.y, [], 0]
	var poly := PackedVector2Array()
	for q: Vector2 in so[1]:
		var w := b * Vector3(q.x, 0, q.y) + xz
		poly.append(Vector2(w.x, w.z))
	var c := cos(yaw(r))
	var sn := sin(yaw(r))
	var planes := []
	for pl: Vector3 in so[4]:
		var A := pl.x * c + pl.y * sn
		var Bz := -pl.x * sn + pl.y * c
		planes.append(Vector3(A, Bz, pl.z - A * p.x - Bz * p.z))
	return CosmosSolids.Prism.new(poly, float(so[2]), float(so[3]), planes, int(so[5]))


## A post where walls meet (one a corner, at `at`, `h` tall - under a low wall 1.15 m, else a storey's): a pilaster
## of the tier's (the "post" model's variant). What's solid of it.
static func post(lb, at: Vector3, h: float, m: int, s: String) -> Array:
	var v := variant("post", m, s, h < 2.0)
	if v.is_empty():
		return []
	TownLook.into(lb, v["body"], Transform3D(Basis(), at))
	var out: Array = []
	for so in (v["body"] as Dictionary).get("info", {}).get("solids", []):
		var a: AABB = _solid_of(so, 0.0, 1.2)
		out.append(AABB(a.position + at, a.size))
	return out


# --- A piece's picture (the build menu, the HUD) --------------------------------------

## A line drawing of piece `id` in `rect` (its elevation, or plan for plates).
static func draw_icon(ci: CanvasItem, id: String, rect: Rect2, col: Color) -> void:
	var c := rect.get_center()
	var s := minf(rect.size.x, rect.size.y) * 0.42
	var w := maxf(1.5, s * 0.07)
	var P := func(pts: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in pts:
			out.append(c + (p as Vector2) * s)
		return out
	var fill := Color(col, 0.22)
	var line := func(pts: Array, closed := true) -> void:
		var pp: PackedVector2Array = P.call(pts)
		if closed:
			pp.append(pp[0])
		ci.draw_polyline(pp, col, w, true)
	var poly := func(pts: Array) -> void:
		ci.draw_colored_polygon(P.call(pts), fill)
		line.call(pts)
	match id:
		"foundation", "floor", "hatch", "roof_flat":
			var y0 := 0.1 if id == "foundation" else -0.05
			poly.call([Vector2(-0.9, y0 - 0.35), Vector2(0.2, y0 - 0.7), Vector2(0.9, y0 - 0.35), Vector2(-0.2, y0)])
			if id == "foundation":
				poly.call([Vector2(-0.9, y0 - 0.35), Vector2(-0.2, y0), Vector2(-0.2, y0 + 0.5), Vector2(-0.9, y0 + 0.15)])
				poly.call([Vector2(-0.2, y0), Vector2(0.9, y0 - 0.35), Vector2(0.9, y0 + 0.15), Vector2(-0.2, y0 + 0.5)])
			else:
				line.call([Vector2(-0.9, y0 - 0.35), Vector2(-0.9, y0 - 0.25), Vector2(-0.2, y0 + 0.1), Vector2(0.9, y0 - 0.25), Vector2(0.9, y0 - 0.35)], false)
			if id == "hatch":
				poly.call([Vector2(0.0, y0 - 0.45), Vector2(0.35, y0 - 0.58), Vector2(0.55, y0 - 0.47), Vector2(0.2, y0 - 0.34)])
			if id == "roof_flat":
				line.call([Vector2(-0.95, y0 - 0.45), Vector2(0.2, y0 - 0.82), Vector2(0.95, y0 - 0.45)], false)
		"foundation_tri", "floor_tri":
			poly.call([Vector2(-0.9, 0.3), Vector2(0.9, 0.3), Vector2(0.0, -0.6)])
			if id == "foundation_tri":
				line.call([Vector2(-0.9, 0.3), Vector2(-0.9, 0.6), Vector2(0.9, 0.6), Vector2(0.9, 0.3)], false)
		"steps":
			poly.call([Vector2(-0.8, 0.7), Vector2(-0.8, 0.3), Vector2(-0.3, 0.3), Vector2(-0.3, -0.1), Vector2(0.2, -0.1), Vector2(0.2, -0.5), Vector2(0.8, -0.5), Vector2(0.8, 0.7)])
		"wall", "half_wall", "wall_top", "doorway", "door", "window", "arch", "gate":
			var top := -0.75 if id != "half_wall" else 0.1
			var bot := 0.75 if id != "wall_top" else -0.1
			poly.call([Vector2(-0.85, top), Vector2(0.85, top), Vector2(0.85, bot), Vector2(-0.85, bot)])
			ci.draw_line(c + Vector2(-0.85, top + 0.18) * s, c + Vector2(0.85, top + 0.18) * s, col, w * 0.7)
			match id:
				"doorway", "door":
					ci.draw_rect(Rect2(c + Vector2(-0.28, -0.25) * s, Vector2(0.56, 1.0) * s), Color(0, 0, 0, 0.55) if id == "doorway" else fill)
					line.call([Vector2(-0.28, 0.75), Vector2(-0.28, -0.25), Vector2(0.28, -0.25), Vector2(0.28, 0.75)], false)
					if id == "door":
						ci.draw_circle(c + Vector2(0.16, 0.25) * s, w, col)
				"window":
					ci.draw_rect(Rect2(c + Vector2(-0.3, -0.35) * s, Vector2(0.6, 0.45) * s), Color(0, 0, 0, 0.55))
					line.call([Vector2(-0.3, -0.35), Vector2(0.3, -0.35), Vector2(0.3, 0.1), Vector2(-0.3, 0.1)])
					line.call([Vector2(-0.3, -0.35), Vector2(-0.55, -0.3), Vector2(-0.55, 0.05), Vector2(-0.3, 0.1)])
					line.call([Vector2(0.3, -0.35), Vector2(0.55, -0.3), Vector2(0.55, 0.05), Vector2(0.3, 0.1)])
				"arch":
					ci.draw_rect(Rect2(c + Vector2(-0.6, -0.3) * s, Vector2(1.2, 1.05) * s), Color(0, 0, 0, 0.55))
					line.call([Vector2(-0.6, 0.75), Vector2(-0.6, -0.3), Vector2(0.6, -0.3), Vector2(0.6, 0.75)], false)
				"gate":
					ci.draw_rect(Rect2(c + Vector2(-0.72, -0.45) * s, Vector2(1.44, 1.2) * s), fill)
					line.call([Vector2(-0.72, 0.75), Vector2(-0.72, -0.45), Vector2(0.72, -0.45), Vector2(0.72, 0.75)], false)
					ci.draw_line(c + Vector2(0, -0.45) * s, c + Vector2(0, 0.75) * s, col, w)
		"wall_slope":
			poly.call([Vector2(-0.85, 0.6), Vector2(0.85, 0.6), Vector2(0.85, -0.6)])
		"roof", "roof_hip", "roof_valley", "roof_peak", "roof_tri":
			match id:
				"roof": poly.call([Vector2(-0.9, 0.5), Vector2(0.3, 0.5), Vector2(0.9, -0.4), Vector2(-0.3, -0.4)])
				"roof_hip":
					poly.call([Vector2(-0.9, 0.5), Vector2(0.5, 0.5), Vector2(0.6, -0.4)])
					poly.call([Vector2(0.5, 0.5), Vector2(0.95, 0.2), Vector2(0.6, -0.4)])
				"roof_valley":
					poly.call([Vector2(-0.9, -0.3), Vector2(0.5, -0.3), Vector2(0.0, 0.5)])
					poly.call([Vector2(0.5, -0.3), Vector2(0.95, -0.55), Vector2(0.0, 0.5)])
				"roof_peak":
					poly.call([Vector2(-0.9, 0.45), Vector2(0.0, -0.55), Vector2(0.9, 0.45)])
					line.call([Vector2(0.0, -0.55), Vector2(0.25, 0.6)], false)
				"roof_tri":
					poly.call([Vector2(-0.8, 0.5), Vector2(0.0, -0.5), Vector2(0.8, 0.5)])
					line.call([Vector2(0.0, -0.5), Vector2(0.0, 0.62), Vector2(-0.8, 0.5)], false)
		"stairs", "ramp":
			if id == "ramp":
				poly.call([Vector2(-0.85, 0.7), Vector2(0.85, -0.7), Vector2(0.85, 0.7)])
			else:
				var pts := [Vector2(-0.85, 0.7)]
				for k in 5:
					pts.append(Vector2(-0.85 + k * 0.34, 0.7 - (k + 1) * 0.28))
					pts.append(Vector2(-0.85 + (k + 1) * 0.34, 0.7 - (k + 1) * 0.28))
				pts.append(Vector2(0.85, 0.7))
				poly.call(pts)
		"stairs_spiral":
			ci.draw_line(c + Vector2(0, -0.85) * s, c + Vector2(0, 0.85) * s, col, w * 1.5)
			for k in 6:
				var yy := 0.7 - k * 0.28
				var x := 0.7 if k % 2 == 0 else -0.7
				line.call([Vector2(0, yy), Vector2(x, yy - 0.1), Vector2(x, yy + 0.02)], false)
		"ladder":
			for sx: float in [-0.35, 0.35]:
				ci.draw_line(c + Vector2(sx, -0.85) * s, c + Vector2(sx, 0.85) * s, col, w * 1.3)
			for k in 6:
				ci.draw_line(c + Vector2(-0.35, -0.65 + k * 0.27) * s, c + Vector2(0.35, -0.65 + k * 0.27) * s, col, w)
		"pillar":
			poly.call([Vector2(-0.18, -0.65), Vector2(0.18, -0.65), Vector2(0.24, 0.7), Vector2(-0.24, 0.7)])
			poly.call([Vector2(-0.4, -0.85), Vector2(0.4, -0.85), Vector2(0.3, -0.65), Vector2(-0.3, -0.65)])
		"beam":
			poly.call([Vector2(-0.9, -0.6), Vector2(0.9, -0.6), Vector2(0.9, -0.3), Vector2(-0.9, -0.3)])
			for sx: float in [-0.8, 0.8]:
				line.call([Vector2(sx - 0.1, -0.3), Vector2(sx - 0.1, 0.8), Vector2(sx + 0.1, 0.8), Vector2(sx + 0.1, -0.3)], false)
		"railing", "fence", "fence_gate":
			ci.draw_line(c + Vector2(-0.9, -0.3) * s, c + Vector2(0.9, -0.3) * s, col, w * 1.4)
			ci.draw_line(c + Vector2(-0.9, 0.2) * s, c + Vector2(0.9, 0.2) * s, col, w)
			for k in (7 if id == "railing" else 3):
				var x := -0.8 + k * (1.6 / (6.0 if id == "railing" else 2.0))
				ci.draw_line(c + Vector2(x, -0.45) * s, c + Vector2(x, 0.6) * s, col, w)
			if id == "fence_gate":
				ci.draw_line(c + Vector2(-0.6, 0.2) * s, c + Vector2(0.6, -0.3) * s, col, w)
		"lamp", "sconce", "kiln":
			if id == "kiln":
				poly.call([Vector2(-0.6, 0.75), Vector2(-0.55, -0.1), Vector2(-0.2, -0.6), Vector2(0.2, -0.6), Vector2(0.55, -0.1), Vector2(0.6, 0.75)])
				ci.draw_rect(Rect2(c + Vector2(-0.2, 0.2) * s, Vector2(0.4, 0.35) * s), Color(1.0, 0.55, 0.15, 0.9))
			else:
				if id == "lamp":
					line.call([Vector2(-0.4, 0.8), Vector2(0.0, -0.1), Vector2(0.4, 0.8)], false)
				else:
					line.call([Vector2(-0.6, -0.8), Vector2(-0.6, 0.4), Vector2(0.0, 0.0)], false)
				poly.call([Vector2(-0.4, -0.15), Vector2(0.4, -0.15), Vector2(0.25, 0.05), Vector2(-0.25, 0.05)])
				ci.draw_colored_polygon(P.call([Vector2(-0.22, -0.18), Vector2(0.0, -0.75), Vector2(0.22, -0.18)]), Color(1.0, 0.6, 0.2, 0.9))
		"chest":
			poly.call([Vector2(-0.75, -0.15), Vector2(0.75, -0.15), Vector2(0.75, 0.6), Vector2(-0.75, 0.6)])
			poly.call([Vector2(-0.8, -0.45), Vector2(0.8, -0.45), Vector2(0.8, -0.15), Vector2(-0.8, -0.15)])
			ci.draw_rect(Rect2(c + Vector2(-0.1, -0.2) * s, Vector2(0.2, 0.25) * s), col)
		"bed":
			poly.call([Vector2(-0.9, 0.1), Vector2(0.9, 0.1), Vector2(0.9, 0.4), Vector2(-0.9, 0.4)])
			poly.call([Vector2(-0.9, -0.45), Vector2(-0.75, -0.45), Vector2(-0.75, 0.6), Vector2(-0.9, 0.6)])
			poly.call([Vector2(-0.7, -0.05), Vector2(-0.35, -0.05), Vector2(-0.35, 0.1), Vector2(-0.7, 0.1)])
		"workbench", "table", "bench":
			var yt := -0.2 if id != "bench" else 0.1
			poly.call([Vector2(-0.9, yt - 0.12), Vector2(0.9, yt - 0.12), Vector2(0.9, yt), Vector2(-0.9, yt)])
			for sx: float in [-0.75, 0.75]:
				ci.draw_line(c + Vector2(sx, yt) * s, c + Vector2(sx, 0.75) * s, col, w * 1.3)
			if id == "workbench":
				poly.call([Vector2(-0.6, yt - 0.42), Vector2(-0.15, yt - 0.42), Vector2(-0.15, yt - 0.12), Vector2(-0.6, yt - 0.12)])
				ci.draw_line(c + Vector2(0.2, yt - 0.12) * s, c + Vector2(0.55, yt - 0.5) * s, col, w * 1.2)
		"pithos":
			poly.call([Vector2(-0.25, -0.75), Vector2(0.25, -0.75), Vector2(0.55, -0.2), Vector2(0.45, 0.4), Vector2(0.18, 0.78), Vector2(-0.18, 0.78), Vector2(-0.45, 0.4), Vector2(-0.55, -0.2)])
			ci.draw_line(c + Vector2(-0.52, -0.05) * s, c + Vector2(0.52, -0.05) * s, col, w)
		_:
			poly.call([Vector2(-0.6, -0.6), Vector2(0.6, -0.6), Vector2(0.6, 0.6), Vector2(-0.6, 0.6)])
