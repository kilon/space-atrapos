extends CosmosStation
## A megaship (the 3D game): a city that flies - 5 km from its prow to its engines - a station in every way
## (CosmosStation: its pads, each over a port with its lifts, the market and the rest; its guns, its solid parts),
## laid out as a ship (the Minoans' after external/images/minoa_megaship_1.png): one smooth hull - a long spindle,
## its section a rounded box, its prow a cone ringed with lights, its stern tapering to its engines - in its
## empire's stone and paint (red bands sweeping along it, its emblem on its flanks, rows of lit windows); along its
## back the towers of its city (spires in clusters, an arch over them) and its city's glass-sided block (mega_city.gd:
## the promenade, the living quarters, the lounges along the windows); blade fins under it. No decks out on arms:
## its bays are in its hull - a long letterbox opening in each flank, and in each three platforms of pads over their
## ports. Ships fly in through the opening, over their pad, and down onto it (each pad's way in: "gate" outside the
## opening, "inside" over the pad - CosmosNpcShip, the docking computer). The hull is one mesh made on a worker
## (`skin`), its solidity worked out from the same shape (`push_out`, `cam_hit`: the bays' hollows left open).
## Its fleet (scripts/world/space/mega_fleet.gd) sails it from world to world and carries what's aboard.
## A script of its own, no class name: loaded by path.

const DESIGN := 3               # (its look's version: a megaship of an older one is built again - mega_fleet.gd)
const HALF_L := 2500.0          # m: half its length (the prow's tip at -z, the engines at +z)
const A := 480.0                # m: half its beam at its widest
const B := 330.0                # m: half its height
const SE := 2.4                 # its section: |x/a|^SE + |y/b|^SE = 1 (2: an ellipse; more: squarer)
const FLAT := 1100.0            # |z| under this: the full section (the prow tapers forward of it, the stern aft)
const DECK_Y := -150.0          # its bays' platforms (their middle: the pads' tops 12.4 m over it)
const BAY_H := 240.0            # m: a bay's headroom over its decks
const OPEN := Vector2(-820.0, 450.0)   # z: its bays' openings, the same on both flanks
## Its bays' platforms: [side (+1 starboard, -1 port), z, big (one large pad) or three small].
const PLATFORMS := [[1.0, -610.0, false], [1.0, -215.0, true], [1.0, 240.0, false],
	[-1.0, -610.0, true], [-1.0, -215.0, false], [-1.0, 240.0, true]]
const CITY_AT := Vector3(0, 334.0, 900.0)   # the city's floor, its middle (the ship's space: on its back, aft)
const CITY_W := 64.0            # m: half its width (its windows' walls)
const CITY_L := 130.0           # m: half its length
const CITY_H := 18.0            # m: floor to roof
const WINDOW_H := 9.4           # m: the lounges' windows, from the floor up
const REACH := 2700.0
## Each empire's manner: `seg` sides round its drums, its marks.
const STYLES := {
	"athens": {"seg": 24, "columns": true},
	"sparta": {"seg": 6, "spikes": true},
	"mycenae": {"seg": 8, "studs": true},
	"ionia": {"seg": 32, "domes": true},
	"cyclades": {"seg": 32, "domes": true},
	"minoa": {"seg": 12, "horns": true, "spikes": true},
	"": {"seg": 16},
}


func setup(st: Dictionary, staged := false) -> void:
	super.setup(st, staged)
	reach = REACH
	set_meta("cam_reach", 7000.0)
	set_meta("mega", true)
	set_meta("design", DESIGN)
	set_meta("voids", voids())
	# Its hull: one mesh, made on a worker (put in when done - _process).
	var out: Array = []
	set_meta("skin_out", out)
	var emp := str(st.get("empire", ""))
	if bool(st.get("split", false)):   # (Morpheas: already on its worker - the hull made now, a part of its own)
		out.append(skin(emp))
		_put_hull()
		return
	set_meta("skin_task", WorkerThreadPool.add_task(func(): out.append(skin(emp)), false, "megaship hull"))
	set_process(true)


func _process(delta: float) -> void:
	super._process(delta)
	if has_meta("skin_task") and WorkerThreadPool.is_task_completed(int(get_meta("skin_task"))):
		WorkerThreadPool.wait_for_task_completion(int(get_meta("skin_task")))
		remove_meta("skin_task")
		_put_hull()
	if has_meta("skin_task"):
		set_process(true)   # (CosmosStation stops its own once baked: this waits on its hull)


## The hull made (meta skin_out) put in: one mesh, the empire's station material.
func _put_hull() -> void:
	var out: Array = get_meta("skin_out", [])
	if not out.is_empty():
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (out[0] as Array)[0])
		var mi := MeshInstance3D.new()
		mi.name = "Hull"
		mi.mesh = mesh
		mi.material_override = EmpireKit.mat("station", str(record.get("empire", "")))
		mi.set_meta("asset_part", "hull")
		add_child(mi)
	remove_meta("skin_out")


func _exit_tree() -> void:
	if has_meta("skin_task"):
		Jobs.adopt(int(get_meta("skin_task")))   # (let go, not waited for: skin() is static, it fills only `out`)
		remove_meta("skin_task")
	super._exit_tree()


# --- Its shape -----------------------------------------------------------------------------------------------------

## Its half-width and half-height at `z` (the prow's cone forward of FLAT, the stern's taper aft of it).
static func prof(z: float) -> Vector2:
	var f := 1.0
	if z < -FLAT:
		var u := clampf((z + HALF_L) / (HALF_L - FLAT), 0.0, 1.0)
		f = 0.04 + 0.96 * (1.0 - pow(1.0 - u, 1.8))
	elif z > FLAT:
		var u := clampf((z - FLAT) / (HALF_L - FLAT), 0.0, 1.0)
		f = 1.0 - 0.4 * pow(u, 1.6)
	return Vector2(A * f, B * f)


## The point of its section (half-sizes `ab`) at angle `t` (0: starboard, PI/2: its back).
static func sect(t: float, ab: Vector2) -> Vector2:
	var c := cos(t)
	var s := sin(t)
	return Vector2(ab.x * signf(c) * pow(absf(c), 2.0 / SE), ab.y * signf(s) * pow(absf(s), 2.0 / SE))


## The angle on its starboard side where its section is at height `y` (half-height `b`).
static func angle_at(y: float, b: float) -> float:
	return asin(signf(y) * pow(minf(absf(y) / b, 1.0), SE / 2.0))


## How far out its skin is (half-width) at height `y`, in the full section.
static func skin_x(y: float) -> float:
	return sect(angle_at(y, B), Vector2(A, B)).x


## Its skin's outward normal at section point `q` (half-sizes `ab`).
static func normal_at(q: Vector2, ab: Vector2) -> Vector2:
	return Vector2(signf(q.x) * pow(absf(q.x) / ab.x, SE - 1.0) / ab.x, signf(q.y) * pow(absf(q.y) / ab.y, SE - 1.0) / ab.y).normalized()


## Its bays' openings: from the bottom of their ports' floors up to their headroom.
static func open_y() -> Vector2:
	return Vector2(DECK_Y + CosmosStation.PORT_FLOOR - 3.5, DECK_Y + 12.0 + BAY_H)


## The platforms' depths: a big one's (one large pad), a small one's (three small): [deep (out from the hull), wide (along it)].
static func plat_size(big: bool) -> Vector2:
	if big:
		return Vector2(CosmosStation.PAD_LARGE + 60.0, CosmosStation.PAD_LARGE + 60.0)
	return Vector2(CosmosStation.PAD_SMALL + 70.0, CosmosStation.PAD_SMALL * 3.0 + 80.0)


## Where a platform's port's outer wall stands (half-width): at its skin by its decks.
static func x_out() -> float:
	return skin_x(DECK_Y) - 2.0


## The hollows of its bays, each flank's opening cut into z spans: [side, how far in (|x| its back wall), z0, z1] -
## a platform's as deep as it, the gaps between them as deep as the shallower beside them.
static func voids() -> Array:
	var out: Array = []
	for side: float in [1.0, -1.0]:
		var spans: Array = []   # [z0, z1, in]
		for p: Array in PLATFORMS:
			if float(p[0]) != side:
				continue
			var ps := plat_size(bool(p[2]))
			spans.append([float(p[1]) - ps.y * 0.5 - 3.0, float(p[1]) + ps.y * 0.5 + 3.0, x_out() - PORT_ROOMS - 2.0 - ps.x])
		spans.sort_custom(func(u, v): return float(u[0]) < float(v[0]))
		var z := OPEN.x
		for i in spans.size():
			var sp: Array = spans[i]
			if float(sp[0]) > z + 0.01:
				var deep := float(sp[2]) if i == 0 else maxf(float(sp[2]), float(spans[i - 1][2]))
				out.append([side, deep, z, float(sp[0])])
			out.append([side, float(sp[2]), float(sp[0]), float(sp[1])])
			z = float(sp[1])
		if OPEN.y > z + 0.01:
			out.append([side, float(spans[spans.size() - 1][2]), z, OPEN.y])
	return out


## In one of its bays' hollows (its own space)?
func in_void(l: Vector3) -> bool:
	var oy := open_y()
	if l.y < oy.x or l.y > oy.y:
		return false
	for v: Array in get_meta("voids", []):
		if signf(l.x) == float(v[0]) and absf(l.x) > float(v[1]) and l.z >= float(v[2]) and l.z <= float(v[3]):
			return true
	return false


## The push (its own space) that gets a ball at `l` (radius `r`) out of its hull - its bays' hollows open.
func hull_push(l: Vector3, r: float) -> Vector3:
	if absf(l.z) > HALF_L + r:
		return Vector3.ZERO
	var ab := prof(clampf(l.z, -HALF_L, HALF_L))
	if absf(l.x) > ab.x + r or absf(l.y) > ab.y + r or in_void(l):
		return Vector3.ZERO
	var F := pow(absf(l.x) / ab.x, SE) + pow(absf(l.y) / ab.y, SE)
	if F < 1e-6:
		return Vector3(ab.x + r, 0, 0)
	var q := Vector2(l.x, l.y) * pow(F, -1.0 / SE)   # (out along the line from its axis to the skin)
	var n := normal_at(q, ab)
	var d := (Vector2(l.x, l.y) - q).dot(n)
	if d >= r:
		return Vector3.ZERO
	var p2 := n * (r - d)
	return Vector3(p2.x, p2.y, 0)


func push_out(p: Vector3, r: float) -> Vector3:
	var total := super.push_out(p, r)
	return total + global_basis * hull_push(to_local(p + total), r)


func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var best := super.cam_hit(o, dir, limit)
	var lo := to_local(o)
	var ld := global_basis.inverse() * dir
	var t := 0.0
	while t < minf(limit, best):
		if hull_push(lo + ld * t, 0.01) != Vector3.ZERO:
			return t
		t += 3.0
	return best


# --- Its hull's skin (on a worker) ---------------------------------------------------------------------------------

## Its skin's mesh arrays: rings of its section along it, the bays' openings left out, its paint and lights by zone.
static func skin(emp: String) -> Array:
	var m := EmpireKit.Mesher.new()
	var oy := open_y()
	# (rings: every 40 m, and at the edges of its openings, its prow's lit rings, its paint)
	var zs: Array = []
	var z := -HALF_L
	while z < HALF_L:
		zs.append(z)
		z += 40.0
	zs.append(HALF_L)
	for e: float in [OPEN.x, OPEN.y]:
		zs.append(e)
	for r: float in _rings():
		zs.append(r)
		zs.append(r + 5.0)
		zs.append(r + 34.0)
	zs.sort()
	var zu: Array = []
	for v: float in zs:
		if zu.is_empty() or v - float(zu[zu.size() - 1]) > 0.5:
			zu.append(v)
	# (round it: and at the openings' top and bottom, its windows' rows - both flanks)
	var ts: Array = []
	var n := 128
	for i in n:
		ts.append(-PI * 0.5 + TAU * i / n)
	for y: float in [oy.x, oy.y] + _window_rows():
		var a := angle_at(y, B)
		ts.append(a)
		ts.append(PI - a)
	for y: float in _window_rows():
		var a := angle_at(y + 4.0, B)
		ts.append(a)
		ts.append(PI - a)
	for i in ts.size():
		ts[i] = fposmod(float(ts[i]) + PI * 0.5, TAU) - PI * 0.5
	ts.sort()
	var tu: Array = []
	for v: float in ts:
		if tu.is_empty() or v - float(tu[tu.size() - 1]) > 0.0005:
			tu.append(v)
	tu.append(float(tu[0]) + TAU)
	var nz := zu.size()
	var nt := tu.size()
	var pts: Array = []
	var nrm: Array = []
	for i in nz:
		var zz: float = zu[i]
		var ab := prof(zz)
		var dz := 4.0
		var ab0 := prof(zz - dz)
		var ab1 := prof(zz + dz)
		var row: Array = []
		var nrow: Array = []
		for j in nt:
			var t: float = tu[j]
			var q := sect(t, ab)
			row.append(Vector3(q.x, q.y, zz))
			var q0 := sect(t, ab0)
			var q1 := sect(t, ab1)
			var tz := Vector3(q1.x - q0.x, q1.y - q0.y, dz * 2.0)
			var qa := sect(t - 0.002, ab)
			var qb := sect(t + 0.002, ab)
			var tt := Vector3(qb.x - qa.x, qb.y - qa.y, 0.0)
			var nn := tt.cross(tz).normalized()
			if nn.dot(Vector3(q.x, q.y, 0)) < 0.0:
				nn = -nn
			if ab.x < 1.0:
				nn = Vector3(0, 0, -1)
			nrow.append(nn)
		pts.append(row)
		nrm.append(nrow)
	for i in nz - 1:
		var zm := (float(zu[i]) + float(zu[i + 1])) * 0.5
		for j in nt - 1:
			var tm := (float(tu[j]) + float(tu[j + 1])) * 0.5
			var ym := sect(tm, prof(zm)).y
			var star := cos(tm) > 0.0
			if zm > OPEN.x and zm < OPEN.y and absf(cos(tm)) > 0.05:
				var sy := sect(tm, Vector2(A, B)).y
				if sy > oy.x and sy < oy.y:
					continue   # (its bays' openings)
			var zone := _zone(zm, ym / prof(zm).y, star, i)
			m.quad_n(pts[i][j], pts[i][j + 1], pts[i + 1][j + 1], pts[i + 1][j], nrm[i][j], nrm[i][j + 1], nrm[i + 1][j + 1], nrm[i + 1][j], zone)
	_sweeps(m)
	# Its ends: the prow's tip closed to a point, the stern's face (its engines on it) a dark disc.
	var tip := Vector3(0, 0, -HALF_L - 40.0)
	var back := Vector3(0, 0, HALF_L)
	for j in nt - 1:
		m.tri(tip, pts[0][j], pts[0][j + 1], EmpireKit.ACCENT, Vector3(0, 0, -HALF_L + 10.0))
		m.tri(back, pts[nz - 1][j], pts[nz - 1][j + 1], EmpireKit.IRON, Vector3(0, 0, HALF_L - 10.0))
	return [m.arrays()]


## The red bands along its flanks: low along the prow and curving up to the emblem by its bays; aft, down and away - each a
## ribbon laid on the skin, tapering to its far end, gold along its edges. [[z, height (a share of the section's), half its width]...]
const SWEEPS := [[[-2330.0, -0.24, 0.02], [-2100.0, -0.27, 0.10], [-1700.0, -0.29, 0.14], [-1350.0, -0.24, 0.16], [-1130.0, -0.04, 0.17], [-980.0, 0.24, 0.15], [-900.0, 0.44, 0.10]],
	[[660.0, 0.48, 0.09], [820.0, 0.28, 0.12], [1050.0, 0.0, 0.13], [1350.0, -0.24, 0.12], [1750.0, -0.36, 0.09], [2120.0, -0.38, 0.015]]]

static func _sweeps(m: EmpireKit.Mesher) -> void:
	var on := func(z: float, yn: float, sx: float, lift: float) -> Array:
		var ab := prof(z)
		var a := angle_at(yn * ab.y, ab.y)
		var q := sect(a, ab)
		var n := normal_at(q, ab)
		var p := Vector3(q.x * sx, q.y, z)
		var nn := Vector3(n.x * sx, n.y, 0.0).normalized()
		return [p + nn * lift, nn]
	for sw: Array in SWEEPS:
		var path: Array = []
		for i in sw.size() - 1:
			var a: Array = sw[maxi(i - 1, 0)]
			var b: Array = sw[i]
			var c: Array = sw[i + 1]
			var d: Array = sw[mini(i + 2, sw.size() - 1)]
			for k in 5:
				var t := k / 5.0
				path.append([lerpf(b[0], c[0], t), cubic_interpolate(b[1], c[1], a[1], d[1], t), maxf(cubic_interpolate(b[2], c[2], a[2], d[2], t), 0.012)])
		path.append(sw[-1])
		for sx: float in [-1.0, 1.0]:
			for band: Array in [[-1.0, 1.0, 3, 2.0, EmpireKit.ACCENT], [1.0, 1.12, 1, 2.6, EmpireKit.GOLD], [-1.12, -1.0, 1, 2.6, EmpireKit.GOLD]]:
				var rows: Array = []
				for q: Array in path:
					var row: Array = []
					for j in int(band[2]) + 1:
						row.append(on.call(q[0], float(q[1]) + float(q[2]) * lerpf(band[0], band[1], float(j) / int(band[2])), sx, band[3]))
					rows.append(row)
				for i in rows.size() - 1:
					for j in int(band[2]):
						var a: Array = rows[i][j]
						var b: Array = rows[i][j + 1]
						var c: Array = rows[i + 1][j + 1]
						var d: Array = rows[i + 1][j]
						m.quad_n(a[0], b[0], c[0], d[0], a[1], b[1], c[1], d[1], band[4])


## Its prow's lit rings (each 5 m of light, 29 m of paint aft of it) and the stern's.
static func _rings() -> Array:
	return [-2380.0, -2220.0, -2040.0, -1840.0, -1600.0, 2160.0, 2300.0]


## Its windows' rows (heights in the full section): two along its upper flanks, one low.
static func _window_rows() -> Array:
	return [238.0, 266.0, -250.0]


## A patch of its skin's look: its paint - red bands sweeping along its prow and up its flanks, rings round it -
## its lights (the prow's rings, its windows), the rest its stone.
static func _zone(z: float, yn: float, _star: bool, i: int) -> int:
	for r: float in _rings():
		if z > r and z < r + 5.0:
			return EmpireKit.LAMP
		if z > r + 5.0 and z < r + 34.0:
			return EmpireKit.ACCENT
	if absf(z) < HALF_L - 300.0:
		for y: float in _window_rows():
			var w := y / B
			if yn * prof(z).y / B > w and yn * prof(z).y / B < w + 4.0 / B and absf(yn) < 0.97:
				return EmpireKit.LAMP if i % 3 != 2 else EmpireKit.MAIN
	return EmpireKit.MAIN


# --- Its layout (CosmosStation's parts: what's solid besides the hull, and the bays) -------------------------------

func _layout(rng: RandomNumberGenerator, emp: String) -> Array:
	var S: Dictionary = STYLES.get(emp, STYLES[""])
	var seg := int(S["seg"])
	_ring_id = "hub"
	_mats["engine"] = _mat(Color(0.45, 0.75, 1.0), 0.0, 0.4, Color(0.45, 0.75, 1.0) * 5.0)
	_bays_inside()
	_emblems()
	_bridge(seg)
	_towers(rng, seg)
	_city_block()
	_fins()
	_stern(seg)
	_marks(S, seg)
	return [0.0, DECK_Y]


## (CosmosStation lays its platforms out on arms from its ring: a megaship's are in its bays - built here instead.)
func _ring_platforms(_r_out: float, _y: float) -> void:
	var pad_id := 1
	var small := PAD_SMALL
	var large := PAD_LARGE
	var gap := 20.0
	for i in PLATFORMS.size():
		var pl: Array = PLATFORMS[i]
		var sx := float(pl[0])
		var big := bool(pl[2])
		var a := 0.0 if sx > 0.0 else PI
		var dir := _out(a)
		var ps := plat_size(big)
		var pd := ps.x
		var pw := ps.y
		var centre := Vector3(sx * (x_out() - PORT_ROOMS - 2.0 - pd * 0.5), DECK_Y, float(pl[1]))
		var side := dir.cross(Vector3.UP)
		var pid := "platforms#%d" % i
		_part(pid, "hub", centre - dir * pd * 0.5, dir, Vector3.UP)
		var n := 1 if big else 3
		var holes: Array = []
		for j in n:
			holes.append([(j - (n - 1) * 0.5) * (small + gap), large if big else small])
		_platform(centre, -a, pd, pw, holes)
		var rec := {"centre": centre, "yaw": -a, "pd": pd, "pw": pw, "big": big, "pads": [], "holes": holes}
		var over := 12.4 + BAY_H * 0.55   # (the height its ships come in at, over the pads)
		for h in holes:
			var at := centre + side * float(h[0]) + Vector3(0, 12.4, 0)
			_pad(pad_id, at, h[1], -a, (pd - float(h[1])) * 0.5)
			var p: Dictionary = pads[pads.size() - 1]
			p["platform"] = platforms.size()
			p["along"] = float(h[0])
			p["gate"] = Vector3(sx * (A + 420.0), DECK_Y + over, at.z)   # (outside its bay's opening, level with the way in)
			p["inside"] = Vector3(at.x, DECK_Y + over, at.z)            # (over the pad, in the bay)
			p["clear"] = over - 12.4                                     # (up off it before it heads out)
			rec["pads"].append(pad_id)
			pad_id += 1
		platforms.append(rec)
		# (its deck out to the hull's opening, over the port's rooms)
		_piece(_pb(Vector3(PORT_ROOMS + 2.0, 24.0, pw + 6.0)), "dark", centre + dir * (pd * 0.5 + (PORT_ROOMS + 2.0) * 0.5))
		var lamp := OmniLight3D.new()
		lamp.light_color = (EmpireKit.look(_emp)["lamp"] as Color).lerp(Color(1.0, 0.92, 0.8), 0.6)
		lamp.light_energy = 3.0
		lamp.omni_range = pw * 1.2
		lamp.omni_attenuation = 0.6
		lamp.shadow_enabled = false
		lamp.position = centre + Vector3(0, BAY_H * 0.62, 0)
		add_child(lamp)
		_at("hub")


## The bays' hollows walled inside its hull: a back wall, a ceiling and a floor to each span of an opening, steps
## between spans of different depths, its ends; its opening's frame - a sill, a lintel, the jambs - lit along its edges.
func _bays_inside() -> void:
	var oy := open_y()
	var y0 := oy.x
	var y1 := oy.y
	var vs: Array = voids()
	for v: Array in vs:
		var sx := float(v[0])
		var deep := float(v[1])
		var z0 := float(v[2])
		var z1 := float(v[3])
		var L := z1 - z0
		var zc := (z0 + z1) * 0.5
		_piece(_pb(Vector3(8.0, y1 - y0 + 12.0, L)), "dark", Vector3(sx * (deep - 4.0), (y0 + y1) * 0.5, zc))
		var xt := skin_x(y1) + 3.0
		_piece(_pb(Vector3(xt - deep + 8.0, 8.0, L)), "hull", Vector3(sx * (deep - 8.0 + xt) * 0.5, y1 + 4.0, zc))
		var xb := skin_x(y0) + 3.0
		_piece(_pb(Vector3(xb - deep + 8.0, 8.0, L)), "dark", Vector3(sx * (deep - 8.0 + xb) * 0.5, y0 - 4.0, zc))
		var plat := false
		for p: Array in PLATFORMS:
			if float(p[0]) == sx and absf(float(p[1]) - zc) < 1.0:
				plat = true
		if not plat:   # (between platforms: a deck level with theirs, out to the opening)
			_piece(_pb(Vector3(x_out() - deep, 24.0, L)), "dark", Vector3(sx * (deep + x_out()) * 0.5, DECK_Y, zc))
		# (lights down its ceiling)
		for k in 3:
			var x := lerpf(deep + 20.0, xt - 30.0, (k + 0.5) / 3.0)
			_piece(_pb(Vector3(4.0, 1.2, L - 10.0)), "lights", Vector3(sx * x, y1 - 0.6, zc))
	# (steps between spans of different depths, and the ends: walls in bands that keep inside its skin)
	var bands := 6
	for side: float in [1.0, -1.0]:
		var mine: Array = vs.filter(func(v): return float(v[0]) == side)
		for i in mine.size() + 1:
			var zb: float = OPEN.x if i == 0 else float(mine[i - 1][3])
			var d0: float = INF if i == 0 else float(mine[i - 1][1])
			var d1: float = INF if i == mine.size() else float(mine[i][1])
			var deep := minf(d0, d1)
			var to := maxf(d0, d1)
			for b in bands:
				var ya := lerpf(y0, y1, float(b) / bands)
				var yb := lerpf(y0, y1, float(b + 1) / bands)
				var xo := minf(to, minf(skin_x(ya), skin_x(yb)) - 1.0)
				if xo - deep < 1.0:
					continue
				_piece(_pb(Vector3(xo - deep + 8.0, yb - ya, 8.0)), "hull", Vector3(side * (deep - 8.0 + xo) * 0.5, (ya + yb) * 0.5, zb))
		# (the opening's frame: lintel and sill along it, lit; its jambs at its ends)
		var L := OPEN.y - OPEN.x
		var zc := (OPEN.x + OPEN.y) * 0.5
		var xt := skin_x(y1)
		var xb := skin_x(y0)
		_piece(_pb(Vector3(34.0, 14.0, L + 30.0)), "trim", Vector3(side * (xt - 12.0), y1 + 7.0, zc))
		_piece(_pb(Vector3(34.0, 14.0, L + 30.0)), "trim", Vector3(side * (xb - 12.0), y0 - 7.0, zc))
		_piece(_pb(Vector3(2.0, 2.4, L)), "lights", Vector3(side * (xt + 5.5), y1 + 1.0, zc))
		_piece(_pb(Vector3(2.0, 2.4, L)), "lights", Vector3(side * (xb + 5.5), y0 - 1.0, zc))
		for ze: float in [OPEN.x, OPEN.y]:
			for b in bands:
				var ya := lerpf(y0, y1, float(b) / bands)
				var yb := lerpf(y0, y1, float(b + 1) / bands)
				var xs := minf(skin_x(ya), skin_x(yb))
				_piece(_pb(Vector3(28.0, yb - ya + 0.5, 18.0)), "trim", Vector3(side * (xs - 10.0), (ya + yb) * 0.5, ze + signf(ze - zc) * 9.0))
				_piece(_pb(Vector3(2.0, yb - ya + 0.5, 2.4)), "lights", Vector3(side * (xs + 4.5), (ya + yb) * 0.5, ze - signf(ze - zc) * 1.0))


## Its emblems on its flanks (where the red bands sweep up to them), and on its back.
func _emblems() -> void:
	for sx: float in [1.0, -1.0]:
		for e: Array in [[-960.0, 150.0, 78.0], [700.0, 170.0, 62.0]]:
			var z: float = e[0]
			var y: float = e[1]
			var ab := prof(z)
			var q := sect(angle_at(y, ab.y) if sx > 0.0 else PI - angle_at(y, ab.y), ab)
			var nn := normal_at(q, ab)
			_emblem_on(Vector3(q.x, q.y, z) + Vector3(nn.x, nn.y, 0) * 1.5, Vector3(nn.x, nn.y, 0), Vector3.UP, float(e[2]), 48)
	_roundel(Vector3(0, B + 1.0, -1500.0), 60.0)


## Forward on its back: the bridge - a tower with lit rows round it, a mast and its beacon.
func _bridge(_seg: int) -> void:
	var y := prof(-1000.0).y - 10.0
	var z := -1000.0
	_soft(_piece(_pb(Vector3(150.0, 62.0, 210.0)), "hull", Vector3(0, y + 31.0, z)), {"oval": 2.3, "belly": 0.03})   # (an island: long and round, stepping in to its glazed top)
	_soft(_piece(_pb(Vector3(153.0, 5.0, 213.0)), "lights", Vector3(0, y + 44.0, z)), {"oval": 2.3})
	_soft(_piece(_pb(Vector3(153.0, 5.0, 213.0)), "lights", Vector3(0, y + 24.0, z)), {"oval": 2.3})
	_soft(_piece(_pb(Vector3(118.0, 34.0, 160.0)), "paint", Vector3(0, y + 78.0, z + 8.0)), {"oval": 2.2, "belly": 0.05})
	_soft(_piece(_pb(Vector3(128.0, 6.0, 170.0)), "trim", Vector3(0, y + 96.0, z + 8.0)), {"oval": 2.2})
	_soft(_piece(_pb(Vector3(92.0, 13.0, 120.0)), "lights", Vector3(0, y + 104.0, z + 4.0)), {"oval": 2.2})
	_soft(_piece(_pb(Vector3(108.0, 26.0, 142.0)), "hull", Vector3(0, y + 122.0, z + 6.0)), {"oval": 2.2, "vault": true})
	_piece(_pc(2.4, 5.0, 120.0, 6), "steel", Vector3(0, y + 184.0, z + 8.0))
	_piece(_ps(4.5), "glow", Vector3(0, y + 248.0, z + 8.0)).name = "Beacon"


## A cylinder from `a` to `b` (radii `ra` at a, `rb` at b): a solid piece along any line.
func _rod(a: Vector3, b: Vector3, ra: float, rb: float, look: String, sides := 12) -> Part:
	var d := b - a
	var p := _piece(_pc(rb, ra, d.length(), sides), look, (a + b) * 0.5)
	var dir := d.normalized()
	var x := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	p.basis = Basis(x, dir, x.cross(dir))
	return p


## Along its back: its city's towers - two clusters of tall round spires (paint and lit bands up them) and an arch
## over them, the length of the ship.
func _towers(rng: RandomNumberGenerator, _seg: int) -> void:
	var y := B - 8.0
	for cl: Array in [[-430.0, [[-46.0, 0.0, 330.0], [36.0, -34.0, 260.0], [4.0, 52.0, 215.0]]],
			[130.0, [[-40.0, 0.0, 430.0], [46.0, 22.0, 340.0], [6.0, -50.0, 285.0], [-10.0, 60.0, 230.0]]]]:
		var zc: float = cl[0]
		for s: Array in cl[1]:
			var at := Vector3(float(s[0]), y, zc + float(s[1]))
			var h := float(s[2]) * rng.randf_range(0.94, 1.06)
			var r := h * 0.085
			_soft(_rod(at, at + Vector3(0, h, 0), r, r * 0.12, "hull", 16), {"drum": 0.0})
			for f: Array in [[0.18, 0.3, "paint"], [0.5, 0.56, "paint"]]:
				var ra := lerpf(r, r * 0.12, float(f[0])) * 1.05
				var rb := lerpf(r, r * 0.12, float(f[1])) * 1.05
				_soft(_rod(at + Vector3(0, h * float(f[0]), 0), at + Vector3(0, h * float(f[1]), 0), ra, rb, f[2], 16), {"drum": 0.03})
			for f: float in [0.36, 0.42, 0.66]:
				var rl := lerpf(r, r * 0.12, f) * 1.07
				_soft(_rod(at + Vector3(0, h * f, 0), at + Vector3(0, h * f + 3.0, 0), rl, rl, "lights", 16), {"drum": 0.0})
	# (the arch: a half ring along it over the towers)
	var c := Vector3(0, y, -150.0)
	var R := 360.0
	var n := 20
	for k in n:
		var a0 := PI * k / n
		var a1 := PI * (k + 1) / n
		var p0 := c + Vector3(0, sin(a0), cos(a0)) * R
		var p1 := c + Vector3(0, sin(a1), cos(a1)) * R
		var mid := (p0 + p1) * 0.5
		var along := (p1 - p0).normalized()
		var outv := (mid - c).normalized()
		var l := p0.distance_to(p1) + 2.0
		for e: Array in [[Vector3(l, 34.0, 46.0), 0.0, "hull", "arch", 2.6], [Vector3(l, 7.0, 30.0), 17.0, "trim", "arch_crest", 2.0], [Vector3(l, 4.0, 4.0), -17.0, "lights", "arch_lit", 2.0]]:
			var piece := _soft(_piece(_pb(e[0]), e[2], mid + outv * float(e[1])), {"run": e[3], "sq": e[4], "round": 0.0, "seg": 12})
			piece.basis = Basis(along, outv, along.cross(outv).normalized())


## The city's block on its back, aft: its floor, its roof, its walls above and at its ends - its sides open from its
## floor to WINDOW_H (the city's glass there: its lounges' windows). Inside: mega_city.gd's mesh, its people.
func _city_block() -> void:
	var c := CITY_AT
	var W := CITY_W + 4.0
	var L := CITY_L + 4.0
	_soft(_piece(_pb(Vector3(W * 2.0 + 52.0, 14.0, L * 2.0 + 52.0)), "paint", c - Vector3(0, 7.2, 0)), {"oval": 6.0})
	_piece(_pb(Vector3(W * 2.0 + 4.0, 6.0, L * 2.0 + 4.0)), "hull", c + Vector3(0, CITY_H + 3.0, 0))
	_soft(_piece(_pb(Vector3(W * 2.0 + 14.0, 4.0, L * 2.0 + 14.0)), "trim", c + Vector3(0, CITY_H + 6.0, 0)), {"oval": 7.0})
	_soft(_piece(_pb(Vector3(W * 2.0 + 4.0, 34.0, L * 2.0 + 4.0)), "hull", c + Vector3(0, CITY_H + 24.0, 0)), {"oval": 3.6, "vault": true})   # (its roof: a shell over the block)
	for k in 5:   # (ribs over it, lit between)
		var rz := (k - 2) * L * 0.36
		_soft(_piece(_pb(Vector3(W * 2.0 - 4.0 - absf(k - 2) * 6.0, 36.0 - absf(k - 2) * 4.0, 5.0)), "paint", c + Vector3(0, CITY_H + 24.6 - absf(k - 2) * 1.6, rz)), {"oval": 2.6, "vault": true})
	for sx: float in [-1.0, 1.0]:
		var hh := CITY_H - WINDOW_H
		_piece(_pb(Vector3(4.0, hh, L * 2.0)), "hull", c + Vector3(sx * (CITY_W + 2.0), WINDOW_H + hh * 0.5, 0))
		_piece(_pb(Vector3(4.6, 1.0, L * 2.0)), "trim", c + Vector3(sx * (CITY_W + 2.0), WINDOW_H + 0.5, 0))
		_piece(_pb(Vector3(W * 2.0, CITY_H, 4.0)), "hull", c + Vector3(0, CITY_H * 0.5, sx * (CITY_L + 2.0)))
		for k in 14:   # (the windows' frames: a mullion every 20 m)
			var z := -CITY_L + CITY_L * 2.0 * k / 13.0
			_piece(_pb(Vector3(3.0, WINDOW_H, 1.2)), "steel", c + Vector3(sx * (CITY_W + 1.4), WINDOW_H * 0.5, z))
	_roundel(c + Vector3(0, CITY_H + 43.5, 0), 22.0)


## Under it: blade fins hanging from its keel, swept back, their edges lit.
func _fins() -> void:
	for f: Array in [[-380.0, 250.0, 0.0], [150.0, 300.0, 0.0], [620.0, 210.0, 0.0], [150.0, 190.0, 0.55], [150.0, 190.0, -0.55]]:
		var z: float = f[0]
		var h: float = f[1]
		var roll: float = f[2]
		var top := Vector3(0, -B + 20.0, z)
		var bl := Basis(Vector3.BACK, roll)
		var down := bl * Vector3.DOWN
		var fin := _soft(_piece(_pb(Vector3(24.0, h, 260.0)), "dark", top + down * h * 0.5), {"fin": 0.85, "taper": 0.34, "edge": EmpireKit.LAMP})
		fin.basis = bl
		_soft(_piece(_pb(Vector3(20.0, 20.0, 120.0)), "paint", top + down * (h - 2.0) + Vector3(0, 0, h * 0.82)), {"pill": 2.2, "ends": 0.4}).basis = bl


## Astern: its engines on its stern's face - two rows of three, blue in their throats - and fins round them.
func _stern(seg: int) -> void:
	var ab := prof(HALF_L)
	for row in 2:
		for col in 3:
			var at := Vector3((col - 1) * ab.x * 0.58, (row - 0.5) * ab.y * 0.8, HALF_L - 6.0)
			_soft(_rod(at, at + Vector3(0, 0, 74.0), 58.0, 72.0, "steel", maxi(seg, 24)), {"drum": 0.12})
			_soft(_rod(at + Vector3(0, 0, 22.0), at + Vector3(0, 0, 34.0), 74.0, 76.0, "trim", 24), {"drum": 0.02})
			var glow := _rod(at + Vector3(0, 0, 73.0), at + Vector3(0, 0, 75.5), 58.0, 60.0, "engine", maxi(seg, 16))
			glow.name = "Engine"
	for sx: float in [-1.0, 1.0]:
		for up: float in [-1.0, 1.0]:   # (four, spread out from its quarters, swept back)
			var out := Vector3(sx * 0.86, up * 0.5, 0).normalized()
			var foot := Vector3(sx * ab.x * 0.72, up * ab.y * 0.5, HALF_L - 210.0)
			var f := _soft(_piece(_pb(Vector3(22.0, 250.0, 300.0)), "paint", foot + out * 125.0), {"fin": -0.6, "taper": 0.36, "edge": EmpireKit.GOLD})
			f.basis = Basis(out.cross(Vector3.BACK).normalized(), out, Vector3.BACK).orthonormalized()


## Its empire's marks: horns and spikes along its back, columns, studs, domes.
func _marks(S: Dictionary, _seg: int) -> void:
	var ridge := func(z: float, x: float) -> Vector3:   # (its back's height at z, x out from its middle)
		var ab := prof(z)
		return Vector3(x, ab.y * pow(maxf(1.0 - pow(minf(absf(x) / ab.x, 1.0), SE), 0.0), 1.0 / SE), z)
	if S.get("spikes", false):   # (rows of spikes along its back, forward and aft)
		for z0: Array in [[-2050.0, -1250.0], [1250.0, 2100.0]]:
			var z := float(z0[0])
			while z < float(z0[1]):
				for sx: float in [-1.0, 1.0]:
					var at: Vector3 = ridge.call(z, sx * prof(z).x * 0.32)
					_spike(at - Vector3(0, 4.0, 0), Vector3(sx * 0.35, 1.0, 0.25).normalized(), 70.0 * prof(z).x / A + 20.0, 9.0, "trim")
				z += 110.0
	if S.get("horns", false):   # (the bull's horns, fore and aft of its towers)
		for e: Array in [[-1150.0, 150.0, 1.0], [1250.0, 120.0, -1.0]]:
			for sx: float in [-1.0, 1.0]:
				var at: Vector3 = ridge.call(float(e[0]), sx * 70.0)
				_spike(at - Vector3(0, 6.0, 0), Vector3(sx * 0.45, 1.0, -0.3 * float(e[2])).normalized(), float(e[1]), 22.0, "paint")
	if S.get("columns", false):
		for sx: float in [-1.0, 1.0]:
			_columns(Vector3(sx * 150.0, B - 30.0, -1950.0 + 600.0), Vector3(0, 0, 70.0), 9, 7.0, 60.0)
	if S.get("studs", false):
		for k in 20:
			for sx: float in [-1.0, 1.0]:
				var z := -1900.0 + k * 200.0
				if z > OPEN.x - 60.0 and z < OPEN.y + 60.0:
					continue
				var y := 60.0
				var x := skin_x(y) if absf(z) < FLAT else sect(angle_at(y, prof(z).y), prof(z)).x
				_rod(Vector3(sx * (x - 4.0), y, z), Vector3(sx * (x + 14.0), y, z), 14.0, 10.0, "trim", 8)
	if S.get("domes", false):   # (domes on its back, fore and aft: drums narrowing to a cap)
		for z: float in [-1500.0, 1500.0]:
			var top: Vector3 = ridge.call(z, 0.0)
			for k in 5:
				var r0 := 120.0 * cos(PI * 0.5 * k / 5.0)
				var r1 := maxf(120.0 * cos(PI * 0.5 * (k + 1) / 5.0), 8.0)
				var h0 := top.y - 10.0 + 120.0 * sin(PI * 0.5 * k / 5.0)
				var h1 := top.y - 10.0 + 120.0 * sin(PI * 0.5 * (k + 1) / 5.0)
				_soft(_rod(Vector3(0, h0, z), Vector3(0, h1, z), r0, r1, "paint" if k % 2 == 0 else "hull", 32), {"dome": "back%d" % int(z)})


## Where its city's floor is in the world (its middle, the ship's turn).
func city_transform() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, CITY_AT)
