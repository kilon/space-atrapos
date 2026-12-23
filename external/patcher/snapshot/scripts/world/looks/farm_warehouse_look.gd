extends RefCounted
## The farms' warehouses' look (town_farms.gd places them, farm_site.gd builds them - farm_building.gd the node): the
## city's building kit (CosmosTown.Builder) made a barn of the freight -
##   warehouse - a farm warehouse out among the fields (two a city): a long barn 16 x 12 m, a loft over its hall, a
##               louvred lantern along its roof, its loading bay on its -z side: a door and two broad loading arches
##               under an awning onto a paved container yard, the farms' harvest stacked there in containers (the
##               spaceport's own - container_look.gd) either side of the bay's middle, kept clear for the loaders;
##   depot     - the city warehouse at the city's edge, where the farms' freight is gathered for the spaceport: the same
##               barn bigger (24 x 16 m), four loading arches, its yard longer, two bays (the farm run's, the port run's).
## Both on a stone terrace `drop` m deep (the ground under it no lower), steps down at its +x end; inside sacks, crates and
## jars of the harvest. The hover loaders (farm_hover_look.gd "loader") stop at a bay off the yard's edge (bays()).
## Building-local: y up, the terrace's top at 0, +x toward the city (stead_frame), the yard and its bays at -z.
## No class name (the live-code rule): load("res://scripts/world/looks/farm_warehouse_look.gd").
## Edited live in Morpheas (Talos): this file is the "Farm warehouses" entry's source.
##   build(seed, {empire, kind})            # {building: warehouse(...)} (Morpheas)
##   warehouse(emp, seed, drop, kind)        # {arrays, solids, doors, posts, stack [Transform3D], styles [int], bays, foot}
##   bays(kind) / foot(kind)                 # its loaders' stops (building-local x, z) / its whole footprint (Rect2: x, z)

const BOX := preload("res://scripts/world/looks/container_look.gd")
## Each kind: its walls' corners (x, z), the arches' cells in its -z wall, the door's place along it (0..1), the yard's
## depth past the terrace, the gap in its kerb (half, x) where the loaders come up, the container stacks' columns (x) and
## how many high at most, its bays' x.
const KINDS := {
	"warehouse": {"mn": Vector2(-8, -6), "mx": Vector2(8, 6), "arches": [1, 3], "door_at": 0.67, "yard": 7.5, "gap": 3.2,
		"cols": [-7.2, -4.6, 4.6, 7.2], "high": 2, "bays": {"farm": 0.0}},
	"depot": {"mn": Vector2(-12, -8), "mx": Vector2(12, 8), "arches": [1, 2, 4, 5], "door_at": 0.6, "yard": 9.0, "gap": 7.4,
		"cols": [-12.4, -9.7, 10.6, 13.3], "high": 3, "bays": {"farm": -3.2, "port": 4.4}},
}
const TERRACE := 1.5           # m of terrace round its walls (its yard past it at -z)
const STEP_OUT := 4.0          # m of terrace before its +x end (its steps down from it)
const BAY_OFF := 6.5           # m from the yard's edge: a loader's stop (room to swing round behind it)
const LANTERN := 1.6           # m: the lantern's height over the roof
const AWNING_D := 2.6          # m: the awning out over the yard


## Its loaders' stops, building-local [x, z] each by name ("farm" - a farm warehouse's, the depot's from the fields;
## "port" - the depot's to the spaceport).
static func bays(kind: String) -> Dictionary:
	var K: Dictionary = KINDS.get(kind, KINDS["warehouse"])
	var z := (K["mn"] as Vector2).y - TERRACE - float(K["yard"]) - BAY_OFF
	var out := {}
	for k in K["bays"]:
		out[k] = Vector2(float(K["bays"][k]), z)
	return out


## Its whole footprint (building-local x, z): the terrace, the yard, the steps' run before it at most.
static func foot(kind: String) -> Rect2:
	var K: Dictionary = KINDS.get(kind, KINDS["warehouse"])
	var mn: Vector2 = K["mn"]
	var mx: Vector2 = K["mx"]
	var z0 := mn.y - TERRACE - float(K["yard"])
	return Rect2(Vector2(mn.x - TERRACE, z0), Vector2(mx.x + STEP_OUT - (mn.x - TERRACE), mx.y + TERRACE - z0))


static func warehouse(emp: String, seed: int, drop := 1.0, kind := "warehouse") -> Dictionary:
	var K: Dictionary = KINDS.get(kind, KINDS["warehouse"])
	var b := _builder(emp, seed)
	var mn: Vector2 = K["mn"]
	var mx: Vector2 = K["mx"]
	var fr := foot(kind)
	var y := CosmosTown.FLOOR
	# The terrace: under the barn, its yard and the steps' landing (one block, its pale paving on top).
	var d := maxf(drop, 0.3) + 0.6
	b.box(Vector3(fr.position.x, -d, fr.position.y), Vector3(fr.end.x, 0.0, fr.end.y), CosmosTown.STONE)
	b.box(Vector3(fr.position.x - 0.05, -0.12, fr.position.y - 0.05), Vector3(fr.end.x + 0.05, 0.02, fr.end.y + 0.05), CosmosTown.PALE, false, 2)
	var n := clampi(ceili(drop / 0.2), 0, 26)
	for i in n:   # (steps down from its +x end)
		var top := -0.2 * (i + 1)
		b.box(Vector3(fr.end.x + i * 0.4, -d, -1.4), Vector3(fr.end.x + 0.4 + i * 0.4, top, 1.4), CosmosTown.STONE)
	# The barn: two storeys (a loft over the hall), its door and loading arches in its -z wall, onto the yard.
	var top := b.block(mn, mx, 2, 0.0, 2, false, false, "farm_warehouse", float(K["door_at"]), K["arches"])
	# Its lantern: a raised, louvred roof along its middle (as the city's logistics house's).
	var cx := (mn.x + mx.x) * 0.5
	var cz := (mn.y + mx.y) * 0.5
	var hx := (mx.x - mn.x) * 0.5 - 1.4
	var lz := 2.4
	# (2026-12-23: a long vault with round eyes of windows down both its sides, a roll at its foot; a crest over the bay)
	var F := load("res://scripts/world/looks/town_form.gd") as GDScript
	b.box(Vector3(cx - hx, top, cz - lz), Vector3(cx + hx, top + LANTERN * 0.62, cz + lz), CosmosTown.WALL)
	for sd: float in [-1.0, 1.0]:
		var x := cx - hx + 0.9
		while x < cx + hx - 1.0:
			b.box(Vector3(x, top + 0.3, cz + sd * lz - 0.03), Vector3(x + 1.2, top + 0.85, cz + sd * lz + 0.03), CosmosTown.DARK, false)
			x += 1.8
	F.gable(b, Vector2(cx - hx, cz - lz), Vector2(cx + hx, cz + lz), top + LANTERN * 0.62, 1.9, "barrel", {"cyclades": CosmosTown.WALL, "mycenae": CosmosTown.STONE}.get(emp, CosmosTown.JAR), CosmosTown.WALL, CosmosTown.TRIM, 0.4, 0, true)
	F.crest(b, Vector3(cx, top + 0.45, mn.y - 0.2), Vector3.FORWARD, minf((mx.x - mn.x) * 0.45, 8.0), 1.5, CosmosTown.WALL, CosmosTown.TRIM, emp in ["sparta", "mycenae"])
	# The awning over its loading bay (the door and the arches), on brackets out from the wall, its red edge.
	var ay := y + BuildKit.WALL_H - 0.15
	var wz := mn.y
	F.sweep(b, Vector3(mn.x + 0.4, ay, wz - 0.1), Vector3(mx.x - 0.4, ay, wz - 0.1), Vector3.FORWARD, [Vector2(0.0, 0.62), Vector2(0.7, 0.55), Vector2(1.4, 0.4), Vector2(2.0, 0.17), Vector2(AWNING_D - 0.1, -0.1), Vector2(AWNING_D - 0.1, -0.1), Vector2(AWNING_D - 0.16, -0.17), Vector2(1.9, 0.07), Vector2(1.3, 0.3), Vector2(0.6, 0.45), Vector2(0.0, 0.52)], CosmosTown.RED)   # (a curved shell out over it)
	F.sweep(b, Vector3(mn.x + 0.4, ay, wz - 0.1), Vector3(mx.x - 0.4, ay, wz - 0.1), Vector3.FORWARD, [Vector2(AWNING_D - 0.16, -0.22), Vector2(AWNING_D - 0.02, -0.2), Vector2(AWNING_D + 0.04, -0.1), Vector2(AWNING_D - 0.06, -0.02)], CosmosTown.TRIM)
	var bx := mn.x + 0.8
	while bx < mx.x - 0.6:
		b.tube([Vector3(bx, ay - 0.9, wz - 0.2), Vector3(bx, ay - 0.5, wz - 0.75), Vector3(bx, ay - 0.05, wz - 1.6)], [0.09, 0.07, 0.05], 6, CosmosTown.WOOD)   # (curved brackets)
		bx += 2.6
	# The yard: a kerb along its edge (a gap in its middle where the loaders come up), a bollard each side of the gap.
	var ze := fr.position.y
	for sd: float in [-1.0, 1.0]:
		var x0 := float(K["gap"]) * sd
		var x1 := (fr.end.x - 0.2) if sd > 0.0 else (fr.position.x + 0.2)
		b.box(Vector3(minf(x0, x1), 0.0, ze + 0.1), Vector3(maxf(x0, x1), 0.22, ze + 0.4), CosmosTown.STONE, false)
		b.box(Vector3(x0 - 0.2, 0.0, ze + 0.15), Vector3(x0 + 0.2, 0.9, ze + 0.55), CosmosTown.BLACK)
		b.box(Vector3(x0 - 0.22, 0.9, ze + 0.13), Vector3(x0 + 0.22, 1.0, ze + 0.57), CosmosTown.RED, false)
	# Inside: the harvest - sacks and crates along its back wall, jars by its door, a rack of shelves.
	var T := BuildKit.WALL_T + 0.05
	var x := mn.x + T + 4.6   # (clear of the stairs' corner cell)
	while x < mx.x - T - 0.6:
		b._crate(Vector3(x, y, mx.y - T - 0.5), Vector3(0.8, 0.7, 0.75), true)
		if b.rng.randf() < 0.5:
			b._crate(Vector3(x, y + 0.7, mx.y - T - 0.5), Vector3(0.7, 0.6, 0.7), false)
		x += 1.1
	for k in 3:
		b._jar(Vector3(mx.x - T - 0.6, y, mn.y + T + 4.6 + k * 1.1))
	b._rack(mn.x + T + 4.4, mn.x + T + 8.4, (mn.y + mx.y) * 0.5 + 1.0, y)
	# The containers in the yard: stacked in columns either side of the bay's middle, their length across the yard.
	var csz: Vector3 = BOX.SIZE
	var stack: Array = []
	var styles: Array = []
	var zc := ze + csz.z * 0.5 + 0.9
	for cxs: float in K["cols"]:
		var h := 1 + b.rng.randi() % int(K["high"])
		for lv in h:
			stack.append(Transform3D(Basis.IDENTITY, Vector3(cxs, 0.02 + lv * csz.y, zc)))
			styles.append(b.rng.randi() % BOX.STYLES)
		b.solids.append(AABB(Vector3(cxs - csz.x * 0.5, 0.0, zc - csz.z * 0.5), Vector3(csz.x, h * csz.y, csz.z)))
	var door: Vector3 = (b.doors[0][0] as Vector3) if not b.doors.is_empty() else Vector3(0, y, mn.y)
	var bl := bays(kind)
	var posts := {"door": door + Vector3(0, 0, -2.0), "inside": door + Vector3(0, 0, 2.2)}
	for k in bl:
		posts["bay_" + str(k)] = Vector3((bl[k] as Vector2).x, 0.0, (bl[k] as Vector2).y)
	return {"arrays": _arrays_of(b), "solids": b.solids, "doors": b.doors, "posts": posts, "stack": stack, "styles": styles,
		"bays": bl, "foot": fr}


static func _builder(emp: String, seed: int) -> CosmosTown.Builder:
	var b := CosmosTown.Builder.new()
	b.rng.seed = seed
	b.emp = emp
	b.taper = float((CosmosTown.LOOKS.get(emp, CosmosTown.LOOKS[""]) as Array)[12])
	return b


static func _arrays_of(b: CosmosTown.Builder) -> Array:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.verts
	arr[Mesh.ARRAY_NORMAL] = b.norms
	arr[Mesh.ARRAY_COLOR] = b.cols
	arr[Mesh.ARRAY_INDEX] = b.idx
	return load("res://scripts/world/life/town_ec.gd").look_arrays(arr, {}, "%s" % b.emp)   # (as ECurve cages - town_ec.gd)


## (Morpheas) A farm warehouse or the city's depot on level ground: {building}.
static func build(seed := 0, params := {}) -> Dictionary:
	var kind := str(params.get("kind", "warehouse"))
	return {"building": warehouse(str(params.get("empire", "minoa")), seed, 0.6, kind if KINDS.has(kind) else "warehouse")}
