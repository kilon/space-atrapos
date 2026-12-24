class_name HangarLook
extends RefCounted
## A station's port's look (CosmosHangar walks it, staffs it, lights it): the hall
## under the landing platform - the pads' lifts' rings, pillars, frieze, banners,
## a gantry crane (no cargo standing in the open: it's in the warehouse) - the concourse with its windows onto the ships, and the
## rooms along the outer wall (the services hall's terminals, the bar, the lounge,
## the harbour office, the stores), furnished; all one mesh in the empire's look
## (EmpireKit's "inside" material). Its layout comes with it - the rooms, where you
## walk, the solids, the seats, the lamps, the people's spots: the port's own.
## Edited live in Morpheas (Talos): this file is the "Station ports" entry's source.
##   var port := HangarLook.plan(emp, H, W)      # the layout (main thread)
##   port.make(holes, seed)                      # the mesh (a worker): port.mesh

## Its properties are its station's (CosmosStation: the station outside, its parts, what its ports need of it - one
## set for the two: the port fits the platform it's under, and the platform makes room for the port) and its own
## below (PROPS: the port's insides).
const PROPS_FROM := "res://scripts/world/space/cosmos_station.gd"
## As ECurve quad cages (station_ec.gd - track S2, always): the hall, the walls and each room a layer of its own
## (the Port's meta "ec_model"); the layout - rooms, walks, solids, seats - the same data.
const SEC := preload("res://scripts/world/models/station_ec.gd")
const PROPS := [
	["Hall", [
		["hall_pillars", 1.0, 0.5, 3.0, "How far apart the hall's pillars stand (x their own)."],
		["pillar_style", 0, ["the empire's own", "round columns", "square piers"], "The hall's pillars: round columns or square piers."],
		["hall_crate_stacks", 0, ["none - the cargo's kept in the warehouse", "stacked about the hall"], "Stacks of crates standing in the open hall (the port's cargo's in its warehouse, and in the dock hands' arms between it and the ships)."],
		["hall_crates", 60, 0, 200, "How many places for stacks of crates (or for the dock hands to stand) are tried round the hall (those with no room left out)."],
		["crate_height", 3, 1, 6, "How high the crates are stacked, at most."],
		["hall_crane", 0, ["one", "none", "two"], "The gantry cranes across the hall."],
		["hall_lamps", 1.0, 0.5, 3.0, "How far apart the lamp panels overhead are (x their own)."],
		["lift_rings", 1.0, 0.0, 3.0, "The rings of light round the lifts (x their width; 0 none)."],
		["hall_banners", 1.0, 0.0, 2.0, "The banners hung in the hall (x their length; 0 none)."],
	]],
	["Rooms", [
		["room_width", 1.0, 0.6, 2.0, "Each room's width along the concourse (x its own): fewer, bigger rooms or more, smaller ones."],
		["room_height", 1.0, 0.8, 1.6, "The concourse's and the rooms' ceilings (x their height)."],
		["concourse_depth", 1.0, 0.6, 2.0, "The concourse's depth between the hall and the rooms (x its own)."],
		["door_width", 1.0, 0.6, 2.0, "The doorways into the rooms and from the hall (x their width)."],
		["room_order", 0, ["the port's own", "bars first", "lounges first", "offices first", "stores first"], "Which rooms lie nearest the middle, beside the services hall."],
	]],
	["Furnishing", [
		["bar_stools", 6, 0, 12, "The stools along each bar's counter."],
		["bar_tables", 4, 0, 8, "The round tables by each bar's windows."],
		["lounge_chairs", 3, 0, 6, "The armchairs in each row facing a lounge's windows."],
		["office_desks", 4, 0, 8, "The desks in each harbour office."],
		["store_racks", 3, 0, 6, "The rows of racks in each store."],
		["plants", 0, ["the port's own", "none"], "The potted plants round the port."],
	]],
]

const HALL_H := CosmosStation.PORT_CEIL - CosmosStation.PORT_FLOOR   # the hall's height (33.6 m)
const ROOM_H := 7.5             # the concourse's and the rooms' ceilings
const CONC := 12.0              # the concourse's depth
const ROOM_W := 24.0            # a room's width (about)
## [label, the Station Menu's tab, the room it's in] (StationMenu.TABS)
const TERMINALS := [["Market", 1, "services"], ["Outfitting", 2, "services"], ["Shipyard", 3, "services"], ["Designer", 4, "services"],
	["Reputation", 6, "services"], ["Missions", 8, "offices"], ["Workshop", 0, "hall"], ["Salvage", 5, "stores"]]
## Each service's display
const DISPLAYS := {"Market": EmpireKit.SCR.MARKET, "Outfitting": EmpireKit.SCR.OUTFITTING, "Shipyard": EmpireKit.SCR.SHIPYARD, "Designer": EmpireKit.SCR.DESIGNER,
	"Reputation": EmpireKit.SCR.REPUTATION, "Missions": EmpireKit.SCR.MISSIONS, "Workshop": EmpireKit.SCR.WORKSHOP, "Salvage": EmpireKit.SCR.SALVAGE}
const SOFT := preload("res://scripts/world/looks/soft_form.gd")
## (the rooms' kinds, outward from the middle room)
const KINDS := ["services", "bar", "offices", "lounge", "stores", "lounge", "bar", "offices", "stores", "lounge"]   # (outward from the middle)
const ROOM_NAMES := {"services": "Services", "bar": "Bar", "offices": "Harbour office", "lounge": "Lounge", "stores": "Stores"}


## The look of a port `emp`, its platform `pd` x `pw` m, the lifts' `holes` ([[z, size]]), `props` its
## properties' values (AssetProps.values - its station's and its own; none: the port as the game makes it):
## its layout and mesh at once (Morpheas; any thread).
static func build(seed: int, params: Dictionary) -> Port:
	var port := plan(str(params.get("emp", "")), float(params.get("pd", 160.0)) * 0.5, float(params.get("pw", 350.0)) * 0.5, params.get("props", {}))
	port.split = bool(params.get("split", false))
	port.base = str(params.get("base", port.base))
	port.make(params.get("holes", [[0.0, CosmosStation.PAD_SMALL]]), seed)
	return port


## A port's layout: H half its platform's depth, W half its width (the walls, the rooms, the terminals); `props`
## its properties' values (Morpheas).
static func plan(emp: String, H: float, W: float, props: Dictionary = {}) -> Port:
	var port := Port.new()
	port.emp = emp
	port.H = H
	port.W = W
	port.P = props
	var k := func(key: String) -> float: return float(props.get(key, 1.0))
	port.hall_h = HALL_H if k.call("dock_headroom") == 1.0 else (CosmosStation.PORT_CEIL - CosmosStation.PORT_FLOOR) * k.call("dock_headroom")   # (as deep as the station's lifts go)
	port.room_h = ROOM_H * k.call("room_height")
	port.conc = CONC * k.call("concourse_depth")
	port.room_w = ROOM_W * k.call("room_width")
	port.xi = -H + CosmosStation.PORT_INSET * k.call("dock_inset")
	port.xa = H + 2.0
	port.xb = port.xa + 1.0 + port.conc
	port.xr = H + CosmosStation.PORT_ROOMS * k.call("dock_rooms")
	port.layout()
	return port


## (Morpheas, in parts) A Mesher that sends what's drawn to the part being made (`tag`): each a Mesher of its own.
class Split extends EmpireKit.Mesher:
	var tag := ""
	var by := {}

	func _of() -> EmpireKit.Mesher:
		if not by.has(tag):
			by[tag] = EmpireKit.Mesher.new()
		var o: EmpireKit.Mesher = by[tag]
		o.tone = tone
		return o

	func tri(a: Vector3, b: Vector3, c: Vector3, zone: int, inner: Vector3, uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], g := 0.0) -> void:
		_of().tri(a, b, c, zone, inner, uv, g)

	func tri_n(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, zone: int, uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], g := 0.0) -> void:
		_of().tri_n(a, b, c, na, nb, nc, zone, uv, g)

	# (whole shapes sent whole: quicker)
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, zone: int, inner: Vector3, g := 0.0) -> void:
		_of().quad(a, b, c, d, zone, inner, g)

	func quad_n(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, zone: int, g := 0.0) -> void:
		_of().quad_n(a, b, c, d, na, nb, nc, nd, zone, g)

	func box(size: Vector3, xf: Transform3D, zone: int) -> void:
		_of().box(size, xf, zone)

	func cyl(a: Vector3, b: Vector3, ra: float, rb: float, zone: int, seg := 12, caps := true, phase := 0.0) -> void:
		_of().cyl(a, b, ra, rb, zone, seg, caps, phase)

	func disc(mid: Vector3, normal: Vector3, up: Vector3, r: float, zone: int, seg := 32) -> void:
		_of().disc(mid, normal, up, r, zone, seg)


## A port: its layout (plan), its mesh (make).
class Port:
	var emp := ""
	var P := {}                     # its properties' values (Morpheas; none in the game)
	var hall_h := HALL_H            # the hall's height
	var room_h := ROOM_H            # the concourse's and the rooms' ceilings
	var conc := CONC                # the concourse's depth
	var room_w := ROOM_W            # a room's width (about)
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
	var mesh: ArrayMesh
	## (Morpheas) Built in parts: every object its own ("port#chair3", "lamps#panel7", "emblems#banner2"), on what it
	## stands on (a room's floor, the hall's deck - the adapter's "port#deck" - or the port's shell, `base`).
	var split := false
	var base := "port#1"
	var parts := {}                 # (split) part -> its arrays
	var joints: Array = []          # (split) [parent, part, at, dir, up]
	var _mm: Split
	var _stack: Array = []
	var _count := {}
	var _floor := "port#deck"       # (split) what the furniture being made stands on
	var _floors: Array = []         # (split) each room's floor part

	## The rooms, the walls' rects, the terminals' places - plain numbers.
	func layout() -> void:
		var n := maxi(4, int(W * 2.0 / room_w))
		var rw := W * 2.0 / n
		# (the kinds outward from the middle room)
		var order: Array = range(n)
		order.sort_custom(func(a, b): return absf(a - (n - 1) * 0.5) < absf(b - (n - 1) * 0.5))
		var kinds: Array = []
		kinds.resize(n)
		var ks: Array = KINDS
		if int(P.get("room_order", 0)) > 0:   # (one kind nearest the services hall)
			var pick: String = ["bar", "lounge", "offices", "stores"][int(P["room_order"]) - 1]
			ks = ["services"] + KINDS.slice(1).filter(func(x): return x == pick) + KINDS.slice(1).filter(func(x): return x != pick)
		for k in n:   # (one services hall - the terminals' - the rest cycling through the others)
			kinds[order[k]] = ks[k] if k < ks.size() else ks[1 + (k - 1) % (ks.size() - 1)]
		for r in n:
			var z0 := -W + r * rw
			rooms.append({"kind": kinds[r], "z0": z0, "z1": z0 + rw, "door": Vector3(xb + 0.3, 0, z0 + rw * 0.5), "name": ROOM_NAMES[kinds[r]]})
		# Where you can walk: the hall, the concourse, the rooms, the doors between (overlapping both sides).
		_walk.append([xi + 1.0, -W + 1.0, xa, W - 1.0, hall_h])
		_walk.append([xa + 1.0, -W + 0.5, xb, W - 0.5, room_h])
		for r in rooms:
			_walk.append([xb + 0.6, float(r["z0"]) + 0.3, xr, float(r["z1"]) - 0.3, room_h])
			var zc: float = r["door"].z
			_walk.append([xb - 3.0, zc - 1.6, xb + 4.0, zc + 1.6, room_h])
		for zc in doors_a():
			_walk.append([xa - 4.0, zc - 2.5, xa + 5.0, zc + 2.5, room_h])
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


	# --- The mesh (a worker's) -----------------------------------------------------------


	func make(holes: Array, seed: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var m := SEC.mesher("rooms#hall") if not split else EmpireKit.Mesher.new()
		if split:
			_mm = Split.new()
			_mm.tag = base
			m = _mm
		var bright := float(EmpireKit.look(emp)["marble"]) > 0.3
		var wall := EmpireKit.MAIN if bright else EmpireKit.IRON
		_hall(m, rng, holes, wall)
		SEC.part(m, "body")
		_walls(m, wall)
		for i in rooms.size():
			var r: Dictionary = rooms[i]
			SEC.part(m, "rooms#%s%d" % [str(r["kind"]), i])
			_floor = _floors[i] if split else ""
			match str(r["kind"]):
				"services": _services(m, r)
				"bar": _bar(m, rng, r)
				"lounge": _lounge(m, rng, r)
				"offices": _offices(m, rng, r)
				_: _stores(m, rng, r)
		SEC.part(m, "terminals")
		for t in terminals:
			_floor = base
			_terminal(m, t[4], t[3], DISPLAYS.get(t[0], EmpireKit.SCR.SYSTEMS))
		if not split:
			mesh = m.commit()
			if SEC.is_rec(m):
				var names := {"rooms#hall": "Hall", "body": "Walls", "terminals": "Terminals"}
				for i in rooms.size():
					names["rooms#%s%d" % [str(rooms[i]["kind"]), i]] = str(rooms[i]["name"])
				set_meta("ec_model", SEC.model("Port", [[m, {"names": names}]]))
		else:
			for id: String in _mm.by:
				parts[id] = (_mm.by[id] as EmpireKit.Mesher).commit().surface_get_arrays(0)   # (as the game's mesh holds them)
			_mm = null


	## (split) What's drawn next is a part of its own, "<kind>#<name><n>", standing on `parent` (its foot `at`; its
	## frame aslant - a flat piece has depth to shape); its id ("": not split). `_back` returns to the one before.
	func _obj(kind: String, name: String, at: Vector3, parent := "") -> String:
		if not split:
			return ""
		var n: int = _count.get(kind + name, 0)
		_count[kind + name] = n + 1
		var id := "%s#%s%d" % [kind, name, n]
		joints.append([parent if parent != "" else base, id, at, Vector3(0.37, 1.0, 0.61).normalized(), Vector3.BACK])
		_stack.append(_mm.tag)
		_mm.tag = id
		return id


	func _back() -> void:
		if split:
			_mm.tag = _stack.pop_back()


	## A box in the mesh, solid to the camera (and, `block`, to your feet).
	func _solid(m: EmpireKit.Mesher, size: Vector3, at: Vector3, zone: int, block := false) -> void:
		m.boxat(size, at, zone)
		_boxes.append([at, size * 0.5])
		if block:
			_blocks.append([at.x - size.x * 0.5, at.z - size.z * 0.5, at.x + size.x * 0.5, at.z + size.z * 0.5])


	func _furn(m: EmpireKit.Mesher, size: Vector3, at: Vector3, zone: int) -> void:   # (furniture: in the way of your feet, not the camera)
		m.boxat(size, at, zone)
		_blocks.append([at.x - size.x * 0.5, at.z - size.z * 0.5, at.x + size.x * 0.5, at.z + size.z * 0.5])


	## A wall across x (at x0..x1) along z from z0 to z1, `top` high, its gaps
	## [[z middle, half width, height]] and, `win`, a band of windows (y0, y1).
	func _wall_z(m: EmpireKit.Mesher, x0: float, x1: float, z0: float, z1: float, top: float, gaps: Array, zone: int, win := Vector2.ZERO) -> void:
		var gs := gaps.duplicate()
		gs.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		var x := (x0 + x1) * 0.5
		var t := x1 - x0
		var z := z0
		var seg := func(a: float, b: float) -> void:
			if b - a < 0.05:
				return
			if win.y > win.x:
				_solid(m, Vector3(t, win.x, b - a), Vector3(x, win.x * 0.5, (a + b) * 0.5), zone)
				_solid(m, Vector3(t, top - win.y, b - a), Vector3(x, (win.y + top) * 0.5, (a + b) * 0.5), zone)
				_glass.append([Vector3(x, (win.x + win.y) * 0.5, (a + b) * 0.5), Vector2(b - a, win.y - win.x), 0])
				_obj("port", "window", Vector3(x, win.x, (a + b) * 0.5), _mm.tag if split else "")
				m.boxat(Vector3(t + 0.3, 0.25, b - a), Vector3(x, win.x, (a + b) * 0.5), EmpireKit.STEEL)
				m.boxat(Vector3(t + 0.3, 0.25, b - a), Vector3(x, win.y, (a + b) * 0.5), EmpireKit.STEEL)
				var k := int((b - a) / 5.0)
				for q in range(1, k):
					m.boxat(Vector3(t + 0.2, win.y - win.x, 0.25), Vector3(x, (win.x + win.y) * 0.5, a + (b - a) * q / k), EmpireKit.STEEL)
				_back()
			else:
				_solid(m, Vector3(t, top, b - a), Vector3(x, top * 0.5, (a + b) * 0.5), zone)
		for g in gs:
			var a := float(g[0]) - float(g[1])
			var b := float(g[0]) + float(g[1])
			seg.call(z, a)
			_solid(m, Vector3(t, top - float(g[2]), b - a), Vector3(x, (float(g[2]) + top) * 0.5, (a + b) * 0.5), zone)
			# (its frame, a lit sill over it)
			_obj("port", "door", Vector3(x, 0, float(g[0])), _mm.tag if split else "")
			for e in [a, b]:
				m.boxat(Vector3(t + 0.4, float(g[2]), 0.35), Vector3(x, float(g[2]) * 0.5, e), EmpireKit.ACCENT)
			m.boxat(Vector3(t + 0.4, 0.35, b - a + 0.7), Vector3(x, float(g[2]) + 0.17, float(g[0])), EmpireKit.ACCENT)
			m.boxat(Vector3(t + 0.5, 0.12, b - a - 0.4), Vector3(x, float(g[2]) - 0.1, float(g[0])), EmpireKit.LAMP)
			_back()
			z = b
		seg.call(z, z1)


	## The concourse's and the rooms' walls, ceilings, floors, lamps; the doors.
	func _walls(m: EmpireKit.Mesher, wall: int) -> void:
		# The hall's wall: the doors to the concourse, windows onto the ships, its frieze high up.
		var ga: Array = []
		for zc in doors_a():
			ga.append([zc, 2.2 * float(P.get("door_width", 1.0)), 4.6])
		var hw := _obj("port", "hall_wall", Vector3(xa + 0.5, 0, 0))
		_wall_z(m, xa, xa + 1.0, -W, W, hall_h, ga, wall, Vector2(1.1, 6.2))
		_back()
		_obj("emblems", "frieze", Vector3(xa, 8.9, 0), hw)
		m.panel(Vector3(xa - 0.05, 10.0, 0), Vector3(0, 0, W), Vector3(0, -0.8, 0), EmpireKit.FRIEZE, Vector3(-1, 0, 0), 1.0)
		m.boxat(Vector3(0.3, 0.3, W * 2.0), Vector3(xa - 0.1, 9.05, 0), EmpireKit.GOLD)
		m.boxat(Vector3(0.3, 0.3, W * 2.0), Vector3(xa - 0.1, 10.95, 0), EmpireKit.GOLD)
		_back()
		_obj("emblems", "roundel", Vector3(xa, 12.4, 0), hw)
		m.cyl(Vector3(xa - 0.1, 21.0, 0), Vector3(xa - 0.8, 21.0, 0), 8.6, 8.6, EmpireKit.GOLD, 40)
		m.disc(Vector3(xa - 0.85, 21.0, 0), Vector3(-1, 0, 0), Vector3.UP, 8.0, EmpireKit.ROUNDEL, 48)
		_back()
		for z in [-W * 0.55, W * 0.55]:
			_obj("emblems", "banner", Vector3(xa - 0.7, 30.5, z), hw)
			m.panel(Vector3(xa - 0.7, 22.0, z), Vector3(0, 0, 4.0), Vector3(0, -8.5, 0), EmpireKit.BANNER, Vector3(-1, 0, 0))   # (hung clear of the wall's blocks: 0.1 m off, they cut through it)
			_back()
		# The concourse's wall to the rooms: a door into each.
		var gb: Array = []
		for r in rooms:
			gb.append([float(r["door"].z), 1.6 * float(P.get("door_width", 1.0)), 3.4])
		_obj("port", "room_wall", Vector3(xb + 0.3, 0, 0))
		_wall_z(m, xb, xb + 0.6, -W, W, room_h, gb, EmpireKit.MAIN)
		_back()
		# The partitions between the rooms.
		for r in rooms.slice(1):
			_obj("port", "partition", Vector3((xb + xr) * 0.5, 0, float(r["z0"])))
			_solid(m, Vector3(xr - xb, room_h, 0.6), Vector3((xb + xr) * 0.5, room_h * 0.5, float(r["z0"])), EmpireKit.MAIN)
			_back()
		# The ceiling over the concourse and the rooms, its lamps; the floor's carpet / tiles; the concourse's light line.
		var ceil := _obj("port", "ceiling", Vector3((xa + xr) * 0.5, room_h, 0))
		_solid(m, Vector3(xr - xa, 0.5, W * 2.0), Vector3((xa + xr) * 0.5, room_h + 0.25, 0), EmpireKit.IRON)
		_back()
		_obj("lamps", "concourse_line", Vector3(xa + 1.0 + conc * 0.5, room_h, 0), ceil)
		m.boxat(Vector3(0.5, 0.06, W * 2.0 - 2.0), Vector3(xa + 1.0 + conc * 0.5, room_h - 0.03, 0), EmpireKit.LAMP)
		_back()
		var cf := _obj("port", "concourse_floor", Vector3(xa + 1.0 + conc * 0.5, 0, 0))
		m.boxat(Vector3(conc, 0.04, W * 2.0), Vector3(xa + 1.0 + conc * 0.5, 0.02, 0), EmpireKit.STEEL)
		_back()
		for r in rooms:
			var zc: float = r["door"].z
			var z0: float = r["z0"]
			var z1: float = r["z1"]
			var x := xb + 3.0
			_obj("lamps", "room_lights", Vector3((xb + xr) * 0.5, room_h, zc), ceil)
			while x < xr - 2.0:   # (lamp strips across the ceiling, coffers between)
				m.boxat(Vector3(0.25, 0.06, (z1 - z0) - 5.0), Vector3(x, room_h - 0.03, zc), EmpireKit.LAMP)
				m.boxat(Vector3(0.5, 0.35, (z1 - z0) - 0.6), Vector3(x + 2.5, room_h - 0.17, zc), EmpireKit.MAIN)
				x += 5.0
			_back()
			_floors.append(_obj("port", "floor", Vector3((xb + xr) * 0.5 + 0.3, 0, zc)))
			m.boxat(Vector3(xr - xb - 1.2, 0.04, z1 - z0 - 1.2), Vector3((xb + xr) * 0.5 + 0.3, 0.02, zc), EmpireKit.MAIN if r["kind"] != "stores" else EmpireKit.STEEL)
			_back()
			# (the walls panelled: a dado of the accent, pilasters with gold heads, a lit cornice)
			for sz in [-1.0, 1.0]:
				var wz := (z0 + 0.32) if sz < 0 else (z1 - 0.32)
				_obj("port", "panelling", Vector3((xb + xr) * 0.5 + 0.3, 0, wz))
				m.boxat(Vector3(xr - xb - 0.6, 1.1, 0.08), Vector3((xb + xr) * 0.5 + 0.3, 0.55, wz - sz * 0.04), EmpireKit.ACCENT)
				m.boxat(Vector3(xr - xb - 0.6, 0.08, 0.14), Vector3((xb + xr) * 0.5 + 0.3, 1.12, wz - sz * 0.06), EmpireKit.GOLD)
				m.boxat(Vector3(xr - xb - 0.6, 0.12, 0.1), Vector3((xb + xr) * 0.5 + 0.3, room_h - 0.5, wz - sz * 0.05), EmpireKit.LAMP)
				var px := xb + 4.0
				while px < xr - 1.0:
					m.boxat(Vector3(0.45, room_h - 0.6, 0.22), Vector3(px, (room_h - 0.6) * 0.5, wz - sz * 0.11), EmpireKit.MAIN)
					m.boxat(Vector3(0.6, 0.3, 0.3), Vector3(px, room_h - 0.75, wz - sz * 0.15), EmpireKit.GOLD)
					px += 4.0
				_back()
			# (the window wall's sill and its lamps, the room's frieze over the door)
			_obj("port", "sill", Vector3(xr - 0.3, 0, zc))
			m.boxat(Vector3(0.6, 1.3, z1 - z0 - 0.6), Vector3(xr - 0.3, 0.65, zc), EmpireKit.MAIN)
			_back()
			_obj("emblems", "frieze", Vector3(xb + 0.6, room_h - 1.55, zc))
			m.panel(Vector3(xb + 0.65, room_h - 1.1, zc), Vector3(0, 0, (z1 - z0) * 0.5 - 0.5), Vector3(0, -0.45, 0), EmpireKit.FRIEZE, Vector3(1, 0, 0), 1.0)
			_back()
			_lamps.append([Vector3((xb + xr) * 0.5, room_h - 1.2, zc), str(r["kind"])])
		# (the concourse: benches between the doors, plants)
		for i in rooms.size():
			var z: float = rooms[i]["z0"]
			if i > 0:
				_obj("port", "bench", Vector3(xb - 1.0, 0, z), cf)
				_furn(m, Vector3(1.0, 0.45, 4.0), Vector3(xb - 1.2, 0.22, z), EmpireKit.LEATHER)
				m.boxat(Vector3(0.3, 0.8, 4.0), Vector3(xb - 0.55, 0.6, z), EmpireKit.LEATHER)
				_back()
				_floor = cf
				_plant(m, Vector3(xb - 1.2, 0, z + 3.2))
		_lamps.append([Vector3(xa + 5.0, room_h - 1.0, -W * 0.5), "concourse"])
		_lamps.append([Vector3(xa + 5.0, room_h - 1.0, W * 0.5), "concourse"])


	## The hall: the lifts' rings of light (the pads), pillars down its inner wall
	## and its ends, its frieze, banners, stacks of crates, a gantry crane, lamp
	## panels overhead, lines of light on the deck.
	func _hall(m: EmpireKit.Mesher, rng: RandomNumberGenerator, holes: Array, wall: int) -> void:
		var columns := emp in ["athens", "ionia", "cyclades"] if int(P.get("pillar_style", 0)) == 0 else int(P["pillar_style"]) == 1
		var shaft := EmpireKit.ACCENT if emp == "ionia" else EmpireKit.MAIN
		var pillar := func(at: Vector3) -> void:
			_obj("port", "pillar", at, "port#deck")
			if columns:
				m.boxat(Vector3(3.4, 1.2, 3.4), at + Vector3(0, 0.6, 0), EmpireKit.MAIN)
				m.cyl(at + Vector3(0, 1.2, 0), at + Vector3(0, hall_h - 2.2, 0), 1.25, 1.05, shaft, 14, false)
				m.boxat(Vector3(3.6, 0.9, 3.6), at + Vector3(0, hall_h - 1.75, 0), EmpireKit.GOLD if emp != "cyclades" else EmpireKit.MAIN)
				m.boxat(Vector3(3.0, 1.3, 3.0), at + Vector3(0, hall_h - 0.65, 0), EmpireKit.MAIN)
			else:
				m.boxat(Vector3(2.6, hall_h, 2.4), at + Vector3(0, hall_h * 0.5, 0), EmpireKit.MAIN)
				if emp in ["sparta", "mycenae"]:
					m.boxat(Vector3(2.7, 0.6, 2.5), at + Vector3(0, hall_h * 0.72, 0), EmpireKit.GOLD)
					m.boxat(Vector3(2.7, 2.4, 2.5), at + Vector3(0, 1.2, 0), EmpireKit.ACCENT)
			_back()
			var px := 1.75 if columns else 1.35   # (as built: a column's plinth, or a pier and its band)
			var pz := 1.75 if columns else 1.25
			_blocks.append([at.x - px, at.z - pz, at.x + px, at.z + pz])
		# (open: a port on a hall's floor - the Minoans' palace: no walls, pillars, roof or crane of its own; its pads'
		# rings, the lines on its floor, its wall to the concourse and the rooms - CosmosStation.port_floor)
		var open := float(P.get("open_hall", 0.0)) > 0.0
		var nz := int(W * 2.0 / (16.0 * float(P.get("hall_pillars", 1.0)))) if not open else 0
		for k in nz:
			var z := -W + 8.0 + k * (W * 2.0 - 16.0) / maxf(nz - 1, 1)
			pillar.call(Vector3(xi + 1.6, 0, z))
			_obj("lamps", "strip", Vector3(xi + 3.0, 3.0, z))
			m.boxat(Vector3(0.25, hall_h - 6.0, 0.2), Vector3(xi + 3.0, hall_h * 0.5, z), EmpireKit.LAMP)
			_back()
		for sz in ([-1.0, 1.0] if not open else []):
			var nx := int(H * 2.0 / (18.0 * float(P.get("hall_pillars", 1.0))))
			for k in nx:
				var x := xi + 12.0 + k * (H * 2.0 - 16.0) / maxf(nx, 1)
				pillar.call(Vector3(x, 0, sz * (W - 1.6)))
			var sw := _obj("port", "side_wall", Vector3((xi + xa) * 0.5, 0, sz * (W - 0.3)))
			m.boxat(Vector3(xa - xi, 8.0, 0.6), Vector3((xi + xa) * 0.5, 4.0, sz * (W - 0.3)), wall)
			_back()
			_obj("emblems", "frieze", Vector3(1.0, 8.3, sz * (W - 0.6)), sw)
			m.panel(Vector3(1.0, 9.0, sz * (W - 0.64)), Vector3(H, 0, 0), Vector3(0, -0.7, 0), EmpireKit.FRIEZE, Vector3(0, 0, -sz), 1.0)
			_back()
			for bx in [-H * 0.4, H * 0.4]:
				_banner(m, Vector3(bx, hall_h * 0.62, sz * (W - 1.0)), Vector3(3.5, 0, 0), 7.5, Vector3(0, 0, -sz))
		# (the inner wall's foot, its frieze and banners between the pillars)
		if not open:
			var iw := _obj("port", "inner_wall", Vector3(xi + 0.3, 0, 0))
			m.boxat(Vector3(0.6, 8.0, W * 2.0), Vector3(xi + 0.3, 4.0, 0), wall)
			_back()
			_obj("emblems", "frieze", Vector3(xi + 0.6, 8.3, 0), iw)
			m.panel(Vector3(xi + 0.64, 9.0, 0), Vector3(0, 0, W), Vector3(0, -0.7, 0), EmpireKit.FRIEZE, Vector3(1, 0, 0), 1.0)
			_back()
		for k in range(1, nz, 3):
			var z := -W + 16.0 + k * (W * 2.0 - 16.0) / maxf(nz - 1, 1)
			_banner(m, Vector3(xi + 1.0, hall_h * 0.6, z), Vector3(0, 0, 3.0), 6.5, Vector3(1, 0, 0))
		# The pads' lifts: rings of light round each, hazard stripes, the deck's light lines between.
		var spots: Array = []
		for h in holes:
			var zc := float(h[0])
			var s := float(h[1]) * 0.5 + 1.5
			var seg := 48
			var rw := 0.3 * float(P.get("lift_rings", 1.0))
			_obj("lamps", "lift_ring", Vector3(s + 1.0, 0.0, zc), "port#deck")
			for e in (seg if rw > 0.0 else 0):
				var a0 := TAU * e / seg
				var a1 := TAU * (e + 1) / seg
				for r in [s + 1.0, s + 2.2]:
					var p0 := Vector3(cos(a0) * r, 0.04, zc + sin(a0) * r)
					var p1 := Vector3(cos(a1) * r, 0.04, zc + sin(a1) * r)
					m.boxat(Vector3(rw, 0.08, p0.distance_to(p1) + 0.05), (p0 + p1) * 0.5, EmpireKit.LAMP, atan2(p1.x - p0.x, p1.z - p0.z))
			_back()
			_obj("port", "hazard", Vector3(0, 0, zc), "port#deck")
			var q := s * 0.68   # (the hazard square inside the rings: its corners clear of them)
			for e in [[Vector3(q * 2.0, 0.05, 1.0), Vector3(0, 0.025, zc + q)], [Vector3(q * 2.0, 0.05, 1.0), Vector3(0, 0.025, zc - q)],
					[Vector3(1.0, 0.05, q * 2.0), Vector3(q, 0.025, zc)], [Vector3(1.0, 0.05, q * 2.0), Vector3(-q, 0.025, zc)]]:
				m.boxat(e[0], e[1], EmpireKit.HAZARD)
			_back()
			spots.append([zc, s + 3.0])
		for x in [xi + 8.0, xa - 6.0]:
			_obj("lamps", "deck_line", Vector3(x, 0, 0), "port#deck")
			m.boxat(Vector3(0.3, 0.06, W * 1.9), Vector3(x, 0.03, 0), EmpireKit.LAMP)
			_back()
		# Lamp panels overhead (under the port's roof), round the shafts.
		var lg := 30.0 * float(P.get("hall_lamps", 1.0))
		for i in (int(H * 2.0 / lg) if not open else 0):
			for j in int(W * 2.0 / lg):
				var at := Vector3(xi + lg * 0.5 + i * lg, hall_h - 0.3, -W + lg * 0.5 + j * lg)
				var clear := true
				for sp in spots:
					if absf(at.x) < float(sp[1]) and absf(at.z - float(sp[0])) < float(sp[1]):
						clear = false
				if clear:
					_obj("lamps", "panel", at + Vector3(0, 0.15, 0))
					m.boxat(Vector3(16.0, 0.3, 3.5), at, EmpireKit.LAMP)
					_back()
		# Crates: stacks along the walls, out of the lifts' way and the doors' - none by default (the cargo's in the
		# warehouse): their places the dock hands'.
		var hall_spots: Array = []
		var stack := int(P.get("crate_height", 3))
		for k in int(P.get("hall_crates", 60)):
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
			hall_spots.append([at + Vector3(-2.5, 0, 0), -PI * 0.5])
			var high := rng.randi_range(1, stack)
			if int(P.get("hall_crate_stacks", 0)) == 0:
				continue   # (no cargo left in the open: only the dock hands' places)
			var under := {}   # (split: each crate a part of its own, on the one under it)
			for hh in high:
				for j in w:
					var cp := at + Basis(Vector3.UP, yaw) * Vector3(j * 2.6, hh * 2.2, 0)
					under[j] = _obj("port", "crate", cp, under.get(j, "port#deck"))
					EmpireKit.crate(m, cp, Vector3(2.4, 2.1, 2.6), (k + hh + j) % 4 == 0, yaw)
					_back()
			for j in w:   # (each column of crates solid as it stands: its turned footprint, nothing round it)
				var cc: Vector3 = at + Basis(Vector3.UP, yaw) * Vector3(j * 2.6, 0, 0)
				var hx := 1.24 * absf(cos(yaw)) + 1.34 * absf(sin(yaw))
				var hz := 1.24 * absf(sin(yaw)) + 1.34 * absf(cos(yaw))
				_blocks.append([cc.x - hx, cc.z - hz, cc.x + hx, cc.z + hz])
		_spots["hall"] = hall_spots
		_spots["pads"] = spots
		# The gantry crane: a beam across the hall on rails, a crate on its hook.
		var cranes: Array = [[-H * 0.55], [], [-H * 0.55, H * 0.2]][int(P.get("hall_crane", 0))] if not open else []
		var rails: Array = []
		for sx in ([-1.0, 1.0] if not cranes.is_empty() else []):
			rails.append(_obj("port", "crane_rail", Vector3((xi + xa) * 0.5, hall_h - 3.3, sx * (W - 8.0))))
			m.boxat(Vector3(xa - xi - 4.0, 1.4, 1.6), Vector3((xi + xa) * 0.5, hall_h - 4.0, sx * (W - 8.0)), EmpireKit.IRON)
			_back()
		for cx: float in cranes:
			var cr := _obj("port", "crane", Vector3(cx, hall_h - 4.3, -W + 7.0), rails[0] if not rails.is_empty() else "")
			m.boxat(Vector3(2.4, 2.2, W * 2.0 - 14.0), Vector3(cx, hall_h - 5.4, 0), EmpireKit.ACCENT)
			var ho := _obj("port", "hoist", Vector3(cx, hall_h - 6.5, W * 0.3), cr)
			m.boxat(Vector3(4.0, 2.0, 4.0), Vector3(cx, hall_h - 7.4, W * 0.3), EmpireKit.IRON)
			for dz in [-0.8, 0.8]:
				m.cyl(Vector3(cx, hall_h - 8.4, W * 0.3 + dz), Vector3(cx, 9.2, W * 0.3 + dz), 0.08, 0.08, EmpireKit.STEEL, 4, false)
			_obj("port", "hook_crate", Vector3(cx, 9.2, W * 0.3), ho)
			EmpireKit.crate(m, Vector3(cx, 7.0, W * 0.3), Vector3(3.0, 2.2, 4.2))
			_back()
			_back()
			_back()


	## A terminal (`at` its foot, facing `yaw`; `what` its service's display): a turned pedestal, a sloped deck of lit keys,
	## and over it one display bent round you - the service's own in the middle, two smaller beside it - in a thin rounded
	## frame, its shell's back plain, a line of light along its top.
	func _terminal(m: EmpireKit.Mesher, at: Vector3, yaw: float, what := EmpireKit.SCR.SYSTEMS) -> void:
		_obj("port", "terminal", at, _floor)
		var b := Basis(Vector3.UP, yaw)
		var p := func(v: Vector3) -> Vector3: return at + b * v
		SOFT.turned(m, p.call(Vector3(0, 0, 0.12)), [[0.0, 0.62], [0.06, 0.6], [0.12, 0.5], [0.14, 0.49], [0.5, 0.33], [0.9, 0.42], [1.04, 0.6]],
			[EmpireKit.STEEL, EmpireKit.IRON, EmpireKit.LAMP, EmpireKit.IRON, EmpireKit.IRON, EmpireKit.STEEL])
		var bend := func(a: float, y: float, r: float) -> Vector3:   # (`a` rad round you, `r` m out from its bend's middle)
			return p.call(Vector3(sin(a) * r, y, -2.3 + cos(a) * r))
		_bent(m, bend, -0.3, 0.3, [1.02, 1.95], [1.22, 2.42], EmpireKit.IRON, 0.0, 0.05)   # (the deck, its keys on it)
		_bent(m, bend, -0.28, 0.28, [1.055, 1.99], [1.235, 2.38], EmpireKit.SCREEN, EmpireKit.scr(EmpireKit.SCR.KEYS))
		for s: Array in [[-0.39, 0.39, 1.42, 2.74, what], [-0.73, -0.42, 1.62, 2.52, EmpireKit.SCR.LOG], [0.42, 0.73, 1.62, 2.52, EmpireKit.SCR.FLOWS]]:
			_bent(m, bend, s[0], s[1], [s[2], 2.6], [s[3], 2.66], EmpireKit.SCREEN, EmpireKit.scr(s[4]))
			_bent(m, bend, s[0] - 0.01, s[1] + 0.01, [float(s[2]) - 0.03, 2.62], [float(s[3]) + 0.03, 2.68], EmpireKit.IRON, 0.0, 0.07)
			var rim: Array = []   # (its frame: a thin tube round it)
			for k in 4:
				rim.append(bend.call(lerpf(s[0], s[1], k / 3.0), s[2] - 0.02, 2.6))
			for k in 4:
				rim.append(bend.call(lerpf(s[1], s[0], k / 3.0), s[3] + 0.02, 2.66))
			rim.append(rim[0])
			for e in [[0, 4], [3, 5], [4, 8], [7, 9]]:
				SOFT.tube(m, rim.slice(e[0], e[1]), 0.026, EmpireKit.STEEL, 6, 2)
		var brow: Array = []
		var glow: Array = []
		for k in 5:
			var a := lerpf(-0.41, 0.41, k / 4.0)
			brow.append(bend.call(a, 2.87 + 0.05 * cos(a * 3.6), 2.72))
			glow.append(bend.call(a, 2.79, 2.63))
		SOFT.tube(m, brow, [0.03, 0.075, 0.085, 0.075, 0.03], EmpireKit.ACCENT, 8, 2)
		SOFT.tube(m, glow, 0.014, EmpireKit.LAMP, 5, 2)
		for sx in [-1.0, 1.0]:   # (its arms, up from the pedestal behind the displays)
			SOFT.tube(m, [p.call(Vector3(sx * 0.22, 0.98, 0.3)), p.call(Vector3(sx * 0.4, 1.45, 0.5)), p.call(Vector3(sx * 0.6, 1.95, 0.33))], [0.06, 0.05, 0.04], EmpireKit.STEEL, 7, 2)
			for y in [1.85, 2.25]:   # (the hinges to the one beside it)
				SOFT.tube(m, [bend.call(sx * 0.36, y, 2.68), bend.call(sx * 0.405, y, 2.72), bend.call(sx * 0.45, y, 2.68)], 0.022, EmpireKit.STEEL, 6, 2)
		_back()
		var hx := absf(b.x.x) * 1.25 + absf(b.z.x) * 0.55   # (its footprint, turned)
		var hz := absf(b.x.z) * 1.25 + absf(b.z.z) * 0.55
		_blocks.append([at.x - hx, at.z - hz, at.x + hx, at.z + hz])


	## A plate bent round you from angle `a0` to `a1` (`bend`: angle, height, distance -> place), from `lo` to `hi` ([height,
	## distance] each); `thick`: its back and its edges too, that far behind.
	func _bent(m: EmpireKit.Mesher, bend: Callable, a0: float, a1: float, lo: Array, hi: Array, zone: int, g := 0.0, thick := 0.0) -> void:
		var n := maxi(2, int(ceilf((a1 - a0) / 0.13)))
		var out := func(a: float, h: Array, back: float) -> Vector3: return bend.call(a, h[0], float(h[1]) + back)
		for i in n:
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var a := lerpf(a0, a1, u0)
			var c := lerpf(a0, a1, u1)
			var q := [out.call(a, hi, 0.0), out.call(c, hi, 0.0), out.call(c, lo, 0.0), out.call(a, lo, 0.0)]
			var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
			var away: Vector3 = mid - (bend.call((a + c) * 0.5, (float(lo[0]) + float(hi[0])) * 0.5, 0.0) as Vector3)
			var up: Vector3 = (q[0] as Vector3) - q[3]
			var nrm: Vector3 = ((q[1] as Vector3) - q[0]).cross(up).normalized()
			if nrm.dot(away) > 0.0 and absf(nrm.y) < 0.8 or absf(nrm.y) >= 0.8 and nrm.y < 0.0:
				nrm = -nrm
			var inner := mid - nrm   # (behind its lit side: towards you, or up)
			m.tri(q[0], q[1], q[2], zone, inner, [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1)], g)
			m.tri(q[0], q[2], q[3], zone, inner, [Vector2(u0, 0), Vector2(u1, 1), Vector2(u0, 1)], g)
			if thick > 0.0:
				var r := q.map(func(v: Vector3) -> Vector3: return v - nrm * thick)
				var core := mid - nrm * thick * 0.5
				m.quad(r[0], r[1], r[2], r[3], zone, core)
				m.quad(q[0], q[1], r[1], r[0], zone, core)
				m.quad(q[3], q[2], r[2], r[3], zone, core)
				if i == 0:
					m.quad(q[0], q[3], r[3], r[0], zone, core)
				if i == n - 1:
					m.quad(q[1], q[2], r[2], r[1], zone, core)


	## A banner hung on a wall: its middle `mid`, half its width `right`, half its length `drop` (x "hall_banners":
	## longer or shorter, hung from the same top).
	func _banner(m: EmpireKit.Mesher, mid: Vector3, right: Vector3, drop: float, facing: Vector3) -> void:
		var k := float(P.get("hall_banners", 1.0))
		if k == 0.0:
			return
		_obj("emblems", "banner", mid + Vector3(0, drop, 0))
		if k == 1.0:   # (the very same as ever)
			m.panel(mid, right, Vector3(0, -drop, 0), EmpireKit.BANNER, facing)
		else:
			m.panel(mid + Vector3(0, drop - drop * k, 0), right, Vector3(0, -drop * k, 0), EmpireKit.BANNER, facing)
		_back()


	func _plant(m: EmpireKit.Mesher, at: Vector3) -> void:
		if int(P.get("plants", 0)) == 1:
			return
		_obj("port", "plant", at, _floor)
		m.cyl(at, at + Vector3(0, 0.9, 0), 0.45, 0.55, EmpireKit.MAIN, 10)
		m.cyl(at + Vector3(0, 0.9, 0), at + Vector3(0, 1.0, 0), 0.5, 0.5, EmpireKit.GOLD, 10)
		for k in 7:
			var a := TAU * k / 7.0
			var tip := at + Vector3(cos(a) * 0.75, 1.9 + (k % 3) * 0.25, sin(a) * 0.75)
			m.cyl(at + Vector3(0, 0.95, 0), tip, 0.12, 0.03, EmpireKit.LEAVES, 4, false)
		_back()
		_blocks.append([at.x - 0.6, at.z - 0.6, at.x + 0.6, at.z + 0.6])
		_boxes.append([at + Vector3(0, 1.2, 0), Vector3(0.75, 1.2, 0.75)])   # (the camera stops short of it)


	func _room_spots(kind: String, list: Array) -> void:
		if not _spots.has(kind):
			_spots[kind] = []
		_spots[kind].append_array(list)


	## The services hall: its terminals (placed in _layout), benches down the
	## middle, the empire's emblem in the floor, a sign of the services over the window.
	func _services(m: EmpireKit.Mesher, r: Dictionary) -> void:
		var zc: float = r["door"].z
		for q in 2:
			var x := xb + 9.0 + q * 9.0
			_obj("port", "bench", Vector3(x, 0, zc), _floor)
			_furn(m, Vector3(5.0, 0.45, 1.0), Vector3(x, 0.22, zc), EmpireKit.LEATHER)
			m.boxat(Vector3(5.0, 0.1, 0.2), Vector3(x, 0.5, zc), EmpireKit.STEEL)
			_back()
		_obj("emblems", "floor_emblem", Vector3(xb + 13.5, 0, zc), _floor)
		m.disc(Vector3(xb + 13.5, 0.09, zc), Vector3.UP, Vector3(1, 0, 0), 3.2, EmpireKit.ROUNDEL, 40)
		m.cyl(Vector3(xb + 13.5, 0.0, zc), Vector3(xb + 13.5, 0.075, zc), 3.6, 3.6, EmpireKit.GOLD, 40)   # (proud of the floor: not in its plane)
		_back()
		_plant(m, Vector3(xr - 2.0, 0, float(r["z0"]) + 2.0))
		_plant(m, Vector3(xr - 2.0, 0, float(r["z1"]) - 2.0))
		_room_spots("services", [[Vector3(xb + 6.0, 0, zc - 3.0), 0.0], [Vector3(xr - 4.0, 0, zc + 2.0), -PI * 0.5], [Vector3(xb + 20.0, 0, zc - 2.0), PI]])


	## A seat: `at` the floor under its middle, facing `f` (the way the one in it
	## looks); kind "sit" (a chair, an armchair: seat 0.46 m) or "stool" (0.80 m).
	func _seat(at: Vector3, f: Vector3, kind: String) -> void:
		var g := Vector3(f.x, 0, f.z).normalized()
		seats.append({"at": at, "yaw": atan2(-g.x, -g.z), "face": g, "kind": kind, "who": null})


	## A chair facing `f`: four legs, a cushioned seat, a back of two posts and a
	## padded panel - wood and leather.
	func _chair(m: EmpireKit.Mesher, at: Vector3, f: Vector3) -> void:
		_obj("port", "chair", at, _floor)
		var b := Basis(Vector3.UP, atan2(-f.x, -f.z))   # (its -z the way it faces; its back +z)
		var p := func(v: Vector3) -> Vector3: return at + b * v
		for sx in [-0.2, 0.2]:
			for sz in [-0.2, 0.2]:
				m.cyl(p.call(Vector3(sx, 0, sz)), p.call(Vector3(sx, 0.4, sz)), 0.022, 0.026, EmpireKit.WOOD, 6)
		ShipInteriorLook.soft(m, Vector3(0.48, 0.04, 0.46), Transform3D(b, p.call(Vector3(0, 0.41, 0))), EmpireKit.WOOD, 0.03)
		ShipInteriorLook.soft(m, Vector3(0.46, 0.12, 0.44), Transform3D(b, p.call(Vector3(0, 0.34, 0))), EmpireKit.WOOD, 0.03)   # (its seat rail, round under it)
		ShipInteriorLook.soft(m, Vector3(0.44, 0.04, 0.42), Transform3D(b, p.call(Vector3(0, 0.445, -0.01))), EmpireKit.ACCENT, 0.03)
		for sx in [-0.2, 0.2]:
			m.cyl(p.call(Vector3(sx, 0.43, 0.22)), p.call(Vector3(sx, 0.98, 0.25)), 0.022, 0.02, EmpireKit.WOOD, 6)
		ShipInteriorLook.soft(m, Vector3(0.42, 0.34, 0.04), Transform3D(b * Basis(Vector3.RIGHT, -0.06), p.call(Vector3(0, 0.74, 0.24))), EmpireKit.ACCENT, 0.03)
		ShipInteriorLook.soft(m, Vector3(0.46, 0.05, 0.05), Transform3D(b, p.call(Vector3(0, 0.97, 0.25))), EmpireKit.WOOD, 0.03)
		_back()
		_blocks.append([at.x - 0.32, at.z - 0.32, at.x + 0.32, at.z + 0.32])
		_seat(at, f, "sit")


	## A deep armchair facing `f`: a leather body, arms, a raked back.
	func _armchair(m: EmpireKit.Mesher, at: Vector3, f: Vector3) -> void:
		_obj("port", "armchair", at, _floor)
		var b := Basis(Vector3.UP, atan2(-f.x, -f.z))
		var p := func(v: Vector3) -> Vector3: return at + b * v
		ShipInteriorLook.soft(m, Vector3(0.78, 0.3, 0.74), Transform3D(b, p.call(Vector3(0, 0.2, 0.02))), EmpireKit.ACCENT, 0.045)
		ShipInteriorLook.soft(m, Vector3(0.6, 0.1, 0.6), Transform3D(b, p.call(Vector3(0, 0.41, -0.02))), EmpireKit.ACCENT, 0.045)
		for sx in [-0.34, 0.34]:
			ShipInteriorLook.soft(m, Vector3(0.12, 0.62, 0.74), Transform3D(b, p.call(Vector3(sx, 0.31, 0.02))), EmpireKit.ACCENT, 0.045)
		ShipInteriorLook.soft(m, Vector3(0.78, 0.6, 0.14), Transform3D(b * Basis(Vector3.RIGHT, -0.12), p.call(Vector3(0, 0.72, 0.36))), EmpireKit.ACCENT, 0.045)
		for sx in [-0.32, 0.32]:
			for sz in [-0.3, 0.34]:
				m.cyl(p.call(Vector3(sx, 0, sz)), p.call(Vector3(sx, 0.06, sz)), 0.03, 0.03, EmpireKit.GOLD, 6)
		_back()
		_blocks.append([at.x - 0.46, at.z - 0.46, at.x + 0.46, at.z + 0.46])
		_seat(at, f, "sit")


	## A bar stool facing `f`: a weighted foot, a column, a foot ring, a cushion at 0.80 m.
	func _stool(m: EmpireKit.Mesher, at: Vector3, f: Vector3) -> void:
		_obj("port", "stool", at, _floor)
		m.cyl(at, at + Vector3(0, 0.03, 0), 0.24, 0.26, EmpireKit.STEEL, 14)
		m.cyl(at + Vector3(0, 0.03, 0), at + Vector3(0, 0.74, 0), 0.04, 0.04, EmpireKit.STEEL, 8)
		for e in 10:   # (its foot ring)
			var a0 := TAU * e / 10.0
			var a1 := TAU * (e + 1) / 10.0
			m.cyl(at + Vector3(cos(a0) * 0.2, 0.3, sin(a0) * 0.2), at + Vector3(cos(a1) * 0.2, 0.3, sin(a1) * 0.2), 0.012, 0.012, EmpireKit.STEEL, 4, false)
		m.cyl(at + Vector3(0, 0.74, 0), at + Vector3(0, 0.76, 0), 0.2, 0.2, EmpireKit.WOOD, 14)
		m.cyl(at + Vector3(0, 0.76, 0), at + Vector3(0, 0.80, 0), 0.19, 0.18, EmpireKit.ACCENT, 14)
		_back()
		_blocks.append([at.x - 0.25, at.z - 0.25, at.x + 0.25, at.z + 0.25])
		_seat(at, f, "stool")


	## A round table on a pedestal: a weighted foot, a column, a wooden top with a gold rim.
	func _table(m: EmpireKit.Mesher, at: Vector3, r: float, h := 0.76) -> void:
		_obj("port", "table", at, _floor)
		m.cyl(at, at + Vector3(0, 0.04, 0), r * 0.45, r * 0.5, EmpireKit.STEEL, 16)
		m.cyl(at + Vector3(0, 0.04, 0), at + Vector3(0, h - 0.05, 0), 0.06, 0.06, EmpireKit.STEEL, 8)
		m.cyl(at + Vector3(0, h - 0.05, 0), at + Vector3(0, h, 0), r, r, EmpireKit.WOOD, 24)
		m.cyl(at + Vector3(0, h - 0.055, 0), at + Vector3(0, h - 0.01, 0), r + 0.02, r + 0.02, EmpireKit.GOLD, 24, false)
		_back()
		_blocks.append([at.x - r, at.z - r, at.x + r, at.z + r])


	## The bar: its counter (a lit gold top, stools along it), shelves of bottles
	## behind, round tables by the windows with their chairs.
	func _bar(m: EmpireKit.Mesher, rng: RandomNumberGenerator, r: Dictionary) -> void:
		var z0: float = r["z0"]
		var z1: float = r["z1"]
		var cx0 := xb + 4.0
		var cx1 := xb + 15.0
		var cz := z0 + 4.2
		_obj("port", "counter", Vector3((cx0 + cx1) * 0.5, 0, cz), _floor)
		_furn(m, Vector3(cx1 - cx0, 1.05, 1.0), Vector3((cx0 + cx1) * 0.5, 0.525, cz), EmpireKit.WOOD)
		m.boxat(Vector3(cx1 - cx0 - 0.2, 0.7, 0.04), Vector3((cx0 + cx1) * 0.5, 0.5, cz + 0.51), EmpireKit.ACCENT)
		m.boxat(Vector3(cx1 - cx0 + 0.3, 0.06, 1.4), Vector3((cx0 + cx1) * 0.5, 1.08, cz), EmpireKit.GOLD)
		m.boxat(Vector3(cx1 - cx0, 0.05, 0.05), Vector3((cx0 + cx1) * 0.5, 0.18, cz + 0.55), EmpireKit.LAMP)
		m.cyl(Vector3(cx0, 0.3, cz + 0.62), Vector3(cx1, 0.3, cz + 0.62), 0.025, 0.025, EmpireKit.GOLD, 6)   # (the foot rail)
		_back()
		# (the shelves on the wall behind, bottles on them)
		for sh in 3:
			var y := 1.4 + sh * 0.75
			_obj("port", "shelf", Vector3((cx0 + cx1) * 0.5, y, z0 + 0.4), _floor)
			m.boxat(Vector3(cx1 - cx0, 0.06, 0.4), Vector3((cx0 + cx1) * 0.5, y, z0 + 0.6), EmpireKit.WOOD)
			m.boxat(Vector3(cx1 - cx0, 0.04, 0.05), Vector3((cx0 + cx1) * 0.5, y - 0.05, z0 + 0.82), EmpireKit.LAMP)
			var x := cx0 + 0.3
			while x < cx1 - 0.3:
				var tall := rng.randf_range(0.28, 0.5)
				m.cyl(Vector3(x, y + 0.03, z0 + 0.6), Vector3(x, y + 0.03 + tall, z0 + 0.6), 0.07, 0.06, [EmpireKit.ACCENT, EmpireKit.GOLD, EmpireKit.ACCENT2, EmpireKit.STEEL][rng.randi() % 4], 6)
				x += rng.randf_range(0.18, 0.32)
			_back()
		_blocks.append([cx0, z0 + 0.3, cx1, z0 + 0.9])
		var ns := int(P.get("bar_stools", 6))
		for k in ns:   # (stools along the counter, facing it)
			_stool(m, Vector3(cx0 + 1.2 + k * (cx1 - cx0 - 2.4) / maxf(ns - 1, 1), 0, cz + 1.05), Vector3(0, 0, -1))
		# (tables by the windows, chairs round them)
		for k in int(P.get("bar_tables", 4)):
			var at := Vector3(xr - 4.0 - (k % 2) * 6.0, 0, z0 + 11.0 + (k >> 1) * (z1 - z0 - 15.0))
			_table(m, at, 0.6)
			for c in 3:
				var a := TAU * c / 3.0 + 0.4
				var ch := at + Vector3(cos(a) * 0.95, 0, sin(a) * 0.95)
				_chair(m, ch, (at - ch).normalized())
		_spots["bartender"] = [[Vector3((cx0 + cx1) * 0.5, 0, z0 + 2.1), PI]]
		_room_spots("bar", [[Vector3(xr - 2.0, 0, (z0 + z1) * 0.5), -PI * 0.5]])
		_plant(m, Vector3(xb + 1.6, 0, z1 - 1.6))


	## The lounge: deep sofas facing the windows, low tables, rugs, plants; armchairs round a table.
	func _lounge(m: EmpireKit.Mesher, rng: RandomNumberGenerator, r: Dictionary) -> void:
		var z0: float = r["z0"]
		var z1: float = r["z1"]
		var spots: Array = []
		for k in 2:
			var z := z0 + 6.0 + k * (z1 - z0 - 12.0)
			var x := xr - 7.0
			# (a row of armchairs facing out, a low table before them)
			for q in int(P.get("lounge_chairs", 3)):
				_armchair(m, Vector3(x, 0, z - 1.0 + q * 1.0 - 0.0), Vector3(1, 0, 0))
			_obj("port", "low_table", Vector3(x + 1.5, 0, z), _floor)
			_furn(m, Vector3(1.0, 0.06, 2.2), Vector3(x + 1.5, 0.4, z + 0.0), EmpireKit.WOOD)
			for sx in [-0.4, 0.4]:
				for sz in [-0.95, 0.95]:
					m.cyl(Vector3(x + 1.5 + sx, 0, z + sz), Vector3(x + 1.5 + sx, 0.37, z + sz), 0.03, 0.03, EmpireKit.GOLD, 6)
			_back()
			_obj("port", "rug", Vector3(x + 0.8, 0.03, z), _floor)
			m.boxat(Vector3(4.2, 0.03, 4.6), Vector3(x + 0.8, 0.055, z), EmpireKit.CLOTH)
			m.boxat(Vector3(4.5, 0.025, 4.9), Vector3(x + 0.8, 0.045, z), EmpireKit.GOLD)
			_back()
			# (a second group back from the windows: armchairs round a table)
			var bx := xb + 7.0
			_table(m, Vector3(bx, 0, z), 0.55, 0.5)
			for e in 4:
				var a := TAU * e / 4.0 + 0.785
				var ch := Vector3(bx + cos(a) * 1.35, 0, z + sin(a) * 1.35)
				_armchair(m, ch, (Vector3(bx, 0, z) - ch).normalized())
			_obj("port", "rug", Vector3(bx, 0.04, z), _floor)
			m.boxat(Vector3(4.0, 0.03, 4.0), Vector3(bx, 0.055, z), EmpireKit.CLOTH)
			_back()
			spots.append([Vector3(x + 3.6, 0, z + rng.randf_range(-1.5, 1.5)), -PI * 0.5])   # (at the window)
		for z in [z0 + 1.6, z1 - 1.6]:
			_plant(m, Vector3(xb + 2.0, 0, z))
			_plant(m, Vector3(xr - 2.0, 0, z))
		_room_spots("lounge", spots)


	## The harbour office: desks with their screens and chairs, cabinets, a great
	## display of the traffic on the wall.
	func _offices(m: EmpireKit.Mesher, rng: RandomNumberGenerator, r: Dictionary) -> void:
		var z0: float = r["z0"]
		var z1: float = r["z1"]
		for k in int(P.get("office_desks", 4)):
			var at := Vector3(xb + 8.0 + (k % 2) * 8.0, 0, z0 + 7.0 + (k >> 1) * (z1 - z0 - 13.0))
			_obj("port", "rug", at + Vector3(0, 0.035, -0.4), _floor)
			m.boxat(Vector3(4.0, 0.03, 3.6), at + Vector3(0, 0.05, -0.4), EmpireKit.CLOTH)
			_back()
			_obj("port", "desk", at, _floor)
			_furn(m, Vector3(1.9, 0.05, 0.9), at + Vector3(0, 0.75, 0), EmpireKit.WOOD)
			for sx in [-0.9, 0.9]:   # (its sides; drawers on one)
				m.boxat(Vector3(0.06, 0.73, 0.84), at + Vector3(sx, 0.365, 0), EmpireKit.WOOD)
			m.boxat(Vector3(0.45, 0.6, 0.8), at + Vector3(0.62, 0.42, 0), EmpireKit.WOOD)
			for d in 3:
				m.boxat(Vector3(0.1, 0.02, 0.02), at + Vector3(0.62, 0.25 + d * 0.18, -0.41), EmpireKit.GOLD)
			m.boxat(Vector3(1.6, 0.5, 0.03), at + Vector3(0, 0.45, 0.4), EmpireKit.WOOD)   # (its modesty panel)
			m.boxat(Vector3(0.75, 0.46, 0.04), at + Vector3(0, 1.08, 0.25), EmpireKit.IRON)
			m.cyl(at + Vector3(0, 0.775, 0.28), at + Vector3(0, 0.85, 0.28), 0.03, 0.03, EmpireKit.STEEL, 6)
			m.panel(at + Vector3(0, 1.08, 0.228), Vector3(0.35, 0, 0), Vector3(0, -0.2, 0), EmpireKit.SCREEN, Vector3(0, 0, -1), EmpireKit.scr([EmpireKit.SCR.LOG, EmpireKit.SCR.FLOWS, EmpireKit.SCR.MISSIONS, EmpireKit.SCR.SYSTEMS][k % 4]))
			m.boxat(Vector3(0.45, 0.02, 0.16), at + Vector3(0, 0.785, -0.15), EmpireKit.IRON)   # (keys)
			_back()
			_chair(m, at + Vector3(0, 0, -0.75), Vector3(0, 0, 1))
		for k in 5:   # (cabinets along the far wall)
			_obj("port", "cabinet", Vector3(xb + 6.0 + k * 1.5, 0, z1 - 0.8), _floor)
			_furn(m, Vector3(1.4, 2.0, 0.7), Vector3(xb + 6.0 + k * 1.5, 1.0, z1 - 0.8), EmpireKit.STEEL)
			m.boxat(Vector3(1.0, 0.05, 0.05), Vector3(xb + 6.0 + k * 1.5, 1.6, z1 - 1.16), EmpireKit.LAMP)
			_back()
		_obj("port", "display", Vector3(xb + 13.0, 2.2, z0 + 0.34))
		m.boxat(Vector3(8.0, 3.2, 0.4), Vector3(xb + 13.0, 3.8, z0 + 0.52), EmpireKit.IRON)   # (out past the wall's pilasters)
		m.panel(Vector3(xb + 13.0, 3.8, z0 + 0.74), Vector3(3.8, 0, 0), Vector3(0, -1.45, 0), EmpireKit.SCREEN, Vector3(0, 0, 1), EmpireKit.scr(EmpireKit.SCR.BOARD))
		_back()
		_room_spots("offices", [[Vector3(xb + 13.0, 0, z0 + 3.0), PI]])
		_plant(m, Vector3(xr - 2.0, 0, z1 - 2.0))


	## The stores: racks of crates, a cargo lift.
	func _stores(m: EmpireKit.Mesher, rng: RandomNumberGenerator, r: Dictionary) -> void:
		var z0: float = r["z0"]
		var z1: float = r["z1"]
		for row in int(P.get("store_racks", 3)):
			var x := xb + 6.0 + row * 6.0
			var za := z0 + 4.0
			var zb := z1 - 4.0
			_blocks.append([x - 0.9, za, x + 0.9, zb])
			_obj("port", "rack", Vector3(x, 0, (za + zb) * 0.5), _floor)
			var z := za
			while z <= zb + 0.01:   # (its uprights)
				for sx in [-0.8, 0.8]:
					m.boxat(Vector3(0.12, 5.0, 0.12), Vector3(x + sx, 2.5, z), EmpireKit.STEEL)
				z += (zb - za) / 4.0
			for lv in 3:
				var y := 0.15 + lv * 1.6
				m.boxat(Vector3(1.7, 0.08, zb - za), Vector3(x, y, (za + zb) * 0.5), EmpireKit.IRON)
				m.boxat(Vector3(0.08, 0.14, zb - za), Vector3(x - 0.85, y + 0.08, (za + zb) * 0.5), EmpireKit.HAZARD)
				z = za + 0.9
				while z < zb - 0.9:
					if rng.randf() < 0.75:
						EmpireKit.crate(m, Vector3(x, y + 0.04, z), Vector3(1.3, 1.1 + rng.randf() * 0.3, 1.4), rng.randf() < 0.25)
					z += 1.7
			_back()
		_room_spots("stores", [[Vector3(xb + 10.5, 0, (z0 + z1) * 0.5), PI * 0.5]])
