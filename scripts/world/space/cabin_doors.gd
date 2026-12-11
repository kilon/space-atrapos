extends Node3D
## The doors of a ship's crew rooms (no class name - loaded by path: CosmosNpcInterior's and CosmosShipInterior's
## CABIN_DOORS): a child "CabinDoors" of its insides, made if missing from their layout - every cabin's doorway off the
## quarters' corridor (TraderInteriorLook's lay "cabins"; the Atrapos's ShipInteriorLook.CABINS) a leaf that slides away
## into the wall forward of it, every partition's doorway into the crew's quarters a pair that part like the boarding
## bay's inner door - in the ship's own colours (EmpireKit's "inside"). A door opens as someone comes up to it (you
## aboard, its crew walking to their bunks) and shuts again behind them; shut, the walker's way through it is closed
## (shut(): the insides' confine - the camera's too).
##   CABIN_DOORS.tick(inn, delta)          # (each frame: made if missing - or made by older code - then moved along)
##   CABIN_DOORS.shut(inn, p, l, m)        # (a point confine kept: `p` held on its side of a shut door - `l` the asked)

const PLAN := "cabin doors 3"
const NEAR := 1.4          # m: from a doorway (across it) someone opens it at (you passing down the far side of the corridor: not)
const REACH := 0.7         # m: past its ends (along it) still near
const SPEED := 3.0         # its opening a second (0 shut .. 1 open)
const PASS := 0.8          # open this far: the way through it
const LEAF_T := 0.05       # a cabin's leaf's thickness (in its wall's - 0.12 - out of sight when open)
const CREW_ROOMS := ["Crew quarters", "Bridge"]   # (rooms whose doorways in the partitions get doors - besides every cabin's: the bridge's door too)

## Each door: {"slide": true (a cabin's single leaf) / false (a partition's pair), "n": the axis across its wall (0 x, 2 z),
## "c": the wall's middle on it, "a0", "a1": the doorway along the wall, "y": its deck's floor, "h": its height,
## "t": half the wall's thickness, "nodes": its leaves, "k": how open (0..1)}.
var doors: Array = []
var _was := {}             # (a crewman's last position: walking, he opens it - asleep beside it, not)


# --- Made and moved along ------------------------------------------------------------------------------------------

## (Each frame - the insides' _process) Its doors made if missing (or made by older code / for an older layout), then
## opened before whoever's near and shut behind them.
static func tick(inn: Node3D, delta: float) -> void:
	if inn == null or not bool(inn.get("built")) or (inn.get("ok") != null and not bool(inn.get("ok"))):
		return
	var d := inn.get_node_or_null("CabinDoors")
	var sig := _sig(inn)
	if d != null and str(d.get_meta("plan", "")) != sig:
		inn.remove_child(d)
		d.queue_free()
		d = null
	if d == null:
		d = (load("res://scripts/world/space/cabin_doors.gd") as GDScript).new()
		d.name = "CabinDoors"
		d.set_meta("plan", sig)
		inn.add_child(d)
		d.call("setup", inn)
	d.call("step", delta, movers(inn))


## What its doors follow: this script's plan, the insides' (made again - its layout another).
static func _sig(inn: Node3D) -> String:
	return PLAN + "|" + str(inn.get_meta("plan", ""))


## `p` (a point the insides' confine has kept within their rooms - `l` the one asked for, `m` the margin) held back on its
## side of any shut door.
static func shut(inn: Node3D, p: Vector3, l: Vector3, m: float) -> Vector3:
	var d := inn.get_node_or_null("CabinDoors") if inn else null
	return d.call("hold", p, l, m) if d != null else p


## Who's walking about inside (the insides' space): you aboard, its crew.
static func movers(inn: Node3D) -> Array:
	var out: Array = []
	var s: Node = inn.get("ship") if inn.get("ship") != null else inn.get_parent()
	var c: Node = s.get("cosmos") if s != null else null
	var w = c.get("walker") if c != null else null   # (untyped: freed in a jump - no cast of a freed object)
	if w != null and is_instance_valid(w) and w.get("deck") == inn:
		out.append(inn.to_local((w as Node3D).global_position))
	var crew := inn.get_node_or_null("Crew")
	if crew != null:
		for x in crew.get_children():
			if x is Node3D:
				out.append(["crew", x.get_instance_id(), inn.to_local((x as Node3D).global_position)])
	return out


## Its doors read from the insides' layout, their leaves made.
func setup(inn: Node3D) -> void:
	doors = specs(inn)
	var emp := str(inn.get("emp")) if inn.get("emp") != null else ""
	var mat := EmpireKit.mat("inside", emp) if emp != "" else EmpireKit.mat("inside")
	var meshes := {}
	for d: Dictionary in doors:
		var nodes: Array = []
		var key := "%s:%.2f:%.2f" % [d["slide"], float(d["a1"]) - float(d["a0"]), d["h"]]
		if not meshes.has(key):
			meshes[key] = slide_leaf(float(d["a1"]) - float(d["a0"]), float(d["h"])) if d["slide"] else TraderInteriorLook._leaf_mesh(float(d["h"]), (float(d["a1"]) - float(d["a0"])) * 0.5)
		for i in (1 if d["slide"] else 2):
			var mi := MeshInstance3D.new()
			mi.name = "Leaf"
			mi.mesh = meshes[key]
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			nodes.append(mi)
		d["nodes"] = nodes
		d["k"] = 0.0
		_pose(d)


## (Each frame) Each door opened before whoever's near it (`who`: points - you; ["crew", id, point] - its crew, only
## while they walk) and shut again behind them.
func step(delta: float, who: Array) -> void:
	var pts: Array = []
	var seen := {}
	for e in who:
		if e is Vector3:
			pts.append(e)
		elif e is Array:
			var p: Vector3 = e[2]
			var was: Variant = _was.get(e[1])
			seen[e[1]] = p
			if was is Vector3 and Vector2(p.x - was.x, p.z - was.z).length() > 0.0005:
				pts.append(p)
	_was = seen
	for d: Dictionary in doors:
		var want := 0.0
		for p: Vector3 in pts:
			if near(d, p):
				want = 1.0
				break
		if is_equal_approx(float(d["k"]), want):
			continue
		d["up"] = want > 0.5
		d["k"] = move_toward(float(d["k"]), want, delta * float((load("res://scripts/world/life/more_clips.gd") as GDScript).call("door_rate", "door_cabin", want > 0.5, SPEED)))   # (the doors' clips saved in the Animation editor: their length the time)
		_pose(d)


## `p` near door `d` (on its deck, within NEAR of it across, its width and REACH along)?
static func near(d: Dictionary, p: Vector3) -> bool:
	var n: int = d["n"]
	var a := 2 - n
	return p.y > float(d["y"]) - 0.6 and p.y < float(d["y"]) + 1.8 and absf(p[n] - float(d["c"])) < NEAR \
		and p[a] > float(d["a0"]) - REACH and p[a] < float(d["a1"]) + REACH


## Its leaves where its opening puts them: a cabin's slid forward into the wall, a pair apart.
func _pose(d: Dictionary) -> void:
	var k := smoothstep(0.0, 1.0, float(d["k"]))
	k = float((load("res://scripts/world/life/more_clips.gd") as GDScript).call("door_shape", "door_cabin", float(d["k"]), bool(d.get("up", true)), k))   # (the saved clip's curve, else the game's ease)
	var w := float(d["a1"]) - float(d["a0"])
	var nodes: Array = d["nodes"]
	if d["slide"]:
		var mi: Node3D = nodes[0]
		mi.position = Vector3(float(d["c"]), float(d["y"]), (float(d["a0"]) + float(d["a1"])) * 0.5 - k * (w + 0.04))
		mi.visible = k < 0.999
	else:
		var zc := float(d["c"])
		var xm := (float(d["a0"]) + float(d["a1"])) * 0.5
		for i in 2:
			var mi: Node3D = nodes[i]
			mi.position = Vector3(xm + (1.0 if i == 0 else -1.0) * k * (w * 0.5 - 0.06), float(d["y"]), zc)
			mi.rotation.y = 0.0 if i == 0 else PI   # (the other leaf: turned round, not mirrored - its faces stay outward)


## `p` held back on its side of every door not open enough to pass (`l` the point asked for: which side it's on; `m`
## the margin kept off it).
func hold(p: Vector3, l: Vector3, m: float) -> Vector3:
	for d: Dictionary in doors:
		if float(d["k"]) >= PASS:
			continue
		if p.y < float(d["y"]) - 0.6 or p.y > float(d["y"]) + float(d["h"]):
			continue
		var n: int = d["n"]
		var a := 2 - n
		if p[a] < float(d["a0"]) - 0.02 or p[a] > float(d["a1"]) + 0.02:
			continue
		var c := float(d["c"])
		var lim := m + float(d["t"])
		if absf(p[n] - c) >= lim:
			continue
		var sd := signf(l[n] - c)
		if sd == 0.0:
			sd = signf(p[n] - c) if p[n] != c else 1.0
		p[n] = c + sd * lim
	return p


# --- Where they are ------------------------------------------------------------------------------------------------

## The doors of insides `inn` (the doors' form above, without their leaves): a ship's fitted rooms (CosmosNpcInterior -
## yours too, YourHullInterior) by their layout; the Atrapos's by its constants.
static func specs(inn: Node3D) -> Array:
	if inn.has_method("deck_count"):
		return _fitted(inn)
	return _atrapos()


## A fitted ship's: each cabin's doorway (TraderInteriorLook._cabin_walls: its middle CABIN_DOOR + 0.25 forward of its aft
## wall, in the corridor's wall), each partition's into a crew room (on its deck).
static func _fitted(inn: Node3D) -> Array:
	var out: Array = []
	var lay: Dictionary = inn.get("_out") if inn.get("_out") is Dictionary else {}
	var v := TraderInteriorLook.values()
	var wt := float(v["wall_thickness"])
	for c: Array in lay.get("cabins", []):
		var side := -1.0 if float(c[1]) + float(c[3]) < 0.0 else 1.0
		var hall := minf(absf(float(c[1])), absf(float(c[3])))
		var dz := float(c[4]) - 0.25 - TraderInteriorLook.CABIN_DOOR
		out.append({"slide": true, "n": 0, "c": side * (hall + wt * 0.5), "a0": dz - TraderInteriorLook.CABIN_DOOR, "a1": dz + TraderInteriorLook.CABIN_DOOR,
			"y": float(inn.call("deck_y", int(c[5]))), "h": TraderInteriorLook.CABIN_DOOR_H - 0.01, "t": wt * 0.5})
	var dhw := float(v["inner_door_width"])
	var levels: Array = [[inn.get("walls"), inn.get("rooms")]]
	var ds: Array = inn.call("_decks")
	for d: Dictionary in ds:
		levels.append([d["walls"], d["rooms"]])
	for k in levels.size():
		var y := float(inn.call("deck_y", k))
		for wz: float in levels[k][0]:
			var crew := false
			for r: Array in levels[k][1]:
				if str(r[0]) in CREW_ROOMS and (absf(float(r[1]) - wz) < 0.05 or absf(float(r[2]) - wz) < 0.05):
					crew = true
			if not crew:
				continue
			var ht := minf(float(v["inner_door_height"]), float(inn.call("_deck_ceil", k, wz)) - y)
			out.append({"slide": false, "n": 2, "c": wz, "a0": -dhw, "a1": dhw, "y": y, "h": ht, "t": 0.1})
	return out


## Your Atrapos's: each cabin's doorway in the quarters' corridor's walls (ShipInteriorLook.CABINS - where its layout puts
## them).
static func _atrapos() -> Array:
	var out: Array = []
	var lay := ShipInteriorLook.layout()
	var up := float(lay["up"])
	for c: Array in ShipInteriorLook.CABINS:
		var hx: float = c[3] if float(c[1]) < 0.0 else c[1]
		var d0 := ShipInteriorLook.place(lay, Vector3(hx, ShipInteriorLook.UP, c[5]))
		var d1 := ShipInteriorLook.place(lay, Vector3(hx, ShipInteriorLook.UP, c[6]))
		out.append({"slide": true, "n": 0, "c": d0.x, "a0": d0.z, "a1": d1.z, "y": up, "h": ShipInteriorLook.CABIN_DOOR_H - 0.01,
			"t": ShipInteriorLook.CABIN_WALL * 0.5})
	return out


# --- Its look ------------------------------------------------------------------------------------------------------

## (A mesh) A cabin's door leaf: `w` wide (along z - its middle at 0), `h` high from 0, LEAF_T thick (across x): a panel of
## the ship's colour in a steel rim, a band of its accent, a lit strip at its edge, a recessed pull either face.
static func slide_leaf(w: float, h: float) -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
	var t := LEAF_T
	m.boxat(Vector3(t, h - 0.02, w + 0.02), Vector3(0, h * 0.5, 0), EmpireKit.MAIN)
	for e in [-1.0, 1.0]:   # (its rim: stiles at its edges, rails at its top and bottom)
		m.boxat(Vector3(t + 0.012, h, 0.06), Vector3(0, h * 0.5, e * (w * 0.5 - 0.02)), EmpireKit.STEEL)
	m.boxat(Vector3(t + 0.012, 0.07, w), Vector3(0, h - 0.035, 0), EmpireKit.STEEL)
	m.boxat(Vector3(t + 0.012, 0.12, w), Vector3(0, 0.06, 0), EmpireKit.STEEL)
	for sx in [-1.0, 1.0]:   # (either face)
		m.boxat(Vector3(0.008, h * 0.06, w - 0.14), Vector3(sx * (t * 0.5 + 0.004), h * 0.62, 0), EmpireKit.ACCENT)
		m.boxat(Vector3(0.008, h * 0.3, 0.03), Vector3(sx * (t * 0.5 + 0.004), h * 0.5, w * 0.5 - 0.09), EmpireKit.LAMP)
		m.boxat(Vector3(0.01, 0.26, 0.06), Vector3(sx * (t * 0.5 + 0.005), h * 0.47, w * 0.5 - 0.2), EmpireKit.IRON)
	return m.commit()
