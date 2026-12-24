extends RefCounted
## A city's spaceport's look (town_spaceport.gd puts it in beside the city's landing field and runs it): the field
## made a port, in the city's empire's look (EmpireKit's zones - its paint, its accent, its emblem):
##   the passenger terminal - a long hall across the field's far end, its glazed front to the field (mullions, a
##     transom, the empire's roundel on the raised middle hall's fascia), two doorways with sliding glass doors under
##     canopies; inside, the clerks' counters along the back wall (a departures board over one), benches facing the
##     glass - the ships come and go out there; strips of light under its ceilings, lit by night;
##   the control tower - a landmark over the port (TOWER_TOP m): a lobby you walk into (its doorway's sliding doors,
##     the controller's desk, the lift's door), the shaft with the emblem on its four faces, the glazed cab lit by night,
##     its roof, the mast and its red beacon;
##   the floodlights - MAST_H m masts round the field and the pads, each a bank of lamps turned to the field, lit by night
##     (their glows on the ground: `pools`, a few real lights near you - town_spaceport.gd);
##   the apron's markings - the landing box round your ship's place, a ring in its middle, the loaders' lane from the
##     container warehouse (the station ports' own warehouse - warehouse.gd, its look warehouse_look.gd - set at
##     WAREHOUSE, where the field's first pad on that side stood) to the field.
## Meshes: `body` (EmpireKit's zones: the hull's paint), `lamps` (the town shader's lamp slot - lit by night), `glass`
## (the ports' glass), `pools` (lamp_pool.gdshader's discs), a door leaf's `leaf` / `leaf_glass` (its frame, its pane);
## `solids` (AABBs, town-local - walked on, walked round, the camera's), `doors` ({at (the doorway's middle on its sill,
## its inner face), in (into the building), w, h}), `posts` ([who, at, facing, sat] - its people's places), `floods`
## ([head, toward] - its masts' lamp banks), `inner` (where its rooms' lights hang).
## Town-local (CosmosTown's frame: y up, the field's middle CosmosTown.layout("city")["port"]); a city's only.
## No class name (the live-code rule): load("res://scripts/world/looks/spaceport_look.gd").

const VERSION := 1             # (its build: a spaceport built from an older one remakes itself - town_spaceport.gd)
# The terminal (town-local): its front (to the field) at T_X0, its back at T_X1, z within +-T_Z.
const T_X0 := 160.0
const T_X1 := 171.8
const T_Z := 24.0
const T_H := 7.0               # its wings' walls' height
const HALL_Z := 10.0           # the raised middle hall: z within +-HALL_Z
const HALL_H := 10.5
const WALL_T := 0.4
const FLOOR := 0.06            # its floors' top
const DOOR_W := 2.6
const DOOR_H := 3.0
const T_DOORS := [-8.5, 8.5]   # its doorways (z)
const GLASS_Y0 := 0.9          # the glass over the front's sill
const TRANSOM := 4.2           # the transom bar across the front (the canopies hung from it)
const BAY := 3.2               # m between the front's mullions at the most
const COUNTER_X := Vector2(168.4, 169.4)
const BENCH_X := [164.0, 166.6]
const BENCH_Z := 4.2           # each bench z within +-BENCH_Z
# The control tower: its lobby's middle (on the ground), its lobby's half size; the rest over it.
const TOWER := Vector3(156.0, 0.0, 47.0)
const LOBBY := 6.0
const LOBBY_H := 6.5
const SHAFT := 3.4             # its shaft's half width
const SHAFT_TOP := 46.0
const CAB_Y := 47.5            # its cab's floor
const CAB := 6.2               # its cab floor's half size
const TOWER_TOP := 61.0        # its beacon's top
# The floodlights: each mast's foot (town-local), their height.
const MASTS := [Vector3(149.0, 0, 36.5), Vector3(149.0, 0, -36.5), Vector3(90.0, 0, 36.0), Vector3(89.5, 0, -37.0),
	Vector3(150.0, 0, 80.0), Vector3(150.0, 0, -80.0)]
## As ECurve quad cages (station_ec.gd - track S2, always): the terminal, the tower, the masts, the markings layers
## of their own (the output's "ecm"); solids, doors, posts - the same data.
const SEC := preload("res://scripts/world/models/station_ec.gd")
const MAST_H := 30.0
const FLOOD_R := 36.0          # m: a mast's glow on the ground (its radius)
const FIELD_MID := Vector3(123.0, 0.0, 0.0)   # (what the masts face: the field's middle - CosmosTown.layout's port)
# The container warehouse: its middle (on the ground), along its front wall, toward its back wall (warehouse.gd's frame).
const WAREHOUSE := [Vector3(114.5, 0, -49.0), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
const MARK_Y := 0.075          # the apron's markings over the field's stone
const BOX := Rect2(95.0, -17.0, 56.0, 34.0)   # the landing box round your ship's place (x, z)


## A city's spaceport: params {site} (CosmosTown.sites' record) - its meshes and places (above). Any thread.
static func build(_seed := 0, params := {}) -> Dictionary:
	var site: Dictionary = params.get("site", {"kind": "city", "empire": "minoa"})
	var m := SEC.mesher("terminal")
	var L = LandingFieldLook.lamps()
	var G = LandingFieldLook.lamps()   # (the glass: its faces - its colour unused)
	var at := func(id: String) -> void:
		SEC.part(m, id)
		SEC.part(L.get_meta("ec", false), id)
		SEC.part(G.get_meta("ec", false), id)
	var solids: Array = []
	var doors: Array = []
	var posts: Array = []
	var inner: Array = []
	_terminal(m, L, G, solids, doors, posts, inner)
	at.call("tower")
	_tower(m, L, solids, doors, posts, inner)
	var floods: Array = []
	var discs: Array = []
	for qi in MASTS.size():
		at.call("masts#%d" % qi)
		_mast(m, L, MASTS[qi], solids, floods, discs)
	at.call("markings")
	_markings(m)
	var lf := SEC.mesher("leaf")
	var lg = LandingFieldLook.lamps()
	_leaf(lf, lg)
	var ecm := {}
	if SEC.is_rec(m):
		ecm = SEC.model("Spaceport", [m, L.get_meta("ec"), [G.get_meta("ec"), {"glass": true}]])
	return {"ecm": ecm,"body": m.arrays(), "lamps": L.arrays(), "glass": G.arrays(), "pools": _pools(discs), "leaf": lf.arrays(), "leaf_glass": lg.arrays(),
		"solids": solids, "doors": doors, "posts": posts, "floods": floods, "inner": inner, "empire": str(site.get("empire", "")), "version": VERSION}


## Is `site` one with a spaceport (a city)?
static func has_port(site: Dictionary) -> bool:
	return str(site.get("kind", "")) == "city"


## A box between two corners (town-local) in `zone`.
static func _bx(m: EmpireKit.Mesher, a: Vector3, b: Vector3, zone: int) -> void:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	m.boxat(hi - lo, (lo + hi) * 0.5, zone)


## The same box, solid (an AABB in `solids`).
static func _sb(m: EmpireKit.Mesher, a: Vector3, b: Vector3, zone: int, solids: Array) -> void:
	_bx(m, a, b, zone)
	solids.append(_aabb(a, b))


static func _aabb(a: Vector3, b: Vector3) -> AABB:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	return AABB(lo, hi - lo)


## A flat quad of glass (or a lamp's face) in the plane x = `x` (between z0..z1, y0..y1), facing `n`.
static func _pane_x(G, x: float, z0: float, z1: float, y0: float, y1: float, n := Vector3(-1, 0, 0)) -> void:
	G.quad(Vector3(x, y0, z0), Vector3(x, y0, z1), Vector3(x, y1, z1), Vector3(x, y1, z0), n)


## A lit strip under a ceiling (facing down: seen from below).
static func _ceil(L, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	L.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.DOWN)


# --- The terminal ------------------------------------------------------------------------------

static func _terminal(m: EmpireKit.Mesher, L, G, solids: Array, doors: Array, posts: Array, inner: Array) -> void:
	var x0 := T_X0
	var x1 := T_X1
	var z := T_Z
	var hz := HALL_Z
	# Its floor on a plinth; its back and end walls; the hall's walls over the wings' roofs.
	_sb(m, Vector3(x0 - 0.3, -0.5, -z - 0.3), Vector3(x1 + 0.3, FLOOR, z + 0.3), EmpireKit.IRON, solids)
	_sb(m, Vector3(x1 - WALL_T, FLOOR, -z), Vector3(x1, T_H, z), EmpireKit.MAIN, solids)
	_sb(m, Vector3(x1 - WALL_T, T_H, -hz), Vector3(x1, HALL_H, hz), EmpireKit.MAIN, solids)
	for sd in [-1.0, 1.0]:
		_sb(m, Vector3(x0, FLOOR, sd * z), Vector3(x1, T_H, sd * (z - WALL_T)), EmpireKit.MAIN, solids)
		_sb(m, Vector3(x0, T_H, sd * hz), Vector3(x1, HALL_H, sd * (hz - WALL_T)), EmpireKit.MAIN, solids)
		# (the wings' roofs, the band of the accent round their edge)
		_sb(m, Vector3(x0 - 0.5, T_H, sd * (z + 0.3)), Vector3(x1 + 0.3, T_H + 0.5, sd * hz), EmpireKit.ACCENT, solids)
		_bx(m, Vector3(x0 - 0.6, T_H + 0.5, sd * (z + 0.4)), Vector3(x1 + 0.4, T_H + 0.62, sd * hz), EmpireKit.GOLD)
	_sb(m, Vector3(x0 - 0.8, HALL_H, -hz - 0.4), Vector3(x1 + 0.4, HALL_H + 0.6, hz + 0.4), EmpireKit.ACCENT, solids)
	_bx(m, Vector3(x0 - 0.9, HALL_H + 0.6, -hz - 0.5), Vector3(x1 + 0.5, HALL_H + 0.74, hz + 0.5), EmpireKit.GOLD)
	# The front: its mullions (the doorways' jambs among them), its sill, its glass, the transom, the fascia over it.
	var posts_z: Array = [-z + WALL_T * 0.5, z - WALL_T * 0.5, -hz, hz]
	for d: float in T_DOORS:
		posts_z.append(d - DOOR_W * 0.5 - 0.12)
		posts_z.append(d + DOOR_W * 0.5 + 0.12)
	posts_z.sort()
	var filled: Array = []
	for i in posts_z.size() - 1:
		var a: float = posts_z[i]
		var b: float = posts_z[i + 1]
		filled.append(a)
		var n := ceili((b - a) / BAY)
		for k in range(1, n):
			filled.append(a + (b - a) * k / n)
	filled.append(posts_z.back())
	var fx := x0 + 0.2   # (the glass's plane)
	for i in filled.size() - 1:
		var a: float = filled[i]
		var b: float = filled[i + 1]
		var mid := (a + b) * 0.5
		var hall := absf(mid) < hz
		var top := (HALL_H - 3.1) if hall else (T_H - 1.6)
		var door := T_DOORS.any(func(d): return absf(mid - float(d)) < 0.2)
		if door:   # (the doorway: open to the floor, glass over its lintel)
			_bx(m, Vector3(x0, DOOR_H, a + 0.11), Vector3(x0 + WALL_T, DOOR_H + 0.25, b - 0.11), EmpireKit.STEEL)
			solids.append(_aabb(Vector3(x0, DOOR_H, a), Vector3(x0 + WALL_T, top, b)))
			_pane_x(G, fx, a + 0.11, b - 0.11, DOOR_H + 0.25, top)
			doors.append({"at": Vector3(x0 + WALL_T, FLOOR, mid), "in": Vector3(1, 0, 0), "w": DOOR_W, "h": DOOR_H})
		else:
			_sb(m, Vector3(x0, FLOOR, a), Vector3(x0 + WALL_T, GLASS_Y0, b), EmpireKit.MAIN, solids)
			_pane_x(G, fx, a + 0.11, b - 0.11, GLASS_Y0, top)
			solids.append(_aabb(Vector3(x0 + 0.1, GLASS_Y0, a), Vector3(x0 + 0.3, top, b)))
		_bx(m, Vector3(x0, top, a), Vector3(x0 + WALL_T, HALL_H if hall else T_H, b), EmpireKit.MAIN)   # (the fascia)
		solids.append(_aabb(Vector3(x0, top, a), Vector3(x0 + WALL_T, HALL_H if hall else T_H, b)))
	for p: float in filled:
		var hall := absf(p) < hz - 0.01
		var top := (HALL_H - 3.1) if hall else (T_H - 1.6)
		_bx(m, Vector3(fx - 0.11, FLOOR, p - 0.11), Vector3(fx + 0.11, top, p + 0.11), EmpireKit.STEEL)
	for seg in [[-z, -hz, T_H - 1.6], [-hz, hz, HALL_H - 3.1], [hz, z, T_H - 1.6]]:   # (the transom, the glass's head)
		var za: float = seg[0]
		var zb: float = seg[1]
		_bx(m, Vector3(fx - 0.13, TRANSOM, za), Vector3(fx + 0.13, TRANSOM + 0.22, zb), EmpireKit.STEEL)
		_bx(m, Vector3(x0 - 0.06, float(seg[2]), za), Vector3(x0 + 0.02, float(seg[2]) + 0.3, zb), EmpireKit.ACCENT)
	m.disc(Vector3(x0 - 0.04, HALL_H - 1.55, 0.0), Vector3(-1, 0, 0), Vector3.UP, 1.25, EmpireKit.ROUNDEL, 32)   # (the empire's emblem over the glass)
	for d: float in T_DOORS:   # (a canopy over each doorway, hung from the transom)
		_bx(m, Vector3(x0 - 3.2, TRANSOM - 0.05, d - 2.6), Vector3(fx, TRANSOM + 0.2, d + 2.6), EmpireKit.STEEL)
		_bx(m, Vector3(x0 - 3.3, TRANSOM - 0.12, d - 2.7), Vector3(x0 - 3.0, TRANSOM + 0.27, d + 2.7), EmpireKit.ACCENT)
		L.quad(Vector3(x0 - 2.6, TRANSOM - 0.06, d - 1.2), Vector3(x0 - 0.6, TRANSOM - 0.06, d - 1.2), Vector3(x0 - 0.6, TRANSOM - 0.06, d + 1.2), Vector3(x0 - 2.6, TRANSOM - 0.06, d + 1.2), Vector3.DOWN)
	# Inside: the counters (a board over the clerks'), the benches facing the glass, the lights under the ceilings.
	var cx: Vector2 = COUNTER_X
	for span in [Vector2(-17.0, -5.0), Vector2(5.0, 13.0)]:
		_sb(m, Vector3(cx.x, FLOOR, span.x), Vector3(cx.y, 1.06, span.y), EmpireKit.MAIN, solids)
		_bx(m, Vector3(cx.x - 0.12, 1.06, span.x - 0.1), Vector3(cx.y + 0.05, 1.14, span.y + 0.1), EmpireKit.ACCENT)
	for b: Array in [[-14.4, 1.15, EmpireKit.SCR.FLOWS], [-11.0, 2.2, EmpireKit.SCR.BOARD], [-7.6, 1.15, EmpireKit.SCR.LOG]]:   # (the departures board, a display each side)
		m.panel(Vector3(x1 - WALL_T - 0.03, 3.4, b[0]), Vector3(0, 0, b[1]), Vector3(0, -0.8, 0), EmpireKit.SCREEN, Vector3(-1, 0, 0), EmpireKit.scr(b[2]))
	_bx(m, Vector3(x1 - WALL_T - 0.08, 2.48, -15.8), Vector3(x1 - WALL_T, 4.32, -6.2), EmpireKit.STEEL)
	m.disc(Vector3(x1 - WALL_T - 0.03, 3.6, 9.0), Vector3(-1, 0, 0), Vector3.UP, 1.0, EmpireKit.ROUNDEL, 28)   # (the emblem over the other desk)
	for bx: float in BENCH_X:
		_bench(m, bx, solids)
	for wing in [[-z + WALL_T, -hz - 0.2, T_H - 0.02], [-hz + 0.2, hz - 0.2, HALL_H - 0.02], [hz + 0.2, z - WALL_T, T_H - 0.02]]:
		for lx in [162.6, 166.0, 169.6]:
			_ceil(L, lx - 0.25, lx + 0.25, float(wing[0]) + 0.8, float(wing[1]) - 0.8, float(wing[2]))
	inner.append(Vector3(165.6, 5.6, -12.0))
	inner.append(Vector3(165.6, 7.5, 0.0))
	inner.append(Vector3(165.6, 5.6, 12.0))
	# Its people: the clerk at the passengers' counter, the guide at the other, travellers on the benches and at the glass.
	posts.append(["clerk", Vector3(170.6, FLOOR, -11.0), Vector3(-1, 0, 0), false])
	posts.append(["guide", Vector3(170.6, FLOOR, 9.0), Vector3(-1, 0, 0), false])
	posts.append(["traveller", Vector3(BENCH_X[0], FLOOR, -2.8), Vector3(-1, 0, 0), true])
	posts.append(["traveller", Vector3(BENCH_X[0], FLOOR, 2.6), Vector3(-1, 0, 0), true])
	posts.append(["traveller", Vector3(BENCH_X[1], FLOOR, 0.4), Vector3(-1, 0, 0), true])
	posts.append(["traveller", Vector3(161.7, FLOOR, -15.5), Vector3(-1, 0, 0), false])
	posts.append(["traveller", Vector3(161.7, FLOOR, 17.5), Vector3(-1, 0, 0.3).normalized(), false])


## A bench along z at x `bx` (facing the glass, -x: its back on +x).
static func _bench(m: EmpireKit.Mesher, bx: float, solids: Array) -> void:
	var bz := BENCH_Z
	_bx(m, Vector3(bx - 0.26, 0.4, -bz), Vector3(bx + 0.26, 0.47, bz), EmpireKit.WOOD)
	_bx(m, Vector3(bx + 0.2, 0.47, -bz), Vector3(bx + 0.28, 0.98, bz), EmpireKit.WOOD)
	for k in 4:
		var lz := -bz + 0.4 + k * (2.0 * bz - 0.8) / 3.0
		_bx(m, Vector3(bx - 0.2, FLOOR, lz - 0.05), Vector3(bx + 0.24, 0.4, lz + 0.05), EmpireKit.IRON)
	solids.append(_aabb(Vector3(bx - 0.28, 0.0, -bz), Vector3(bx + 0.3, 0.98, bz)))


# --- The control tower -----------------------------------------------------------------------------

static func _tower(m: EmpireKit.Mesher, L, solids: Array, doors: Array, posts: Array, inner: Array) -> void:
	var c := TOWER
	var h := LOBBY
	var x0 := c.x - h
	var x1 := c.x + h
	var z0 := c.z - h
	var z1 := c.z + h
	# The lobby: its floor, its walls (its doorway in the face to the field, -z), its roof.
	_sb(m, Vector3(x0 - 0.3, -0.5, z0 - 0.3), Vector3(x1 + 0.3, FLOOR, z1 + 0.3), EmpireKit.IRON, solids)
	_sb(m, Vector3(x0, FLOOR, z1 - WALL_T), Vector3(x1, LOBBY_H, z1), EmpireKit.MAIN, solids)
	_sb(m, Vector3(x0, FLOOR, z0), Vector3(x0 + WALL_T, LOBBY_H, z1), EmpireKit.MAIN, solids)
	_sb(m, Vector3(x1 - WALL_T, FLOOR, z0), Vector3(x1, LOBBY_H, z1), EmpireKit.MAIN, solids)
	var dw := DOOR_W * 0.5
	_sb(m, Vector3(x0, FLOOR, z0), Vector3(c.x - dw - 0.12, LOBBY_H, z0 + WALL_T), EmpireKit.MAIN, solids)
	_sb(m, Vector3(c.x + dw + 0.12, FLOOR, z0), Vector3(x1, LOBBY_H, z0 + WALL_T), EmpireKit.MAIN, solids)
	_sb(m, Vector3(c.x - dw - 0.12, DOOR_H, z0), Vector3(c.x + dw + 0.12, LOBBY_H, z0 + WALL_T), EmpireKit.MAIN, solids)
	for sd in [-1.0, 1.0]:   # (the doorway's steel jambs)
		_bx(m, Vector3(c.x + sd * (dw + 0.12), FLOOR, z0 - 0.05), Vector3(c.x + sd * dw, DOOR_H, z0 + WALL_T + 0.05), EmpireKit.STEEL)
	_bx(m, Vector3(c.x - dw - 0.12, DOOR_H, z0 - 0.05), Vector3(c.x + dw + 0.12, DOOR_H + 0.14, z0 + WALL_T + 0.05), EmpireKit.STEEL)
	doors.append({"at": Vector3(c.x, FLOOR, z0 + WALL_T), "in": Vector3(0, 0, 1), "w": DOOR_W, "h": DOOR_H})
	_bx(m, Vector3(c.x - 2.6, DOOR_H + 0.5, z0 - 1.9), Vector3(c.x + 2.6, DOOR_H + 0.72, z0), EmpireKit.STEEL)   # (a canopy over it)
	L.quad(Vector3(c.x - 1.0, DOOR_H + 0.49, z0 - 1.4), Vector3(c.x + 1.0, DOOR_H + 0.49, z0 - 1.4), Vector3(c.x + 1.0, DOOR_H + 0.49, z0 - 0.4), Vector3(c.x - 1.0, DOOR_H + 0.49, z0 - 0.4), Vector3.DOWN)
	m.disc(Vector3(c.x, LOBBY_H - 1.3, z0 - 0.04), Vector3(0, 0, -1), Vector3.UP, 0.95, EmpireKit.ROUNDEL, 28)
	_sb(m, Vector3(x0 - 0.4, LOBBY_H, z0 - 0.4), Vector3(x1 + 0.4, LOBBY_H + 0.5, z1 + 0.4), EmpireKit.ACCENT, solids)
	_bx(m, Vector3(x0 - 0.5, LOBBY_H + 0.5, z0 - 0.5), Vector3(x1 + 0.5, LOBBY_H + 0.62, z1 + 0.5), EmpireKit.GOLD)
	for sd in [-1.0, 1.0]:   # (lit slits along its sides: a glow from the lobby by night)
		L.quad(Vector3(x0 + 1.2 if sd < 0.0 else x1 - 1.2, 4.6, z0 - 0.03), Vector3(x0 + 3.6 if sd < 0.0 else x1 - 3.6, 4.6, z0 - 0.03),
			Vector3(x0 + 3.6 if sd < 0.0 else x1 - 3.6, 5.4, z0 - 0.03), Vector3(x0 + 1.2 if sd < 0.0 else x1 - 1.2, 5.4, z0 - 0.03), Vector3(0, 0, -1))
	# Inside: the controller's desk, the lift's door, a light under the ceiling.
	_sb(m, Vector3(c.x - 2.0, FLOOR, c.z + 1.4), Vector3(c.x + 2.0, 1.06, c.z + 2.2), EmpireKit.MAIN, solids)
	_bx(m, Vector3(c.x - 2.1, 1.06, c.z + 1.3), Vector3(c.x + 2.1, 1.14, c.z + 2.3), EmpireKit.ACCENT)
	m.panel(Vector3(c.x, 1.3, z1 - WALL_T - 0.03), Vector3(0.85, 0, 0), Vector3(0, -1.2, 0), EmpireKit.STEEL, Vector3(0, 0, -1))   # (the lift's door)
	_bx(m, Vector3(c.x - 1.05, FLOOR, z1 - WALL_T - 0.08), Vector3(c.x + 1.05, 2.7, z1 - WALL_T), EmpireKit.IRON)
	m.panel(Vector3(c.x, 2.95, z1 - WALL_T - 0.05), Vector3(0.4, 0, 0), Vector3(0, -0.12, 0), EmpireKit.SCREEN, Vector3(0, 0, -1), EmpireKit.scr(EmpireKit.SCR.KEYS))
	_ceil(L, c.x - 3.0, c.x + 3.0, c.z - 1.0, c.z + 1.0, LOBBY_H - 0.02)
	inner.append(Vector3(c.x, 4.8, c.z - 1.0))
	posts.append(["controller", Vector3(c.x, FLOOR, c.z + 3.4), Vector3(0, 0, -1), false])
	# The shaft: the accent at its corners, the emblem on each face.
	var top := LOBBY_H + 0.5
	_sb(m, Vector3(c.x - SHAFT, top, c.z - SHAFT), Vector3(c.x + SHAFT, SHAFT_TOP, c.z + SHAFT), EmpireKit.MAIN, solids)
	for ex in [-1.0, 1.0]:
		for ez in [-1.0, 1.0]:
			_bx(m, Vector3(c.x + ex * (SHAFT - 0.3), top, c.z + ez * (SHAFT - 0.3)), Vector3(c.x + ex * (SHAFT + 0.12), SHAFT_TOP, c.z + ez * (SHAFT + 0.12)), EmpireKit.ACCENT)
	for f: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		m.disc(c + Vector3(0, 36.0, 0) + f * (SHAFT + 0.03), f, Vector3.UP, 2.2, EmpireKit.ROUNDEL, 32)
		for k in 3:   # (narrow lit windows up the shaft - its stairs)
			var y := 14.0 + k * 7.0
			var side := Vector3(-f.z, 0, f.x) * 0.25
			var p := c + f * (SHAFT + 0.03) + Vector3(0, y, 0)
			L.quad(p - side, p + side, p + side + Vector3(0, 2.2, 0), p - side + Vector3(0, 2.2, 0), f)
	# The cab: its neck, its floor, its lit windows between posts, its roof, the gold band; the mast and its beacon.
	_bx(m, Vector3(c.x - 2.6, SHAFT_TOP, c.z - 2.6), Vector3(c.x + 2.6, CAB_Y, c.z + 2.6), EmpireKit.IRON)
	_sb(m, Vector3(c.x - CAB, CAB_Y, c.z - CAB), Vector3(c.x + CAB, CAB_Y + 0.8, c.z + CAB), EmpireKit.IRON, solids)
	var wy0 := CAB_Y + 0.8
	var wy1 := wy0 + 3.3
	L.box(Vector3(c.x, (wy0 + wy1) * 0.5, c.z), Vector3((CAB - 0.4) * 2.0, wy1 - wy0, (CAB - 0.4) * 2.0))
	_bx(m, Vector3(c.x - CAB + 0.3, wy0, c.z - CAB + 0.3), Vector3(c.x + CAB - 0.3, wy0 + 0.6, c.z + CAB - 0.3), EmpireKit.MAIN)   # (under its windows)
	for ex in [-1.0, 0.0, 1.0]:
		for ez in [-1.0, 0.0, 1.0]:
			if ex == 0.0 and ez == 0.0:
				continue
			var p := c + Vector3(ex * (CAB - 0.35), 0, ez * (CAB - 0.35))
			_bx(m, Vector3(p.x - 0.22, wy0, p.z - 0.22), Vector3(p.x + 0.22, wy1, p.z + 0.22), EmpireKit.STEEL)
	solids.append(_aabb(Vector3(c.x - CAB, wy0, c.z - CAB), Vector3(c.x + CAB, wy1 + 0.8, c.z + CAB)))
	_bx(m, Vector3(c.x - CAB - 0.5, wy1, c.z - CAB - 0.5), Vector3(c.x + CAB + 0.5, wy1 + 0.7, c.z + CAB + 0.5), EmpireKit.ACCENT)
	_bx(m, Vector3(c.x - CAB - 0.6, wy1 + 0.7, c.z - CAB - 0.6), Vector3(c.x + CAB + 0.6, wy1 + 0.88, c.z + CAB + 0.6), EmpireKit.GOLD)
	var my := wy1 + 0.88
	m.cyl(c + Vector3(0, my, 0), c + Vector3(0, TOWER_TOP - 1.0, 0), 0.32, 0.16, EmpireKit.STEEL, 8)
	for k in 2:   # (its cross-arms)
		var ay := my + 2.5 + k * 3.0
		_bx(m, c + Vector3(-1.6 + k * 0.4, ay, -0.08), c + Vector3(1.6 - k * 0.4, ay + 0.16, 0.08), EmpireKit.STEEL)
	m.tone = EmpireKit.LAMP_RED
	m.boxat(Vector3(0.8, 0.8, 0.8), c + Vector3(0, TOWER_TOP - 0.6, 0), EmpireKit.LAMP)   # (its beacon: always lit, red)
	for ex in [-1.0, 1.0]:
		for ez in [-1.0, 1.0]:
			m.boxat(Vector3(0.3, 0.3, 0.3), c + Vector3(ex * CAB, my + 0.15, ez * CAB), EmpireKit.LAMP)
	m.tone = 0.0


# --- The floodlights ---------------------------------------------------------------------------------

## A mast at `q` (its foot): a plinth, its pole, a walkway and the bank of lamps at its head turned to the field.
static func _mast(m: EmpireKit.Mesher, L, q: Vector3, solids: Array, floods: Array, discs: Array) -> void:
	var to := Vector3(FIELD_MID.x - q.x, 0, FIELD_MID.z - q.z).normalized()
	var yaw := atan2(to.x, to.z)
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	_sb(m, q + Vector3(-1.1, 0, -1.1), q + Vector3(1.1, 0.8, 1.1), EmpireKit.IRON, solids)
	m.cyl(q + Vector3(0, 0.8, 0), q + Vector3(0, MAST_H + 0.4, 0), 0.55, 0.3, EmpireKit.STEEL, 10)
	solids.append(_aabb(q + Vector3(-0.56, 0.8, -0.56), q + Vector3(0.56, MAST_H, 0.56)))
	var hb := Basis(Vector3.UP, yaw)
	var head := q + Vector3(0, MAST_H, 0)
	m.box(Vector3(7.0, 0.14, 1.6), Transform3D(hb, head + to * 0.3), EmpireKit.STEEL)   # (the walkway under the lamps)
	m.box(Vector3(6.6, 0.3, 0.3), Transform3D(hb, head + Vector3(0, 0.25, 0) - to * 0.25), EmpireKit.STEEL)
	m.box(Vector3(6.6, 0.3, 0.3), Transform3D(hb, head + Vector3(0, 2.75, 0) - to * 0.25), EmpireKit.STEEL)
	var face := (to - Vector3.UP * 0.55).normalized()   # (the lamps turned down onto the field)
	var fu := face.cross(side).normalized()
	if fu.y < 0.0:
		fu = -fu
	for row in 2:
		for i in 4:
			var at := head + side * (-2.4 + 1.6 * i) + Vector3(0, 0.95 + row * 1.25, 0)
			m.box(Vector3(1.3, 1.0, 0.55), Transform3D(Basis(side, fu, -face), at), EmpireKit.IRON)   # (its housing)
			var lc := at + face * 0.29
			var a := side * 0.56
			var b := fu * 0.42
			L.quad(lc - a - b, lc + a - b, lc + a + b, lc - a + b, face)
	floods.append([head + Vector3(0, 1.6, 0) + to * 1.2, to])
	discs.append([Vector3(q.x, MARK_Y + 0.01, q.z) + to * (FLOOD_R * 0.55), FLOOD_R])


## The masts' glows on the ground: a soft disc each (its UVs -1..1 across it) - TownLamps._pools' way.
static func _pools(discs: Array) -> Array:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	for dc: Array in discs:
		var g: Vector3 = dc[0]
		var r: float = dc[1]
		var base := verts.size()
		for k in 4:
			var u := Vector2(-1.0 if k == 0 or k == 3 else 1.0, -1.0 if k < 2 else 1.0)
			verts.append(Vector3(g.x + u.x * r, g.y, g.z + u.y * r))
			uvs.append(u)
			norms.append(Vector3.UP)
			colors.append(Color(1, 1, 1, 1))
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


# --- The apron's markings ------------------------------------------------------------------------------

static func _markings(m: EmpireKit.Mesher) -> void:
	var y := MARK_Y
	var r := BOX
	var w := 0.35
	_strip(m, Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y + w), EmpireKit.HAZARD)
	_strip(m, Vector3(r.position.x, y, r.end.y - w), Vector3(r.end.x, y, r.end.y), EmpireKit.HAZARD)
	_strip(m, Vector3(r.position.x, y, r.position.y), Vector3(r.position.x + w, y, r.end.y), EmpireKit.HAZARD)
	_strip(m, Vector3(r.end.x - w, y, r.position.y), Vector3(r.end.x, y, r.end.y), EmpireKit.HAZARD)
	var c := FIELD_MID
	var n := 40
	for i in n:   # (the ring round its middle)
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		m.quad(c + p0 * 11.6 + Vector3(0, y, 0), c + p1 * 11.6 + Vector3(0, y, 0), c + p1 * 12.0 + Vector3(0, y, 0), c + p0 * 12.0 + Vector3(0, y, 0), EmpireKit.ACCENT, c + Vector3(0, y - 1.0, 0))
	var wc: Vector3 = WAREHOUSE[0]
	for sd in [-1.0, 1.0]:   # (the loaders' lane, from the warehouse's doorway to the landing box)
		var lx: float = wc.x + sd * 6.2
		_strip(m, Vector3(lx - 0.15, y, r.position.y), Vector3(lx + 0.15, y, wc.z + 11.6), EmpireKit.HAZARD)
	for k in 5:   # (chevrons down its middle, pointing to the field)
		var cz := wc.z + 15.0 + k * 3.4
		for sd in [-1.0, 1.0]:
			var a := Vector3(wc.x, y, cz + 1.2)
			var b := Vector3(wc.x + sd * 2.2, y, cz - 0.6)
			var dir := (b - a).normalized()
			var nrm := Vector3(-dir.z, 0, dir.x) * 0.22
			m.quad(a - nrm, b - nrm, b + nrm, a + nrm, EmpireKit.ACCENT, a - Vector3(0, 1, 0))


## A flat band on the ground between two corners, facing up.
static func _strip(m: EmpireKit.Mesher, a: Vector3, b: Vector3, zone: int) -> void:
	var y := a.y
	m.quad(Vector3(a.x, y, a.z), Vector3(b.x, y, a.z), Vector3(b.x, y, b.z), Vector3(a.x, y, b.z), zone, Vector3((a.x + b.x) * 0.5, y - 1.0, (a.z + b.z) * 0.5))


# --- A sliding door's leaf ------------------------------------------------------------------------------

## A leaf (its frame: x along its wall, y up from its foot, z its thickness; its middle at x 0, z 0): a steel frame
## round a pane of glass - LEAF_W x DOOR_H.
const LEAF_T := 0.07
static func leaf_w() -> float:
	return DOOR_W * 0.5 + 0.08


static func _leaf(m: EmpireKit.Mesher, G) -> void:
	var w := leaf_w() * 0.5
	var h := DOOR_H - 0.03
	var f := 0.09
	m.boxat(Vector3(f, h, LEAF_T), Vector3(-w + f * 0.5, h * 0.5, 0), EmpireKit.STEEL)
	m.boxat(Vector3(f, h, LEAF_T), Vector3(w - f * 0.5, h * 0.5, 0), EmpireKit.STEEL)
	m.boxat(Vector3(w * 2.0, f, LEAF_T), Vector3(0, f * 0.5, 0), EmpireKit.STEEL)
	m.boxat(Vector3(w * 2.0, f, LEAF_T), Vector3(0, h - f * 0.5, 0), EmpireKit.STEEL)
	m.boxat(Vector3(w * 2.0 - f * 2.0, 0.05, LEAF_T * 0.8), Vector3(0, 1.05, 0), EmpireKit.ACCENT)   # (a push bar of the accent)
	G.quad(Vector3(-w + f, f, 0), Vector3(w - f, f, 0), Vector3(w - f, h - f, 0), Vector3(-w + f, h - f, 0), Vector3(0, 0, 1))
