class_name ShipRig
extends RefCounted
## A placed ship's moving parts (EmpireHulls.place, MinoanShip: a design of ShipKit's), posed: its landing
## legs swung out of their bays, the stern's door let down as a boarding ramp, its second section slid out,
## the rams pushing it, its wings folded up for the ground, its radar turning. In flight a ship is one mesh
## (its parts at rest in it); once anything's out of place its body is swapped for the one without them and
## the parts - a mesh each, shared by every ship of the design - are put in and posed (ShipKit.frames).
## The rig lives on the ship's holder node (its meta "rig").
##   ShipRig.pose(holder, gear, ramp)       # 0 up / shut .. 1 down
##   ShipRig.turn(holder, delta)            # (each frame while it's out: what turns by itself - the radar)

## A ship's holder told its design (`e`: EmpireHulls' cache entry - full, core, parts, lay, box).
static func attach(holder: Node3D, body: MeshInstance3D, e: Dictionary) -> void:
	holder.set_meta("rig", {"body": body, "full": e["full"], "core": e["core"], "parts": e["parts"], "lay": e["lay"], "box": e["box"],
		"nodes": [], "on": false, "time": 0.0, "gear": 0.0, "ramp": 0.0, "spins": false})


## The rig of the ship under `root` (its holder "Hull"), or {}.
static func of(root: Node) -> Dictionary:
	var holder := root.get_node_or_null("Hull") if root else null
	return holder.get_meta("rig", {}) if holder else {}


static func layout(root: Node) -> Dictionary:
	return of(root).get("lay", {})


## The parts' nodes made (hidden: shown once posed out of place).
static func _make(holder: Node3D, rig: Dictionary) -> void:
	var body: MeshInstance3D = rig["body"]
	var nodes: Array = rig["nodes"]
	for p: Dictionary in rig["parts"]:
		if p["mesh"] == null:
			nodes.append(null)
			continue
		var mi := MeshInstance3D.new()
		mi.name = str(p["name"])
		mi.mesh = p["mesh"]
		mi.material_override = body.material_override
		mi.set_meta("gear", true)   # (not the hull's solid, not its box: CosmosHullGrid, CosmosNpcShip)
		holder.add_child(mi)
		nodes.append(mi)
		for mv: Array in p["moves"]:
			if str(mv[3]) == "spin":
				rig["spins"] = true


## Its parts where `gear` (legs out, wings folded) and `ramp` (the door down, the ramp out) put them:
## 0 up / shut .. 1 down. All at rest: one mesh again.
static func pose(holder: Node3D, gear: float, ramp: float) -> void:
	if holder == null or not holder.has_meta("rig"):
		return
	var rig: Dictionary = holder.get_meta("rig")
	var body: MeshInstance3D = rig["body"]
	if not is_instance_valid(body):
		return
	var want := gear > 0.001 or ramp > 0.001
	rig["gear"] = gear
	rig["ramp"] = ramp
	if want != bool(rig["on"]):
		rig["on"] = want
		if want and (rig["nodes"] as Array).is_empty():
			_make(holder, rig)
		body.mesh = rig["core"] if want else rig["full"]
		LodDriver.bind(body)
		for n in rig["nodes"]:
			if n != null:
				(n as Node3D).visible = want
	if not want:
		return
	_apply(rig)


static func _apply(rig: Dictionary) -> void:
	var fr := ShipKit.frames(rig["parts"], {"gear": rig["gear"], "ramp": rig["ramp"], "time": rig["time"]})
	var nodes: Array = rig["nodes"]
	for i in nodes.size():
		if nodes[i] != null and is_instance_valid(nodes[i]):
			(nodes[i] as Node3D).transform = fr[i]


## (Each frame while its parts are out) What turns by itself.
static func turn(holder: Node3D, delta: float) -> void:
	if holder == null or not holder.has_meta("rig"):
		return
	var rig: Dictionary = holder.get_meta("rig")
	if not bool(rig["on"]) or not bool(rig["spins"]):
		return
	rig["time"] = float(rig["time"]) + delta
	var cam := holder.get_viewport().get_camera_3d() if holder.is_inside_tree() else null
	if cam != null and cam.global_position.distance_squared_to(holder.global_position) > 300.0 * 300.0:
		rig["acc"] = float(rig.get("acc", 0.0)) + delta   # (far off: posed ten times a second, not each frame - a port's
		if float(rig["acc"]) < 0.1:                         # ships' radars were 150 part poses a frame)
			return
	rig["acc"] = 0.0
	_apply(rig)


## Is the ship out of its flying shape (its parts' nodes in)?
static func out(holder: Node3D) -> bool:
	return holder != null and bool(holder.get_meta("rig", {}).get("on", false))
