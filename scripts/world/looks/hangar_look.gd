class_name HangarLook
extends RefCounted
## A station's port (CosmosHangar walks it, staffs it, lights it): its models and its layout.
## The look is ECurve models (edited in Morpheas): each empire's port, big platform and small -
## art/models/interiors/ports/<empire>_<big|small>.glb: the hall under the landing platform
## (the lifts' rings, pillars, frieze, banners, the gantry crane), the concourse with its windows
## onto the ships, the rooms along the outer wall - and the furniture's own models
## (art/models/interiors/props/: crates, plants, chairs, armchairs, stools, tables, terminals,
## the bar, the desks, the racks) put where the layout says, all merged into one mesh on a
## worker in the empire's look (EmpireKit's "inside" material). Baked once from the old build
## code (on 2026-12-01). The layout is the port's own - the rooms, where you walk,
## the solids, the seats, the lamps, the people's spots, where each piece of furniture stands:
##   var port := HangarLook.plan(emp, H, W)      # the rooms (main thread)
##   port.furnish(holes, big)                    # the rest: solids, seats... props

const HALL_H := CosmosStation.PORT_CEIL - CosmosStation.PORT_FLOOR   # the hall's height (33.6 m)
const ROOM_H := 7.5             # the concourse's and the rooms' ceilings
const CONC := 12.0              # the concourse's depth
const ROOM_W := 24.0            # a room's width (about)
## [label, the Station Menu's tab, the room it's in] (StationMenu.TABS)
const TERMINALS := [["Market", 1, "services"], ["Outfitting", 2, "services"], ["Shipyard", 3, "services"], ["Designer", 4, "services"],
	["Reputation", 6, "services"], ["Missions", 8, "offices"], ["Workshop", 0, "hall"], ["Salvage", 5, "stores"]]
## (the rooms' kinds, outward from the middle room)
const KINDS := ["services", "bar", "offices", "lounge", "stores", "lounge", "bar", "offices", "stores", "lounge"]   # (outward from the middle)
const ROOM_NAMES := {"services": "Services", "bar": "Bar", "offices": "Harbour office", "lounge": "Lounge", "stores": "Stores"}
const RACK_L := 17.0            # m: the rack model's length (a room's racks stretched to theirs)


## Port model of empire `emp` ("" the independents': "plain") under a big platform or a small one.
static func model_path(emp: String, big: bool) -> String:
	return InteriorModels.DIR + "ports/%s_%s.glb" % [emp if emp != "" else "plain", "big" if big else "small"]


## The seed its stacks of crates are laid out by (a fixed set: each empire's port, big and small, one way).
static func seed_of(emp: String, big: bool) -> int:
	return hash("port:%s:%s" % [emp, "big" if big else "small"])


## A port's layout: H half its platform's depth, W half its width (the walls, the rooms, the terminals).
static func plan(emp: String, H: float, W: float) -> Port:
	var port := Port.new()
	port.emp = emp
	port.H = H
	port.W = W
	port.xi = -H + CosmosStation.PORT_INSET
	port.xa = H + 2.0
	port.xb = port.xa + 1.0 + CONC
	port.xr = H + CosmosStation.PORT_ROOMS
	port.layout()
	return port


## A port: its layout (plan), the rest of it (furnish): plain numbers - its look is its models'.
class Port:
	var emp := ""
	var H := 80.0                   # half the platform's depth (the hall: x -H .. H + 2)
	var W := 175.0                  # half its width
	var xi := -74.0                 # the hall's inner wall
	var xa := 82.0                  # the hall's wall (to the concourse)
	var xb := 92.0                  # the concourse's wall (to the rooms)
	var xr := 120.0                 # the outer wall (the windows)
	var terminals: Array = []       # [label, tab, where you stand, yaw, the terminal]
	var rooms: Array = []           # {kind, z0, z1, door, name}
	var _walk: Array = []           # walkable rects [x0, z0, x1, z1, ceiling]
	var _blocks: Array = []         # furniture [x0, z0, x1, z1]
	var _boxes: Array = []          # the camera's solids [centre, half size]
	var _glass: Array = []          # panes [centre, size, normal axis 0 x / 2 z]
	var seats: Array = []           # {at, yaw, face, kind, who}
	var _lamps: Array = []          # room lights [position, kind]
	var _spots: Dictionary = {}     # room kind / "hall" -> [[position, facing yaw, used]]
	var props: Array = []           # the furniture's models: [prop id (InteriorModels.prop_path), where]

	## The rooms, the walls' rects, the terminals' places - plain numbers.
	func layout() -> void:
		var n := maxi(4, int(W * 2.0 / ROOM_W))
		var rw := W * 2.0 / n
		# (the kinds outward from the middle room)
		var order: Array = range(n)
		order.sort_custom(func(a, b): return absf(a - (n - 1) * 0.5) < absf(b - (n - 1) * 0.5))
		var kinds: Array = []
		kinds.resize(n)
		for k in n:   # (one services hall - the terminals' - the rest cycling through the others)
			kinds[order[k]] = KINDS[k] if k < KINDS.size() else KINDS[1 + (k - 1) % (KINDS.size() - 1)]
		for r in n:
			var z0 := -W + r * rw
			rooms.append({"kind": kinds[r], "z0": z0, "z1": z0 + rw, "door": Vector3(xb + 0.3, 0, z0 + rw * 0.5), "name": ROOM_NAMES[kinds[r]]})
		# Where you can walk: the hall, the concourse, the rooms, the doors between (overlapping both sides).
		_walk.append([xi + 1.0, -W + 1.0, xa, W - 1.0, HALL_H])
		_walk.append([xa + 1.0, -W + 0.5, xb, W - 0.5, ROOM_H])
		for r in rooms:
			_walk.append([xb + 0.6, float(r["z0"]) + 0.3, xr, float(r["z1"]) - 0.3, ROOM_H])
			var zc: float = r["door"].z
			_walk.append([xb - 3.0, zc - 1.6, xb + 4.0, zc + 1.6, ROOM_H])
		for zc in doors_a():
			_walk.append([xa - 4.0, zc - 2.5, xa + 5.0, zc + 2.5, ROOM_H])
		# The terminals: in the services hall along its two side walls, missions in the
		# harbour office, the workshop on the deck by the middle door.
		var serv := rooms.filter(func(r): return r["kind"] == "services")
		var offi := rooms.filter(func(r): return r["kind"] == "offices")
		var si := 0
		for t in TERMINALS:
			var at := Vector3.ZERO
			var yaw := 0.0
			match str(t[2]):
				"services":
					var r: Dictionary = serv[0]
					var side := -1.0 if si % 2 == 0 else 1.0
					var along := xb + 7.0 + (si >> 1) * 6.5
					at = Vector3(along, 0, (float(r["z0"]) + 1.6 if side < 0 else float(r["z1"]) - 1.6))
					yaw = PI if side < 0 else 0.0    # (facing the wall: -z / +z)
					si += 1
				"offices":
					var r: Dictionary = offi[0] if not offi.is_empty() else serv[0]
					at = Vector3(xb + 3.0, 0, float(r["z0"]) + 1.6)
					yaw = PI
				"stores":
					var st_r := rooms.filter(func(x): return x["kind"] == "stores")
					var r: Dictionary = st_r[0] if not st_r.is_empty() else serv[0]
					at = Vector3(xb + 3.0, 0, float(r["z1"]) - 1.6)
					yaw = 0.0
				_:
					var zs := doors_a()
					var zm: float = zs[0]
					for z in zs:
						if absf(z) < absf(zm):
							zm = z
					at = Vector3(xa - 1.6, 0, zm + 7.0)
					yaw = PI * 0.5    # (its screen to the wall: +x)
			terminals.append([t[0], t[1], at - Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.6), yaw, at])

	## The doors from the hall to the concourse (z): one each side of every other room.
	func doors_a() -> Array:
		var out: Array = []
		for i in rooms.size():
			if i % 2 == 0 or i == rooms.size() - 1:
				out.append(float(rooms[i]["door"].z) + (6.0 if i % 2 == 0 else -6.0))
		return out

	# --- The rest of the layout: the solids, the seats, the lamps, the spots, the furniture's places ---

	## Everything but the rooms, as the port's models were laid out (`holes`: the lifts [[z, size]]; `big`:
	## under a big platform - the stacks of crates laid out by its seed, seed_of).
	func furnish(holes: Array, big: bool) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = HangarLook.seed_of(emp, big)
		_hall(rng, holes)
		_walls()
		for r in rooms:
			match str(r["kind"]):
				"services": _services(r)
				"bar": _bar(r)
				"lounge": _lounge(r)
				"offices": _offices(r)
				_: _stores(r)
		for t in terminals:
			_terminal(t[4], t[3])

	func _put(id: String, at: Vector3, yaw := 0.0, scale := Vector3.ONE) -> void:
		props.append([id, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scale), at)])

	## A box solid to the camera (and, `block`, to your feet).
	func _solid(size: Vector3, at: Vector3, block := false) -> void:
		_boxes.append([at, size * 0.5])
		if block:
			_block(size, at)

	func _block(size: Vector3, at: Vector3) -> void:   # (furniture: in the way of your feet, not the camera)
		_blocks.append([at.x - size.x * 0.5, at.z - size.z * 0.5, at.x + size.x * 0.5, at.z + size.z * 0.5])

	## A wall across x (at x0..x1) along z from z0 to z1, `top` high, its gaps [[z middle, half
	## width, height]] and, `win`, a band of windows (y0, y1): its solids, its panes.
	func _wall_z(x0: float, x1: float, z0: float, z1: float, top: float, gaps: Array, win := Vector2.ZERO) -> void:
		var gs := gaps.duplicate()
		gs.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		var x := (x0 + x1) * 0.5
		var t := x1 - x0
		var z := z0
		var seg := func(a: float, b: float) -> void:
			if b - a < 0.05:
				return
			if win.y > win.x:
				_solid(Vector3(t, win.x, b - a), Vector3(x, win.x * 0.5, (a + b) * 0.5))
				_solid(Vector3(t, top - win.y, b - a), Vector3(x, (win.y + top) * 0.5, (a + b) * 0.5))
				_glass.append([Vector3(x, (win.x + win.y) * 0.5, (a + b) * 0.5), Vector2(b - a, win.y - win.x), 0])
			else:
				_solid(Vector3(t, top, b - a), Vector3(x, top * 0.5, (a + b) * 0.5))
		for g in gs:
			var a := float(g[0]) - float(g[1])
			var b := float(g[0]) + float(g[1])
			seg.call(z, a)
			_solid(Vector3(t, top - float(g[2]), b - a), Vector3(x, (float(g[2]) + top) * 0.5, (a + b) * 0.5))
			z = b
		seg.call(z, z1)

	## The concourse's and the rooms' walls and ceiling, the lamps; its benches and plants.
	func _walls() -> void:
		var ga: Array = []
		for zc in doors_a():
			ga.append([zc, 2.2, 4.6])
		_wall_z(xa, xa + 1.0, -W, W, HALL_H, ga, Vector2(1.1, 6.2))
		var gb: Array = []
		for r in rooms:
			gb.append([float(r["door"].z), 1.6, 3.4])
		_wall_z(xb, xb + 0.6, -W, W, ROOM_H, gb)
		for r in rooms.slice(1):   # (the partitions between the rooms)
			_solid(Vector3(xr - xb, ROOM_H, 0.6), Vector3((xb + xr) * 0.5, ROOM_H * 0.5, float(r["z0"])))
		_solid(Vector3(xr - xa, 0.5, W * 2.0), Vector3((xa + xr) * 0.5, ROOM_H + 0.25, 0))   # (the ceiling over the concourse and the rooms)
		for r in rooms:
			_lamps.append([Vector3((xb + xr) * 0.5, ROOM_H - 1.2, float(r["door"].z)), str(r["kind"])])
		for i in rooms.size():   # (the concourse: benches between the doors, plants)
			var z: float = rooms[i]["z0"]
			if i > 0:
				_block(Vector3(1.0, 0.45, 4.0), Vector3(xb - 1.2, 0.22, z))
				_plant(Vector3(xb - 1.2, 0, z + 3.2))
		_lamps.append([Vector3(xa + 5.0, ROOM_H - 1.0, -W * 0.5), "concourse"])
		_lamps.append([Vector3(xa + 5.0, ROOM_H - 1.0, W * 0.5), "concourse"])

	## The hall: its pillars' footprints, the lifts' clear spots, the stacks of crates (laid out by `rng`).
	func _hall(rng: RandomNumberGenerator, holes: Array) -> void:
		var columns := emp in ["athens", "ionia", "cyclades"]
		var pillar := func(at: Vector3) -> void:
			var px := 1.75 if columns else 1.35   # (a column's plinth, or a pier and its band)
			var pz := 1.75 if columns else 1.25
			_blocks.append([at.x - px, at.z - pz, at.x + px, at.z + pz])
		var nz := int(W * 2.0 / 16.0)
		for k in nz:
			pillar.call(Vector3(xi + 1.6, 0, -W + 8.0 + k * (W * 2.0 - 16.0) / maxf(nz - 1, 1)))
		for sz in [-1.0, 1.0]:
			var nx := int(H * 2.0 / 18.0)
			for k in nx:
				pillar.call(Vector3(xi + 12.0 + k * (H * 2.0 - 16.0) / maxf(nx, 1), 0, sz * (W - 1.6)))
		var spots: Array = []
		for h in holes:
			spots.append([float(h[0]), float(h[1]) * 0.5 + 1.5 + 3.0])
		# Crates: stacks along the walls, out of the lifts' way and the doors'.
		var hall_spots: Array = []
		for k in 60:
			var at := Vector3(rng.randf_range(xi + 7.0, xa - 6.0), 0, rng.randf_range(-W + 7.0, W - 7.0))
			var bad := absf(at.x) < H * 0.55 and absf(at.z) < W * 0.9
			for sp in spots:
				if absf(at.x) < float(sp[1]) + 6.0 and absf(at.z - float(sp[0])) < float(sp[1]) + 6.0:
					bad = true
			for zc in doors_a():
				if absf(at.z - zc) < 10.0 and at.x > xa - 20.0:
					bad = true
			var yaw := rng.randf_range(-0.2, 0.2)
			var w := rng.randi_range(1, 3)
			# (never into another stack or a pillar: overlapping crates' faces fight for the same pixels)
			var foot := [at.x - 2.0, at.z - 2.3, at.x + w * 2.6 + 0.8, at.z + 2.3]
			for b in _blocks:
				if foot[0] < b[2] and foot[2] > b[0] and foot[1] < b[3] and foot[3] > b[1]:
					bad = true
					break
			if bad:
				continue
			for hh in rng.randi_range(1, 3):
				for j in w:
					var red := (k + hh + j) % 4 == 0
					_put("crate_red" if red else "crate", at + Basis(Vector3.UP, yaw) * Vector3(j * 2.6, hh * 2.2, 0), yaw, Vector3(2.0, 2.1 / 0.88, 2.0))
			for j in w:   # (each column of crates solid as it stands: its turned footprint, nothing round it)
				var cc: Vector3 = at + Basis(Vector3.UP, yaw) * Vector3(j * 2.6, 0, 0)
				var hx := 1.24 * absf(cos(yaw)) + 1.34 * absf(sin(yaw))
				var hz := 1.24 * absf(sin(yaw)) + 1.34 * absf(cos(yaw))
				_blocks.append([cc.x - hx, cc.z - hz, cc.x + hx, cc.z + hz])
			hall_spots.append([at + Vector3(-2.5, 0, 0), -PI * 0.5])
		_spots["hall"] = hall_spots
		_spots["pads"] = spots

	## A terminal (`at` its foot, facing `yaw`): its model, its footprint.
	func _terminal(at: Vector3, yaw: float) -> void:
		_put("terminal", at, yaw)
		var b := Basis(Vector3.UP, yaw)
		var hx := absf(b.x.x) * 1.25 + absf(b.z.x) * 0.55   # (its footprint, turned)
		var hz := absf(b.x.z) * 1.25 + absf(b.z.z) * 0.55
		_blocks.append([at.x - hx, at.z - hz, at.x + hx, at.z + hz])

	func _plant(at: Vector3) -> void:
		_put("plant", at)
		_blocks.append([at.x - 0.6, at.z - 0.6, at.x + 0.6, at.z + 0.6])
		_boxes.append([at + Vector3(0, 1.2, 0), Vector3(0.75, 1.2, 0.75)])   # (the camera stops short of it)

	func _room_spots(kind: String, list: Array) -> void:
		if not _spots.has(kind):
			_spots[kind] = []
		_spots[kind].append_array(list)

	## The services hall: benches down the middle (the room's model), its plants, where its visitors stand.
	func _services(r: Dictionary) -> void:
		var zc: float = r["door"].z
		for q in 2:
			_block(Vector3(5.0, 0.45, 1.0), Vector3(xb + 9.0 + q * 9.0, 0.22, zc))
		_plant(Vector3(xr - 2.0, 0, float(r["z0"]) + 2.0))
		_plant(Vector3(xr - 2.0, 0, float(r["z1"]) - 2.0))
		_room_spots("services", [[Vector3(xb + 6.0, 0, zc - 3.0), 0.0], [Vector3(xr - 4.0, 0, zc + 2.0), -PI * 0.5], [Vector3(xb + 20.0, 0, zc - 2.0), PI]])

	## A seat: `at` the floor under its middle, facing `f` (the way the one in it looks);
	## kind "sit" (a chair, an armchair: seat 0.46 m) or "stool" (0.80 m).
	func _seat(at: Vector3, f: Vector3, kind: String) -> void:
		var g := Vector3(f.x, 0, f.z).normalized()
		seats.append({"at": at, "yaw": atan2(-g.x, -g.z), "face": g, "kind": kind, "who": null})

	## A chair facing `f` (its model's -z the way it faces).
	func _chair(at: Vector3, f: Vector3) -> void:
		_put("chair", at, atan2(-f.x, -f.z))
		_blocks.append([at.x - 0.32, at.z - 0.32, at.x + 0.32, at.z + 0.32])
		_seat(at, f, "sit")

	func _armchair(at: Vector3, f: Vector3) -> void:
		_put("armchair", at, atan2(-f.x, -f.z))
		_blocks.append([at.x - 0.46, at.z - 0.46, at.x + 0.46, at.z + 0.46])
		_seat(at, f, "sit")

	func _stool(at: Vector3, f: Vector3) -> void:
		_put("stool", at)
		_blocks.append([at.x - 0.25, at.z - 0.25, at.x + 0.25, at.z + 0.25])
		_seat(at, f, "stool")

	## A round table on a pedestal (`low`: the lounge's - 0.55 m across, 0.5 m high).
	func _table(at: Vector3, low := false) -> void:
		var r := 0.55 if low else 0.6
		_put("low_table" if low else "table", at)
		_blocks.append([at.x - r, at.z - r, at.x + r, at.z + r])

	## The bar: its counter and shelves (the bar's model, at the room's corner), stools along it,
	## round tables by the windows with their chairs, the bartender's spot.
	func _bar(r: Dictionary) -> void:
		var z0: float = r["z0"]
		var z1: float = r["z1"]
		var cx0 := xb + 4.0
		var cx1 := xb + 15.0
		var cz := z0 + 4.2
		_put("bar", Vector3(xb, 0, z0))
		_block(Vector3(cx1 - cx0, 1.05, 1.0), Vector3((cx0 + cx1) * 0.5, 0.525, cz))
		_blocks.append([cx0, z0 + 0.3, cx1, z0 + 0.9])
		for k in 6:   # (stools along the counter, facing it)
			_stool(Vector3(cx0 + 1.2 + k * (cx1 - cx0 - 2.4) / 5.0, 0, cz + 1.05), Vector3(0, 0, -1))
		for k in 4:   # (tables by the windows, chairs round them)
			var at := Vector3(xr - 4.0 - (k % 2) * 6.0, 0, z0 + 11.0 + (k >> 1) * (z1 - z0 - 15.0))
			_table(at)
			for c in 3:
				var a := TAU * c / 3.0 + 0.4
				var ch := at + Vector3(cos(a) * 0.95, 0, sin(a) * 0.95)
				_chair(ch, (at - ch).normalized())
		_spots["bartender"] = [[Vector3((cx0 + cx1) * 0.5, 0, z0 + 2.1), PI]]
		_room_spots("bar", [[Vector3(xr - 2.0, 0, (z0 + z1) * 0.5), -PI * 0.5]])
		_plant(Vector3(xb + 1.6, 0, z1 - 1.6))

	## The lounge: armchairs facing the windows with a low table (the room's model), armchairs round
	## a table back from them, plants.
	func _lounge(r: Dictionary) -> void:
		var z0: float = r["z0"]
		var z1: float = r["z1"]
		var spots: Array = []
		for k in 2:
			var z := z0 + 6.0 + k * (z1 - z0 - 12.0)
			var x := xr - 7.0
			for q in 3:
				_armchair(Vector3(x, 0, z - 1.0 + q * 1.0), Vector3(1, 0, 0))
			_block(Vector3(1.0, 0.06, 2.2), Vector3(x + 1.5, 0.4, z))
			var bx := xb + 7.0
			_table(Vector3(bx, 0, z), true)
			for e in 4:
				var a := TAU * e / 4.0 + 0.785
				var ch := Vector3(bx + cos(a) * 1.35, 0, z + sin(a) * 1.35)
				_armchair(ch, (Vector3(bx, 0, z) - ch).normalized())
			spots.append([Vector3(x + 3.6, 0, z + (0.8 if k == 0 else -0.8)), -PI * 0.5])   # (at the window)
		for z in [z0 + 1.6, z1 - 1.6]:
			_plant(Vector3(xb + 2.0, 0, z))
			_plant(Vector3(xr - 2.0, 0, z))
		_room_spots("lounge", spots)

	## The harbour office: desks (their models) with their chairs, cabinets and the traffic display
	## (the room's model).
	func _offices(r: Dictionary) -> void:
		var z0: float = r["z0"]
		var z1: float = r["z1"]
		for k in 4:
			var at := Vector3(xb + 8.0 + (k % 2) * 8.0, 0, z0 + 7.0 + (k >> 1) * (z1 - z0 - 13.0))
			_put("desk", at)
			_block(Vector3(1.9, 0.05, 0.9), at + Vector3(0, 0.75, 0))
			_chair(at + Vector3(0, 0, -0.75), Vector3(0, 0, 1))
		for k in 5:   # (cabinets along the far wall)
			_block(Vector3(1.4, 2.0, 0.7), Vector3(xb + 6.0 + k * 1.5, 1.0, z1 - 0.8))
		_room_spots("offices", [[Vector3(xb + 13.0, 0, z0 + 3.0), PI]])
		_plant(Vector3(xr - 2.0, 0, z1 - 2.0))

	## The stores: rows of racks of crates (the rack's model, stretched to the room).
	func _stores(r: Dictionary) -> void:
		var z0: float = r["z0"]
		var z1: float = r["z1"]
		for row in 3:
			var x := xb + 6.0 + row * 6.0
			var za := z0 + 4.0
			var zb := z1 - 4.0
			_blocks.append([x - 0.9, za, x + 0.9, zb])
			_put("rack", Vector3(x, 0, (za + zb) * 0.5), 0.0, Vector3(1, 1, (zb - za) / RACK_L))
		_room_spots("stores", [[Vector3(xb + 10.5, 0, (z0 + z1) * 0.5), PI * 0.5]])
