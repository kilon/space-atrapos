extends Node3D
## A megaship's city (the decks in the glass-sided block on its back - megaship.gd's CITY_AT): down its middle the
## promenade, 17 m high - trees in planters, benches, a fountain, lamps along its roof; either side of it a row of
## rooms - the living quarters (beds, tables) to port, the shops, the cantina, the baths and the gardens to
## starboard - and past them, through passages, the lounges: the length of the ship along floor-to-ceiling windows
## (the world under it, a gas giant's clouds, the stars), their sofas facing out. Its people - many - stroll the
## promenade and the lounges, sit at the windows, stand in their rooms and shops. A lift at the promenade's forward
## end takes you down to the ports (mega_fleet.gd: from the concourse's end, the lift there). You walk it on foot
## (CosmosWalker's deck: floor_y / ceiling_y / confine / cam_hit, as CosmosHangar's). Its mesh made on a worker
## (EmpireKit's Mesher: one mesh in the empire's inside look, the glass another). A script of its own, no class
## name: loaded by path.

const W := 64.0                 # m: half its width (the windows)
const L := 130.0                # m: half its length
const PW := 12.0                # m: half the promenade's width
const QX := 26.0                # m out from the middle: the rooms' back wall (the lounges' inner one)
const H_P := 17.0               # m: the promenade's roof
const H_L := 9.0                # ... the lounges' ceiling (their windows under it)
const H_R := 4.6                # ... the rooms'
const PASS := [-78.0, -26.0, 26.0, 78.0]   # the passages from the promenade to the lounges (z), each 8 m wide
const SEGS := [[-126.0, -82.0], [-74.0, -30.0], [-22.0, 22.0], [30.0, 74.0], [82.0, 126.0]]   # the rows' rooms between them
const ROOMS_A_SEG := 4
const LIFT := Vector3(0, 0, -L + 2.0)      # the lift's cabin (its floor's middle)
const ARRIVE := Vector3(0, 0, -L + 6.5)    # where you step out of it
const PEOPLE := 46
const NEAR := 420.0             # m: its people made and moving within this of you
const STARBOARD := ["cantina", "shop", "garden", "baths"]

var emp := ""
var built := false
var _walk: Array = []           # [x0, z0, x1, z1, ceiling]
var _blocks: Array = []         # [x0, z0, x1, z1]
var _boxes: Array = []          # the camera's solids [centre, half size]
var seats: Array = []           # {at, yaw, who}
var stands: Array = []          # [at, yaw]: in the rooms and shops
var _lamps: Array = []          # [at, colour]
var _lights: Array = []
var people: Array = []          # {node, anim, walk, stand, path, wait, area, sit}
var _task := -1
var _out: Array = []
var _spawned := 0
var _near_t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(empire: String, seed: int) -> void:
	emp = empire if EmpireKit.LOOKS.has(empire) else ""
	name = "City"
	set_meta("city", true)
	add_to_group("cam_solid")
	set_meta("cam_reach", L + W)
	_rng.seed = seed
	var P := plan(seed)
	_walk = P["walk"]
	_blocks = P["blocks"]
	_boxes = P["boxes"]
	seats = P["seats"]
	stands = P["stands"]
	_lamps = P["lamps"]
	var out := _out
	_task = WorkerThreadPool.add_task(func(): out.append(build(seed)))


func _exit_tree() -> void:
	if _task >= 0:
		Jobs.adopt(_task)   # (let go, not waited for: build() is static, it appends only to its captured `out`)
		_task = -1


## Where it can be walked, what's in the way, where its people sit and stand - the layout (no mesh).
static func plan(seed: int) -> Dictionary:
	var walk: Array = []
	var blocks: Array = []
	var boxes: Array = []
	var seats_: Array = []
	var stands_: Array = []
	var lamps: Array = []
	walk.append([-PW, -L + 0.5, PW, L - 0.5, H_P])          # the promenade
	for sx: float in [-1.0, 1.0]:
		walk.append([minf(sx * QX, sx * W), -L + 0.5, maxf(sx * QX, sx * W), L - 0.5, H_L])   # a lounge
		for pz: float in PASS:
			walk.append([minf(sx * (PW - 1.0), sx * (QX + 1.0)), pz - 3.6, maxf(sx * (PW - 1.0), sx * (QX + 1.0)), pz + 3.6, H_R])
		for s: Array in SEGS:
			var n := ROOMS_A_SEG
			var len := (float(s[1]) - float(s[0])) / n
			for k in n:
				var z0 := float(s[0]) + len * k
				var z1 := z0 + len
				var zc := (z0 + z1) * 0.5
				var x0 := minf(sx * (PW + 0.3), sx * (QX - 0.3))
				var x1 := maxf(sx * (PW + 0.3), sx * (QX - 0.3))
				walk.append([x0, z0 + 0.3, x1, z1 - 0.3, H_R])
				lamps.append([Vector3(sx * (PW + QX) * 0.5, H_R - 0.8, zc), Color(1.0, 0.84, 0.62) if sx < 0.0 else Color(0.95, 0.95, 1.0), 9.0])
				var dw := 1.1 if sx < 0.0 else 2.6   # (the quarters' doors; the shops' wide fronts)
				walk.append([minf(sx * (PW - 1.2), sx * (PW + 1.0)), zc - dw, maxf(sx * (PW - 1.2), sx * (PW + 1.0)), zc + dw, H_R])
				if sx < 0.0:   # (a home: its bed, its table)
					var bx := -QX + 1.4
					blocks.append([bx - 1.2, z0 + 0.6, bx + 1.2, z0 + 2.9])
					blocks.append([-PW - 4.6, z1 - 2.2, -PW - 3.2, z1 - 0.8])
					stands_.append([Vector3(-QX + 6.0, 0, zc + 1.0), PI * 0.5])
				else:
					match STARBOARD[(k + int(float(s[0]))) % STARBOARD.size()]:
						"shop", "cantina":
							blocks.append([QX - 4.2, z0 + 1.0, QX - 3.0, z1 - 1.0])   # (its counter)
							stands_.append([Vector3(QX - 1.8, 0, zc), -PI * 0.5])
						"garden":
							blocks.append([PW + 4.0, z0 + 1.6, QX - 3.0, z1 - 1.6])
						"baths":
							blocks.append([PW + 4.5, z0 + 1.2, QX - 2.0, z1 - 1.2])
		# (the lounge's sofas facing the windows: two seats each; plants between)
		var z := -L + 8.0
		var i := 0
		while z < L - 8.0:
			var sxw := sx * (W - 4.5)
			blocks.append([sxw - 0.6, z - 1.7, sxw + 0.6, z + 1.7])
			for o: float in [-0.75, 0.75]:
				seats_.append({"at": Vector3(sxw, 0, z + o), "yaw": -PI * 0.5 * sx, "who": null})
			if i % 3 == 1:
				var px := sx * (QX + 3.0)
				blocks.append([px - 0.9, z - 0.9, px + 0.9, z + 0.9])
			z += 9.0
			i += 1
		boxes.append([Vector3(sx * (W + 0.2), H_L * 0.5, 0), Vector3(0.2, H_L * 0.5, L)])   # (the glass)
		boxes.append([Vector3(sx * (QX + W) * 0.5, H_L + 0.2, 0), Vector3((W - QX) * 0.5, 0.2, L)])   # (the lounge's ceiling)
		boxes.append([Vector3(sx * (PW + QX) * 0.5, H_R + 0.15, 0), Vector3((QX - PW) * 0.5, 0.15, L)])   # (the rooms')
		boxes.append([Vector3(sx * (PW + 0.15), H_R + (H_P - H_R) * 0.5, 0), Vector3(0.15, (H_P - H_R) * 0.5, L)])   # (the facade over them)
		for pz in [-L, L]:
			boxes.append([Vector3(0, H_P * 0.5, pz + sx * 0.0), Vector3(W, H_P * 0.5, 0.2)])
		for k in 9:
			lamps.append([Vector3(sx * (QX + W) * 0.5, H_L - 2.8, -L + 14.0 + k * 29.0), Color(1.0, 0.86, 0.66), 22.0])
	boxes.append([Vector3(0, H_P + 0.2, 0), Vector3(W, 0.2, L)])   # (the roof)
	# The promenade: planters with trees, benches between, the fountain in its middle, the lift's cabin forward.
	var pz0 := -L + 20.0
	while pz0 < L - 10.0:
		if absf(pz0) > 10.0:
			for sx: float in [-1.0, 1.0]:
				blocks.append([sx * 7.0 - 1.3, pz0 - 1.3, sx * 7.0 + 1.3, pz0 + 1.3])
				blocks.append([sx * 9.6 - 0.45, pz0 + 6.0 - 1.6, sx * 9.6 + 0.45, pz0 + 6.0 + 1.6])
				seats_.append({"at": Vector3(sx * 9.6, 0, pz0 + 6.0), "yaw": PI * 0.5 * sx, "who": null})
		pz0 += 22.0
	blocks.append([-3.2, -3.2, 3.2, 3.2])
	blocks.append([-2.9, -L, -2.3, -L + 4.2])
	blocks.append([2.3, -L, 2.9, -L + 4.2])
	for k in 6:
		lamps.append([Vector3(0, H_P - 5.0, -L + 18.0 + k * 46.0), Color(1.0, 0.92, 0.78), 30.0])
	return {"walk": walk, "blocks": blocks, "boxes": boxes, "seats": seats_, "stands": stands_, "lamps": lamps, "seed": seed}


## (A worker) Its mesh: [the rooms' arrays (EmpireKit's zones), the glass's].
static func build(seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m := EmpireKit.Mesher.new()
	var Z := EmpireKit
	# Floors: the promenade's stone, the lounges' and rooms' wood; the roof; the ends.
	m.boxat(Vector3(PW * 2.0, 0.3, L * 2.0), Vector3(0, -0.15, 0), Z.MAIN)
	for sx: float in [-1.0, 1.0]:
		m.boxat(Vector3(W - PW, 0.3, L * 2.0), Vector3(sx * (W + PW) * 0.5, -0.16, 0), Z.MAIN)
		m.boxat(Vector3(0.3, 0.2, L * 2.0), Vector3(sx * (PW + 0.15), 0.1, 0), Z.GOLD)
	m.boxat(Vector3(W * 2.0, 0.4, L * 2.0), Vector3(0, H_P + 0.2, 0), Z.MAIN)
	for sz: float in [-1.0, 1.0]:
		m.boxat(Vector3(W * 2.0, H_P, 0.4), Vector3(0, H_P * 0.5, sz * (L + 0.2)), Z.MAIN)
		m.boxat(Vector3(W * 2.0, 0.6, 0.5), Vector3(0, 3.2, sz * (L - 0.05)), Z.ACCENT)
	# The promenade's roof lamps: two long strips, ribs across between them.
	for sx: float in [-1.0, 1.0]:
		_lamp(m, Vector3(1.0, 0.2, L * 2.0 - 8.0), Vector3(sx * 5.0, H_P - 0.1, 0), Z.LAMP_OWN)
	var rz := -L + 6.0
	while rz < L:
		m.boxat(Vector3(PW * 2.0, 0.8, 0.6), Vector3(0, H_P - 0.4, rz), Z.STEEL)
		for x: float in [-9.0, -2.0, 2.0, 9.0]:
			_lamp(m, Vector3(2.4, 0.06, 2.4), Vector3(x, H_P - 0.03, rz + 6.5), Z.LAMP_WHITE)
		rz += 13.0
	for sx: float in [-1.0, 1.0]:
		var fx := sx * PW
		# The facade over the rows (the promenade's walls): solid above the rooms, a band of lit windows of the
		# homes over them, the frieze; at the rooms' height the doors and passages (as walk's).
		m.boxat(Vector3(0.3, H_P - H_R, L * 2.0), Vector3(fx + sx * 0.15, H_R + (H_P - H_R) * 0.5, 0), Z.MAIN)
		m.panel(Vector3(fx - sx * 0.02, H_P - 2.4, 0), Vector3(0, 0, L - 6.0), Vector3(0, -0.9, 0), Z.FRIEZE, Vector3(-sx, 0, 0), 2.6)
		var gaps: Array = []
		for pz: float in PASS:
			gaps.append([pz - 4.0, pz + 4.0, H_R])
		for s: Array in SEGS:
			var len := (float(s[1]) - float(s[0])) / ROOMS_A_SEG
			for k in ROOMS_A_SEG:
				var zc := float(s[0]) + len * (k + 0.5)
				var dw := 1.2 if sx < 0.0 else 2.7
				gaps.append([zc - dw, zc + dw, 3.0 if sx < 0.0 else 3.6])
				for row in 2:   # (the homes' lit windows over the rooms: two storeys of them)
					if rng.randf() < 0.75:
						_lamp(m, Vector3(0.12, 1.6, len * 0.5), Vector3(fx - sx * 0.05, H_R + 3.0 + row * 4.4, zc), Z.LAMP_WHITE if (k + row) % 3 else Z.LAMP_OWN)
					else:
						m.boxat(Vector3(0.12, 1.6, len * 0.5), Vector3(fx - sx * 0.05, H_R + 3.0 + row * 4.4, zc), Z.IRON)
					m.boxat(Vector3(0.3, 0.25, len * 0.62), Vector3(fx - sx * 0.12, H_R + 2.1 + row * 4.4, zc), Z.STEEL)
				if sx > 0.0:   # (the shops' signs over their fronts)
					m.boxat(Vector3(0.15, 0.7, 4.4), Vector3(fx - sx * 0.1, 4.0, zc), Z.SCREEN)
		_wall_with_gaps(m, fx + sx * 0.15, gaps, H_R, Z.MAIN)
		# The rooms' back wall (the lounges' inner one), its passages; the rooms' ceilings; their partitions.
		var back: Array = []
		for pz: float in PASS:
			back.append([pz - 4.0, pz + 4.0, H_R])
		_wall_with_gaps(m, sx * QX, back, H_L, Z.MAIN)
		m.boxat(Vector3(QX - PW, 0.3, L * 2.0), Vector3(sx * (PW + QX) * 0.5, H_R + 0.15, 0), Z.MAIN)
		for s: Array in SEGS:
			var len := (float(s[1]) - float(s[0])) / ROOMS_A_SEG
			for k in ROOMS_A_SEG + 1:
				var z := float(s[0]) + len * k
				m.boxat(Vector3(QX - PW, H_R, 0.25), Vector3(sx * (PW + QX) * 0.5, H_R * 0.5, z), Z.MAIN)
			for k in ROOMS_A_SEG:
				var z0 := float(s[0]) + len * k
				var z1 := z0 + len
				var zc := (z0 + z1) * 0.5
				_lamp(m, Vector3(2.4, 0.08, 0.6), Vector3(sx * (PW + QX) * 0.5, H_R - 0.05, zc), Z.LAMP_WHITE)
				if sx < 0.0:   # (a home: its bed, a blanket over it, its table, a stool, a shelf)
					var bx := -QX + 1.4
					m.boxat(Vector3(2.2, 0.5, 2.1), Vector3(bx, 0.25, z0 + 1.75), Z.WOOD)
					m.boxat(Vector3(2.1, 0.18, 1.9), Vector3(bx, 0.58, z0 + 1.75), Z.CLOTH)
					m.boxat(Vector3(0.6, 0.14, 0.5), Vector3(bx - 0.6, 0.72, z0 + 1.75), Z.LEATHER)
					m.boxat(Vector3(1.3, 0.08, 1.3), Vector3(-PW - 3.9, 0.74, z1 - 1.5), Z.WOOD)
					m.boxat(Vector3(0.12, 0.72, 0.12), Vector3(-PW - 3.9, 0.36, z1 - 1.5), Z.STEEL)
					m.boxat(Vector3(0.4, 1.8, 2.4), Vector3(-QX + 0.45, 0.9, zc + 2.0), Z.WOOD)
				else:
					match STARBOARD[(k + int(float(s[0]))) % STARBOARD.size()]:
						"shop":
							m.boxat(Vector3(1.2, 1.05, len - 2.0), Vector3(QX - 3.6, 0.52, zc), Z.WOOD)
							for sh in 3:
								m.boxat(Vector3(0.5, 0.06, len - 1.6), Vector3(QX - 0.4, 0.8 + sh * 0.9, zc), Z.STEEL)
								for c in 4:
									m.boxat(Vector3(0.36, 0.34, 0.36), Vector3(QX - 0.45, 1.0 + sh * 0.9, z0 + 1.5 + c * (len - 3.0) / 3.0), Z.ACCENT if (c + sh) % 2 else Z.ACCENT2)
						"cantina":
							m.boxat(Vector3(1.2, 1.1, len - 2.0), Vector3(QX - 3.6, 0.55, zc), Z.WOOD)
							m.boxat(Vector3(1.4, 0.08, len - 1.8), Vector3(QX - 3.6, 1.12, zc), Z.GOLD)
							for t in 2:
								var tz := z0 + 2.4 + t * (len - 4.8)
								m.cyl(Vector3(PW + 3.5, 0, tz), Vector3(PW + 3.5, 0.75, tz), 0.12, 0.12, Z.STEEL, 8)
								m.cyl(Vector3(PW + 3.5, 0.72, tz), Vector3(PW + 3.5, 0.78, tz), 0.65, 0.65, Z.WOOD, 16)
						"garden":
							m.boxat(Vector3(QX - PW - 7.0, 0.6, len - 3.2), Vector3((PW + 4.0 + QX - 3.0) * 0.5, 0.3, zc), Z.STEEL)
							m.boxat(Vector3(QX - PW - 7.4, 0.12, len - 3.6), Vector3((PW + 4.0 + QX - 3.0) * 0.5, 0.62, zc), Z.LEAVES)
							for t in 3:
								var tz := z0 + 2.2 + t * (len - 4.4) * 0.5
								var tx := (PW + 4.0 + QX - 3.0) * 0.5 + rng.randf_range(-2.0, 2.0)
								_tree(m, Vector3(tx, 0.6, tz), 0.5 + rng.randf() * 0.4)
						"baths":
							var bc := Vector3((PW + 4.5 + QX - 2.0) * 0.5, 0, zc)
							m.boxat(Vector3(QX - PW - 6.5, 0.5, len - 2.4), bc + Vector3(0, 0.25, 0), Z.MAIN)
							m.boxat(Vector3(QX - PW - 7.3, 0.04, len - 3.2), bc + Vector3(0, 0.48, 0), Z.SCREEN)
		# The lounge: its ceiling and its lamps, the windows' frames (the glass: the other mesh), sofas, plants.
		m.boxat(Vector3(W - QX, 0.4, L * 2.0), Vector3(sx * (QX + W) * 0.5, H_L + 0.2, 0), Z.MAIN)
		var cz := -L + 5.0
		while cz < L - 4.0:   # (its ceiling's lamps: a coffered grid of them)
			for frac: float in [0.2, 0.45, 0.7]:
				_lamp(m, Vector3(1.8, 0.06, 1.8), Vector3(sx * (QX + (W - QX) * frac), H_L - 0.03, cz), Z.LAMP_OWN)
			cz += 6.5
		m.boxat(Vector3(0.5, 0.5, L * 2.0), Vector3(sx * (W - 0.25), 0.25, 0), Z.STEEL)
		m.boxat(Vector3(0.6, 0.4, L * 2.0), Vector3(sx * (W - 0.3), H_L - 0.2, 0), Z.STEEL)
		var mz := -L
		while mz <= L + 0.1:
			m.boxat(Vector3(0.4, H_L, 0.3), Vector3(sx * (W - 0.2), H_L * 0.5, mz), Z.STEEL)
			mz += L * 2.0 / 13.0
		var z := -L + 8.0
		var i := 0
		while z < L - 8.0:
			var sxw := sx * (W - 4.5)
			m.boxat(Vector3(1.0, 0.42, 3.4), Vector3(sxw, 0.21, z), Z.CLOTH)
			m.boxat(Vector3(0.28, 0.95, 3.4), Vector3(sxw - sx * 0.6, 0.47, z), Z.CLOTH)
			m.boxat(Vector3(1.0, 0.3, 0.22), Vector3(sxw, 0.55, z - 1.6), Z.LEATHER)
			m.boxat(Vector3(1.0, 0.3, 0.22), Vector3(sxw, 0.55, z + 1.6), Z.LEATHER)
			m.boxat(Vector3(0.9, 0.06, 1.4), Vector3(sxw + sx * 1.9, 0.48, z), Z.WOOD)
			if i % 3 == 1:
				var px := sx * (QX + 3.0)
				m.cyl(Vector3(px, 0, z), Vector3(px, 0.9, z), 0.85, 0.7, Z.STEEL, 12)
				_tree(m, Vector3(px, 0.9, z), 0.7)
			z += 9.0
			i += 1
	# The promenade: planters and their trees, benches, the fountain, the lift's cabin.
	var pz := -L + 20.0
	while pz < L - 10.0:
		if absf(pz) > 10.0:
			for sx: float in [-1.0, 1.0]:
				m.boxat(Vector3(2.6, 0.9, 2.6), Vector3(sx * 7.0, 0.45, pz), Z.STEEL)
				m.boxat(Vector3(2.3, 0.1, 2.3), Vector3(sx * 7.0, 0.92, pz), Z.LEAVES)
				_tree(m, Vector3(sx * 7.0, 0.9, pz), 1.6 + rng.randf() * 0.6)
				m.boxat(Vector3(0.8, 0.42, 3.0), Vector3(sx * 9.6, 0.21, pz + 6.0), Z.WOOD)
				m.boxat(Vector3(0.14, 0.5, 3.0), Vector3(sx * 9.95, 0.66, pz + 6.0), Z.WOOD)
		pz += 22.0
	m.cyl(Vector3(0, 0, 0), Vector3(0, 0.7, 0), 3.0, 3.0, Z.MAIN, 32)
	m.cyl(Vector3(0, 0.7, 0), Vector3(0, 0.76, 0), 2.7, 2.7, Z.SCREEN, 32, true)
	m.cyl(Vector3(0, 0.7, 0), Vector3(0, 3.6, 0), 0.4, 0.3, Z.GOLD, 12)
	m.cyl(Vector3(0, 3.6, 0), Vector3(0, 3.9, 0), 1.2, 0.9, Z.GOLD, 16)
	m.disc(Vector3(0, H_P - 0.05, 0), Vector3.DOWN, Vector3.FORWARD, 4.0, Z.ROUNDEL, 40)
	for sx: float in [-1.0, 1.0]:   # (the lift's cabin: its walls, its lit frame, its roof)
		m.boxat(Vector3(0.6, 3.4, 4.2), Vector3(sx * 2.6, 1.7, -L + 2.1), Z.STEEL)
	m.boxat(Vector3(5.8, 0.5, 4.2), Vector3(0, 3.65, -L + 2.1), Z.STEEL)
	_lamp(m, Vector3(4.8, 0.2, 0.2), Vector3(0, 3.35, -L + 4.15), Z.LAMP_OWN)
	for sx: float in [-1.0, 1.0]:
		_lamp(m, Vector3(0.2, 3.2, 0.2), Vector3(sx * 2.35, 1.6, -L + 4.15), Z.LAMP_OWN)
	m.boxat(Vector3(4.4, 3.2, 0.1), Vector3(0, 1.6, -L + 0.15), Z.IRON)
	m.panel(Vector3(0, 1.75, -L + 0.215), Vector3(1.9, 0, 0), Vector3(0, -1.22, 0), Z.SCREEN, Vector3(0, 0, 1), EmpireKit.scr(EmpireKit.SCR.STAR_MAP))
	# The glass along both flanks (seen from outside: tinted; from in, culled - the view out).
	var g := SurfaceTool.new()
	g.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [-1.0, 1.0]:
		var x := sx * (W + 0.05)
		var a := Vector3(x, 0.3, -L)
		var b := Vector3(x, 0.3, L)
		var c := Vector3(x, H_L - 0.3, L)
		var d := Vector3(x, H_L - 0.3, -L)
		var n := Vector3(sx, 0, 0)
		var tri := [a, b, c, a, c, d] if sx < 0.0 else [a, c, b, a, d, c]
		for v in tri:
			g.set_normal(n)
			g.add_vertex(v)
	return [m.arrays(), g.commit_to_arrays()]


## A wall across x = `x` the city's length, `h` high, open where `gaps` say ([z0, z1, their height]): a lintel over each.
static func _wall_with_gaps(m: EmpireKit.Mesher, x: float, gaps: Array, h: float, zone: int) -> void:
	gaps.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var z := -L
	for gp: Array in gaps:
		if float(gp[0]) > z + 0.01:
			m.boxat(Vector3(0.3, h, float(gp[0]) - z), Vector3(x, h * 0.5, (z + float(gp[0])) * 0.5), zone)
		var gh := float(gp[2])
		if gh < h:
			m.boxat(Vector3(0.3, h - gh, float(gp[1]) - float(gp[0])), Vector3(x, gh + (h - gh) * 0.5, (float(gp[0]) + float(gp[1])) * 0.5), zone)
		z = float(gp[1])
	if L > z + 0.01:
		m.boxat(Vector3(0.3, h, L - z), Vector3(x, h * 0.5, (z + L) * 0.5), zone)


## A lamp's box (lit: `tone` its colour - EmpireKit.LAMP_*).
static func _lamp(m: EmpireKit.Mesher, size: Vector3, at: Vector3, tone: float) -> void:
	m.tone = tone
	m.boxat(size, at, EmpireKit.LAMP)
	m.tone = 0.0


## A tree from `at` (its trunk's foot) `s` x the size: a trunk, a crown of leaves in three tiers.
static func _tree(m: EmpireKit.Mesher, at: Vector3, s: float) -> void:
	m.cyl(at, at + Vector3(0, 2.4 * s, 0), 0.16 * s, 0.1 * s, EmpireKit.WOOD, 7)
	for t in 3:
		var y := (1.5 + t * 0.75) * s
		m.cyl(at + Vector3(0, y, 0), at + Vector3(0, y + 1.1 * s, 0), (1.3 - t * 0.3) * s, 0.15 * s, EmpireKit.LEAVES, 9)


func _process(delta: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_finish()
		return
	if not built:
		return
	var f := _focus_local()
	var near := f.length() < NEAR
	if near and _spawned < PEOPLE:   # (its people: one a frame, once you're near)
		_person(_spawned)
		_spawned += 1
		return
	_near_t -= delta
	if _near_t <= 0.0:
		_near_t = 0.4
		for p in people:
			var n: Node3D = p["node"]
			var d := n.position.distance_to(f)
			if p["anim"]:
				(p["anim"] as AnimationPlayer).active = d < 55.0
			n.visible = d < 120.0
		for o: OmniLight3D in _lights:
			o.visible = o.position.distance_to(f) < o.omni_range + 40.0
	if near:
		for p in people:
			_step(p, delta)


func _focus_local() -> Vector3:
	var c := get_tree().current_scene
	if c and c.has_method("focus") and c.focus():
		return to_local((c.focus() as Node3D).global_position)
	return Vector3(0, 0, 1e6)


func _finish() -> void:
	var arr: Array = _out[0]
	_out.clear()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr[0])
	var mi := MeshInstance3D.new()
	mi.name = "Decks"
	mi.mesh = mesh
	mi.material_override = EmpireKit.mat("inside", emp)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 5000.0
	add_child(mi)
	var gm := ArrayMesh.new()
	gm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr[1])
	var gi := MeshInstance3D.new()
	gi.name = "Glass"
	gi.mesh = gm
	gi.material_override = EmpireKit.glass()
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gi)
	var lamp: Color = EmpireKit.look(emp)["lamp"]
	for e in _lamps:
		var o := OmniLight3D.new()
		o.light_color = (e[1] as Color).lerp(lamp, 0.25)
		o.light_energy = 2.2 if float(e[2]) > 20.0 else 1.4
		o.omni_range = e[2]
		o.omni_attenuation = 0.9
		o.shadow_enabled = false
		o.position = e[0]
		o.visible = false
		add_child(o)
		_lights.append(o)
	built = true


# --- Its people -----------------------------------------------------------------------------

## One of its people: the first ones sit at the windows and on the benches, some stand in their rooms and shops,
## the rest stroll.
func _person(i: int) -> void:
	var face := RandomNumberGenerator.new()
	face.seed = _rng.randi()
	var e := emp if face.randf() < 0.8 else ""   # (most its own people; a few from elsewhere aboard)
	var id := CosmosNpc.people_id(e, face)
	if not Stage3D.has_model(id):
		return
	var m: Node3D = Stage3D._scene(id).instantiate()
	CosmosNpc.dress(m, id, e if e != "" else str(Galaxy.MAJOR[face.randi() % Galaxy.MAJOR.size()]), "")
	var holder := Node3D.new()
	holder.name = "Citizen%d" % i
	holder.add_child(m)
	m.rotation.y = PI
	add_child(holder)
	var anim: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	var p := {"node": holder, "anim": anim, "walk": "", "stand": "", "path": [], "wait": _rng.randf_range(0.5, 6.0), "sit": false}
	if anim:
		Stage3D.loop_clips(anim, id, ["walk", "idle", "sit"])
		p["walk"] = "walk" if anim.has_animation("walk") else ""
		p["stand"] = "idle" if anim.has_animation("idle") else ""
	var free_seats := seats.filter(func(s): return s["who"] == null)
	if i % 3 == 0 and not free_seats.is_empty() and anim and anim.has_animation("sit"):
		var s: Dictionary = free_seats[_rng.randi() % free_seats.size()]
		s["who"] = holder
		holder.position = s["at"]
		holder.rotation.y = s["yaw"]
		anim.play("sit")
		anim.seek(_rng.randf() * 2.0, true)
		p["sit"] = true
	elif i % 5 == 1 and not stands.is_empty():
		var st: Array = stands[(i * 7) % stands.size()]
		holder.position = st[0]
		holder.rotation.y = st[1] + _rng.randf_range(-0.5, 0.5)
		p["wait"] = 1e9   # (at home, at work: stays)
		if p["stand"] != "":
			anim.play(p["stand"])
			anim.seek(_rng.randf() * 2.0, true)
	else:
		var a: String = ["P", "P", "W", "E"][_rng.randi() % 4]
		holder.position = _lane_point(a)
		holder.rotation.y = _rng.randf() * TAU
		p["area"] = a
		if p["stand"] != "":
			anim.play(p["stand"])
			anim.seek(_rng.randf() * 2.0, true)
	if not p.has("area"):
		p["area"] = "-"
	people.append(p)


## A point on one of its walking lanes: "P" the promenade (either side of its fountain and planters), "W" / "E"
## the lounges (between their sofas and their plants).
func _lane_point(a: String) -> Vector3:
	var z := _rng.randf_range(-L + 9.0, L - 4.0)
	match a:
		"W":
			return Vector3(_rng.randf_range(-W + 8.0, -QX - 6.0), 0, z)
		"E":
			return Vector3(_rng.randf_range(QX + 6.0, W - 8.0), 0, z)
	var sx := 1.0 if _rng.randf() < 0.5 else -1.0
	return Vector3(sx * _rng.randf_range(3.8, 5.2), 0, z)


## The way from `from` (in area `a`) to `to` (area `b`): through the passage nearest, between the rooms.
func _way(from: Vector3, a: String, to: Vector3, b: String) -> Array:
	if a == b:
		if a == "P" and signf(from.x) != signf(to.x):
			return [Vector3(signf(from.x) * 4.5, 0, from.z + (12.0 if from.z < 0 else -12.0)), Vector3(signf(to.x) * 4.5, 0, from.z + (12.0 if from.z < 0 else -12.0)), to]
		return [to]
	var pz: float = PASS[0]
	for z: float in PASS:
		if absf(z - from.z) < absf(pz - from.z):
			pz = z
	var out: Array = []
	if a != "P":
		var sa := -1.0 if a == "W" else 1.0
		out.append(Vector3(sa * (QX + 4.0), 0, pz))
		out.append(Vector3(sa * (PW - 2.0), 0, pz))
		out.append(Vector3(sa * 4.4, 0, pz))
	if b != "P":
		var sb := -1.0 if b == "W" else 1.0
		if a == "P":
			out.append(Vector3(signf(from.x) * 4.4, 0, pz))
		out.append(Vector3(sb * (PW - 2.0), 0, pz))
		out.append(Vector3(sb * (QX + 4.0), 0, pz))
	out.append(to)
	return out


func _step(p: Dictionary, delta: float) -> void:
	if p["sit"]:
		return
	var n: Node3D = p["node"]
	var anim: AnimationPlayer = p["anim"]
	var path: Array = p["path"]
	if path.is_empty():
		p["wait"] = float(p["wait"]) - delta
		if float(p["wait"]) > 0.0:
			return
		var b: String = ["P", "P", "W", "E"][_rng.randi() % 4]
		p["path"] = _way(n.position, str(p["area"]), _lane_point(b), b)
		p["area"] = b
		if anim and p["walk"] != "":
			anim.play(p["walk"], 0.25)
		return
	var to: Vector3 = path[0]
	var d := to - n.position
	d.y = 0.0
	var step := 1.25 * delta
	if d.length() <= step:
		n.position = to
		path.pop_front()
		if path.is_empty():
			p["wait"] = _rng.randf_range(3.0, 14.0)
			if anim and p["stand"] != "":
				anim.play(p["stand"], 0.3)
		return
	n.position += d.normalized() * step
	var want := atan2(-d.x, -d.z)
	n.rotation.y = lerp_angle(n.rotation.y, want, minf(1.0, delta * 6.0))


# --- The walker's deck (as CosmosHangar's) -----------------------------------------------------------

func floor_y(_l: Vector3) -> float:
	return 0.0


func ceiling_y(l: Vector3) -> float:
	var c := H_R
	for r in _walk:
		if l.x >= r[0] and l.x <= r[2] and l.z >= r[1] and l.z <= r[3]:
			c = maxf(c, float(r[4]))
	return c


func confine(l: Vector3, m: float) -> Vector3:
	var q := Vector3(l.x, clampf(l.y, 0.0, ceiling_y(l) - m), l.z)
	var best := Vector3.INF
	var bd := INF
	for r in _walk:
		var x0: float = r[0] + m
		var z0: float = r[1] + m
		var x1: float = r[2] - m
		var z1: float = r[3] - m
		if x0 > x1 or z0 > z1:
			continue
		var c := Vector3(clampf(q.x, x0, x1), q.y, clampf(q.z, z0, z1))
		var d := Vector2(c.x - q.x, c.z - q.z).length_squared()
		if d < bd:
			bd = d
			best = c
			if d == 0.0:
				break
	if best == Vector3.INF:
		return q
	for pass_n in 2:
		for b in _blocks:
			var x0: float = b[0] - m
			var z0: float = b[1] - m
			var x1: float = b[2] + m
			var z1: float = b[3] + m
			if best.x > x0 and best.x < x1 and best.z > z0 and best.z < z1:
				var opts := [[best.x - x0, Vector3(x0, best.y, best.z)], [x1 - best.x, Vector3(x1, best.y, best.z)],
					[best.z - z0, Vector3(best.x, best.y, z0)], [z1 - best.z, Vector3(best.x, best.y, z1)]]
				opts.sort_custom(func(a, b): return a[0] < b[0])
				best = opts[0][1]
		for p in people:   # (its people: round, solid)
			var o: Vector3 = (p["node"] as Node3D).position
			var dd := Vector2(best.x - o.x, best.z - o.z)
			var r := 0.38 + m
			if dd.length() < r:
				var dir := dd.normalized() if dd.length() > 0.001 else Vector2(1, 0)
				best = Vector3(o.x + dir.x * r, best.y, o.z + dir.y * r)
	return best


## The camera stopped short of its walls (`o`, `dir` in the world).
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var lo := to_local(o)
	if absf(lo.x) > W + limit or absf(lo.z) > L + limit:
		return INF
	var ld := global_basis.inverse() * dir
	var best := INF
	for bx in _boxes:
		var c: Vector3 = bx[0]
		var h: Vector3 = bx[1]
		var a := lo - c
		var t0 := 0.0
		var t1 := minf(limit, best)
		var hit := true
		for k in 3:
			if absf(ld[k]) < 1e-8:
				if absf(a[k]) > h[k]:
					hit = false
					break
				continue
			var ta := (-h[k] - a[k]) / ld[k]
			var tb := (h[k] - a[k]) / ld[k]
			if ta > tb:
				var x := ta
				ta = tb
				tb = x
			t0 = maxf(t0, ta)
			t1 = minf(t1, tb)
			if t0 > t1:
				hit = false
				break
		if hit and t0 > 0.0:
			best = t0
	return best


## In its lift's cabin (city-local `l`): going down to the ports.
func in_lift(l: Vector3) -> bool:
	return absf(l.x - LIFT.x) < 2.0 and l.z < LIFT.z + 1.2 and l.z > -L
