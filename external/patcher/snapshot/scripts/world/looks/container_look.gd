extends RefCounted
## A cargo container's look (the station ports' hover loaders carry them - scripts/world/station/hover_loader.gd - the
## ships' cargo arms lift them in and out of their holds, the ports' warehouses stack them): a corrugated steel box
## a dozen crates' worth, sci-fi - ribbed flanks between heavy corner posts, corner castings at its eight corners
## (the clamps and the arm's grabs lock on them), a pair of doors at its rear end with locking bars, four lifting
## eyes on its roof, a lit seal strip, its markings (the empire's emblem, a hazard band, an ID panel). One mesh in the
## empire's hull paint (EmpireKit zones; EmpireKit.mat("hull", emp)). In metres, its length along z (its doors at
## +z), its origin on the floor under its middle (its bottom centre).
## SIZE fits end-on through every ship's cargo hatch (ShipKit.HATCH_W 2.6 along the ship, HATCH_H 2.2 high: 0.2 m
## spare each side, 0.3 m over it).
## No class name (the live-code rule: a new script loaded by path) - load("res://scripts/world/looks/container_look.gd").
## Edited live in Morpheas (Talos): this file is the "Cargo container" entry's source.

const SIZE := Vector3(2.2, 1.9, 3.0)   # (x across, y up, z its length)
const UNITS := 24                       # cargo units a container holds
const BOX_UNITS := 2                    # a hand-carried box's
const POST := 0.14                      # its corner posts' thickness
const CASTING := 0.2                    # a corner casting's size
const RIB := 0.06                       # how far a rib stands out of its flank
const RIB_STEP := 0.25                  # m between ribs
const STYLES := 3                       # its paint's variants (by seed: main, accent, second accent)

static var _meshes := {}                # (a mesh a style: shared)


## {mesh (ArrayMesh), size (SIZE)}. `seed`: its paint (seed % STYLES - the empire's main colour, its accent, its second
## accent). `params`: {empire} (the zones' paint is the material's).
static func build(seed := 0, _params := {}) -> Dictionary:
	return {"mesh": mesh_of(seed), "size": SIZE}


## Its mesh for `seed` (shared, made once a style).
static func mesh_of(seed := 0) -> ArrayMesh:
	var style := posmod(seed, STYLES)
	if not _meshes.has(style):
		_meshes[style] = _make(style)
	return _meshes[style]


## Its surface's arrays for `seed` (shared, made once a style) - built from the code, never read back from a mesh:
## safe on a worker (a ship's hold built there copies them in - reading a mesh's arrays there waits on the main thread).
static func arrays_of(seed := 0) -> Array:
	var key := "arrays%d" % posmod(seed, STYLES)
	if not _meshes.has(key):
		_meshes[key] = _mesher(posmod(seed, STYLES)).arrays()
	return _meshes[key]


static func _make(style: int) -> ArrayMesh:
	return _mesher(style).commit()


static func _mesher(style: int) -> EmpireKit.Mesher:
	var m := EmpireKit.Mesher.new()
	var paint: int = [EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.ACCENT2][style]
	var hx := SIZE.x * 0.5
	var hz := SIZE.z * 0.5
	var H := SIZE.y
	var p := POST
	# Its shell: the floor frame, the roof, the flanks and the front wall set in between the posts.
	m.boxat(Vector3(SIZE.x - 0.02, 0.12, SIZE.z - 0.02), Vector3(0, 0.06, 0), EmpireKit.IRON)
	m.boxat(Vector3(SIZE.x - 0.06, 0.06, SIZE.z - 0.06), Vector3(0, H - 0.03, 0), paint)
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.04, H - 0.2, SIZE.z - p * 2.0), Vector3(sx * (hx - 0.05), H * 0.5, 0), paint)
	m.boxat(Vector3(SIZE.x - p * 2.0, H - 0.2, 0.04), Vector3(0, H * 0.5, -hz + 0.05), paint)
	# The ribs: upright corrugations down both flanks and across the front, a roof's ribs across.
	var n := int((SIZE.z - p * 2.0 - 0.1) / RIB_STEP)
	for sx in [-1.0, 1.0]:
		for k in n:
			var z := -hz + p + 0.05 + (k + 0.5) * (SIZE.z - p * 2.0 - 0.1) / n
			m.boxat(Vector3(RIB, H - 0.3, 0.09), Vector3(sx * (hx - 0.03 + RIB * 0.5 - 0.02), H * 0.5, z), paint)
	var nf := int((SIZE.x - p * 2.0) / RIB_STEP)
	for k in nf:
		var x := -hx + p + (k + 0.5) * (SIZE.x - p * 2.0) / nf
		m.boxat(Vector3(0.09, H - 0.3, RIB), Vector3(x, H * 0.5, -hz + 0.03 - RIB * 0.5 + 0.02), paint)
	for k in 5:
		m.boxat(Vector3(SIZE.x - p * 2.0, 0.03, 0.1), Vector3(0, H + 0.01, -hz + 0.45 + k * (SIZE.z - 0.9) / 4.0), paint)
	# The rails: top and bottom along each flank, across each end.
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.1, 0.12, SIZE.z), Vector3(sx * (hx - 0.05), H - 0.06, 0), EmpireKit.STEEL)
		m.boxat(Vector3(0.1, 0.16, SIZE.z), Vector3(sx * (hx - 0.05), 0.08, 0), EmpireKit.IRON)
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(SIZE.x, 0.12, 0.1), Vector3(0, H - 0.06, sz * (hz - 0.05)), EmpireKit.STEEL)
		m.boxat(Vector3(SIZE.x, 0.16, 0.1), Vector3(0, 0.08, sz * (hz - 0.05)), EmpireKit.IRON)
	# The corner posts and their castings (each a block with its slot on its faces - the twist locks' holes).
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			m.boxat(Vector3(p, H, p), Vector3(sx * (hx - p * 0.5), H * 0.5, sz * (hz - p * 0.5)), EmpireKit.STEEL)
			for y: float in [CASTING * 0.5, H - CASTING * 0.5]:
				var c := Vector3(sx * (hx - CASTING * 0.5 + 0.01), y, sz * (hz - CASTING * 0.5 + 0.01))
				m.boxat(Vector3(CASTING, CASTING, CASTING), c, EmpireKit.IRON)
				m.boxat(Vector3(0.012, 0.06, 0.11), c + Vector3(sx * CASTING * 0.5, 0, 0), EmpireKit.STEEL)
				m.boxat(Vector3(0.11, 0.06, 0.012), c + Vector3(0, 0, sz * CASTING * 0.5), EmpireKit.STEEL)
	# Its doors at the rear: two leaves, their hinges, two locking bars each with their cams and handles, a seal strip lit.
	var dz := hz + 0.005
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(hx - p - 0.01, H - 0.22, 0.04), Vector3(sx * (hx - p) * 0.5, H * 0.5, dz), paint)
		for k in 3:   # (its hinges)
			m.boxat(Vector3(0.06, 0.12, 0.05), Vector3(sx * (hx - p - 0.03), 0.4 + k * 0.55, dz + 0.03), EmpireKit.IRON)
		for bx: float in [0.28, 0.72]:
			var x: float = sx * (hx - p) * bx
			m.cyl(Vector3(x, 0.16, dz + 0.05), Vector3(x, H - 0.16, dz + 0.05), 0.022, 0.022, EmpireKit.STEEL, 8)
			for y: float in [0.2, H - 0.2]:
				m.boxat(Vector3(0.08, 0.08, 0.05), Vector3(x, y, dz + 0.04), EmpireKit.IRON)
			m.boxat(Vector3(0.04, 0.3, 0.04), Vector3(x + sx * 0.06, H * 0.45, dz + 0.08), EmpireKit.IRON)
	m.tone = EmpireKit.LAMP_BLUE
	m.boxat(Vector3(0.03, H - 0.4, 0.02), Vector3(0, H * 0.5, dz + 0.03), EmpireKit.LAMP)
	m.tone = 0.0
	# Its lifting eyes on the roof (the arm's grab hooks them), the hazard band down its flanks, its emblem, its ID panel.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var e := Vector3(sx * (hx - 0.35), H + 0.02, sz * (hz - 0.45))
			m.boxat(Vector3(0.16, 0.04, 0.16), e, EmpireKit.IRON)
			m.cyl(e + Vector3(0, 0.02, -0.05), e + Vector3(0, 0.02, 0.05), 0.07, 0.07, EmpireKit.STEEL, 10)
	for sx in [-1.0, 1.0]:
		var fx: float = sx * (hx + RIB - 0.02)
		m.panel(Vector3(fx, H - 0.32, 0), Vector3(0, 0, hz - p - 0.08), Vector3(0, 0.07, 0), EmpireKit.HAZARD, Vector3(sx, 0, 0))
		m.disc(Vector3(fx + sx * 0.005, H * 0.48, -hz * 0.35), Vector3(sx, 0, 0), Vector3.UP, 0.42, EmpireKit.ROUNDEL, 24)
		m.panel(Vector3(fx + sx * 0.005, H * 0.42, hz * 0.45), Vector3(0, 0, 0.28), Vector3(0, 0.16, 0), EmpireKit.SCREEN, Vector3(sx, 0, 0))
	m.panel(Vector3(0, H * 0.78, dz + 0.035), Vector3(0.24, 0, 0), Vector3(0, 0.1, 0), EmpireKit.HAZARD, Vector3(0, 0, 1))
	# Its feet: forklift-free (no pockets) - skids under it the clamps lock beside.
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.18, 0.05, SIZE.z - 0.3), Vector3(sx * 0.62, 0.025, 0), EmpireKit.IRON)
	return m
