extends RefCounted
## Your ship's hull and its rooms made anew when the code that shapes them changes (live code: the running game
## takes a new cockpit, new glass, new rooms without a restart). A couple of times a second CosmosCam asks `step`:
## the shaping files' times read; changed - both built again on a worker, then put on the ship you fly (its body,
## its windows, its rooms; the rig's meshes with them) and the other empires' ships' designs made again for the
## next ones launched. Loaded by path (no class name: a new script mid-session); its state in metas on `holder`.

const FILES := ["res://scripts/world/models/minoan_ship.gd", "res://scripts/world/looks/ship_interior_look.gd",
	"res://scripts/world/models/ship_kit.gd", "res://scripts/world/models/ship_armour.gd", "res://scripts/world/models/ship_dress.gd", "res://scripts/world/models/empire_hulls.gd"]


## The shaping files' signature (their times; an exported game: none change).
static func sig() -> String:
	var out := ""
	for f in FILES:
		out += str(FileAccess.get_modified_time(f)) + ","
	return out


## (A couple of times a second) Notice a change; rebuild on a worker; swap the meshes in once it's done.
static func step(ship: Node, holder: Object) -> void:
	if ship == null or not is_instance_valid(ship) or not CosmosShip.hull_ready():
		return
	if holder.has_meta("hull_task"):
		var t := int(holder.get_meta("hull_task"))
		if not Jobs.done(t):
			return
		Jobs.wait(t)
		holder.remove_meta("hull_task")
		_swap(ship, holder.get_meta("hull_out"))
		holder.remove_meta("hull_out")
		return
	var s := sig()
	if not holder.has_meta("hull_sig"):
		holder.set_meta("hull_sig", s)   # (as the game started: what's on the ship now)
		return
	if s == str(holder.get_meta("hull_sig")):
		return
	holder.set_meta("hull_sig", s)
	var out := {}
	holder.set_meta("hull_out", out)
	holder.set_meta("hull_task", Jobs.add(func():
		out["hull"] = MinoanShip.build()
		out["rooms"] = ShipInteriorLook.dress(), true, "your ship made anew"))


## The new hull and rooms on the ship (its body, windows and rooms' meshes; the rig's whole and landed meshes).
static func _swap(ship: Node, out: Dictionary) -> void:
	if not is_instance_valid(ship) or not out.has("hull"):
		return
	if ship.has_method("fitted") and ship.call("fitted"):   # (another design's hull: made again in place - CosmosShip.rebuild)
		ship.set_meta("hull_plan", "")
		for k in EmpireHulls._cache.keys():
			var t := int(EmpireHulls._cache[k]["task"])
			if t < 0 or Jobs.done(t):
				if t >= 0:
					Jobs.wait(t)
				EmpireHulls._cache.erase(k)
		_rehull_all(ship)
		return
	CosmosShip._arrays = out["hull"]
	MinoanShip._entry = {}
	var ms := MinoanShip.meshes()
	var hull: Node3D = ship.get_node_or_null("Hull")
	if hull:
		var body := hull.get_node_or_null("Body") as MeshInstance3D
		var rig: Dictionary = hull.get_meta("rig", {})
		if body:
			var landed: bool = not rig.is_empty() and rig.get("core") != null and body.mesh == rig["core"]
			body.mesh = ms["core"] if landed else ms["full"]
			LodDriver.bind(body)
		if not rig.is_empty():
			rig["full"] = ms["full"]
			rig["core"] = ms["core"]
			rig["body"] = body
			if ms.has("lay"):
				rig["lay"] = ms["lay"]   # (its thrusters' places with it)
			var puffs := hull.get_node_or_null("Rcs")
			if puffs:
				hull.remove_child(puffs)
				puffs.queue_free()
		var win := hull.get_node_or_null("Windows") as MeshInstance3D
		if win:
			win.mesh = ms["glass"]
			win.material_override = EmpireKit.canopy()
	var inside: Node = ship.get("interior")
	if inside and is_instance_valid(inside) and out.has("rooms"):
		CosmosShipInterior._arrays = out["rooms"]
		var rooms := inside.get_node_or_null("Rooms") as MeshInstance3D
		if rooms:
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out["rooms"])
			rooms.mesh = mesh
	# (the other empires' ships: their designs made again for the next launched - the ones being made left be)
	for k in EmpireHulls._cache.keys():
		var t := int(EmpireHulls._cache[k]["task"])
		if t < 0 or Jobs.done(t):
			if t >= 0:
				Jobs.wait(t)
			EmpireHulls._cache.erase(k)
	_rehull_all(ship)


## The ships flying now (Cosmos.npc_ships) given their designs' new hulls (CosmosNpcShip.rehull: each when its build's
## in and it's in the air).
static func _rehull_all(ship: Node) -> void:
	var c: Variant = ship.get("cosmos")
	var list: Variant = c.get("npc_ships") if c is Object and is_instance_valid(c) else null
	if not list is Array:
		return
	for x in list:
		if is_instance_valid(x) and (x as Object).has_method("rehull"):
			(x as Object).set_meta("rehull", true)
