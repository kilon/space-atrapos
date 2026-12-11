extends RefCounted
## Picking an asset in the 3D game (2026-12-11, the user: "cliking the left click after the right click ... selects an asset in
## game ... each left click highlight diffirent asset and it cycles through the selection, then a right click open a menu where
## edit asset appears"). With the mouse free (a right click): a left click picks the nearest asset under the cursor (a physics
## ray plus the visible meshes' boxes along it, near to far), the same spot again the next one - it glows (pick_rim.gdshader)
## and its name flashes. A right click then opens the viewport menu of Morpheas (ec_menu.popup_at: Edit asset, Target);
## a right click on the open menu or away from the pick drops it all; with nothing picked a right click recaptures the mouse.
## No class name (live reload): `load("res://scripts/world/game/asset_pick.gd").left_click(cosmos, at)`; its state is in the
## Cosmos' meta "asset_pick" ({list, idx, at, node}) - no member variables.
##
## An asset is mapped to a Morpheas entry by: a meta "asset" ({id, params, emp, label}) on it or an ancestor (tag it where
## it's built), else by what it is - citizens / pirates (char_<model>), creatures (fauna), NPC ships (ship), stations,
## space monsters, the farms' fields, trees, farmhouses, market, warehouses and vehicles (farmland...), towns' parts, rocks, plants.

const RIM := preload("res://shaders/world/pick_rim.gdshader")
const MENU := "res://scripts/editor/mesh/ec_menu.gd"
const SAME_SPOT := 8.0
const MAX_GLOW := 60
const FAR := 6000.0
static var _mat: ShaderMaterial


static func _st(cos: Node) -> Dictionary:
	return cos.get_meta("asset_pick", {})


static func has_pick(cos: Node) -> bool:
	return not _st(cos).is_empty()


## A left click at `at` (the mouse free): the next asset under it picked. Returns true if there was one.
static func left_click(cos: Node, at: Vector2) -> bool:
	var st := _st(cos)
	var list: Array = []
	var idx := 0
	if not st.is_empty() and at.distance_to(st["at"]) <= SAME_SPOT:
		list = (st["list"] as Array).filter(func(i): return is_instance_valid(i["node"]))
		idx = (int(st["idx"]) + 1) % maxi(1, list.size())
	if list.is_empty():
		list = candidates(cos, at)
		idx = 0
	_clear_glow(cos)
	_close_menu(cos)
	if list.is_empty():
		cos.remove_meta("asset_pick")
		return false
	var info: Dictionary = list[idx]
	cos.set_meta("asset_pick", {"list": list, "idx": idx, "at": at, "node": info["node"], "also": info.get("also", [])})
	_glow(info["node"])
	for n in info.get("also", []):   # (the asset's other pieces - a field's walls, plants...)
		if is_instance_valid(n):
			_glow(n)
	var tag := "  (%d / %d)" % [idx + 1, list.size()] if list.size() > 1 else ""
	cos.hud.flash("%s%s" % [info["label"], tag])
	return true


## Everything gone: no glow, no pick, no menu, the cycle reset.
static func deselect(cos: Node) -> void:
	_clear_glow(cos)
	_close_menu(cos)
	cos.remove_meta("asset_pick")


## A right click released (no drag) at `at`: true if it was for the picking (menu opened, or all dropped).
static func right_click(cos: Node, at: Vector2) -> bool:
	if cos.has_meta("pick_swallow"):   # (the press closed the open menu: that was the click)
		cos.remove_meta("pick_swallow")
		return true
	var st := _st(cos)
	if st.is_empty():
		return false
	if _menu_open(cos):
		deselect(cos)
		return true
	var here: Array = candidates(cos, at).filter(func(i): return i["node"] == st["node"])
	if here.is_empty():
		deselect(cos)
		return true
	_open_menu(cos, (st["list"] as Array)[int(st["idx"])], at)
	return true


## A right button pressed: a stale "swallow" flag dropped.
static func right_press(cos: Node) -> void:
	if cos.has_meta("pick_swallow") and Time.get_ticks_msec() - int(cos.get_meta("pick_swallow_t", 0)) > 150:
		cos.remove_meta("pick_swallow")


## Esc: drops the pick. True if there was one (the key is spent).
static func escape(cos: Node) -> bool:
	if not has_pick(cos):
		return false
	capture(cos)   # (Esc: the pick let go and the mouse captured again - as the menu's Capture mouse)
	return true


# --- Candidates -----------------------------------------------------------------------


## [info...] near to far, each {node, id, params, emp, label, body, d}: the assets under the screen point.
static func candidates(cos: Node, at: Vector2) -> Array:
	var cam: Camera3D = cos.cam
	var from := cam.project_ray_origin(at)
	var dir := cam.project_ray_normal(at)
	var found := {}   # node id -> info (the nearest hit)
	var add := func(hit: Node, d: float):
		var info := resolve(cos, hit)
		if info.is_empty():
			return
		var k: int = (info["node"] as Node).get_instance_id()
		if not found.has(k) or float(found[k]["d"]) > d:
			info["d"] = d
			found[k] = info
	var space: PhysicsDirectSpaceState3D = cos.get_world_3d().direct_space_state
	var skip: Array[RID] = []
	for _i in 8:
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * FAR)
		q.exclude = skip
		var r := space.intersect_ray(q)
		if r.is_empty():
			break
		add.call(r["collider"], from.distance_to(r["position"]))
		skip.append(r["rid"])
	var ship: Node = cos.get("ship")
	for n in cos.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree() or (ship and ship.is_ancestor_of(gi)):
			continue
		var bb: AABB = gi.global_transform * gi.get_aabb()
		if bb.size.length() > 6000.0 or bb.size.length() < 0.05:
			continue
		if not bb.has_point(from) and not bb.intersects_ray(from, dir) is Vector3:
			continue
		var d := _ray_hit(gi, from, dir)   # (precise: its triangles under the cursor - not just its box round it)
		if d >= 0.0:
			add.call(gi, d)
	var out: Array = found.values()
	out.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	return out.slice(0, 12)


## Where the ray (`from` along unit `dir`) first meets `gi`'s own triangles (m from `from`), or -1: a mesh's, or a
## MultiMesh's instances' (up to MM_MAX of them; a bigger scatter - a field's plants - is picked by what it stands on).
## Each mesh's TriangleMesh made once and kept on it (its bounds the key).
const MM_MAX := 2000
static func _ray_hit(gi: GeometryInstance3D, from: Vector3, dir: Vector3) -> float:
	if gi is MeshInstance3D:
		return _mesh_hit((gi as MeshInstance3D).mesh, gi.global_transform, from, dir)
	if gi is MultiMeshInstance3D:
		var mm := (gi as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null or mm.instance_count > MM_MAX:
			return -1.0
		var vis := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		var maab := mm.mesh.get_aabb()
		var best := -1.0
		for i in vis:
			var t: Transform3D = gi.global_transform * mm.get_instance_transform(i)
			var ib: AABB = t * maab
			if not ib.has_point(from) and not ib.intersects_ray(from, dir) is Vector3:
				continue
			var d := _mesh_hit(mm.mesh, t, from, dir)
			if d >= 0.0 and (best < 0.0 or d < best):
				best = d
		return best
	return -1.0


static func _mesh_hit(m: Mesh, t: Transform3D, from: Vector3, dir: Vector3) -> float:
	if m == null:
		return -1.0
	var key := [m.get_aabb(), m.get_surface_count()]
	var tm: Variant = m.get_meta("pick_tm") if m.has_meta("pick_tm") else null
	if tm == null or m.get_meta("pick_tm_key", []) != key:
		tm = m.generate_triangle_mesh()
		m.set_meta("pick_tm", tm)
		m.set_meta("pick_tm_key", key)
	if not tm is TriangleMesh:
		return -1.0
	var inv := t.affine_inverse()
	var r: Dictionary = (tm as TriangleMesh).intersect_ray(inv * from, (inv.basis * dir).normalized())
	if r.is_empty():
		return -1.0
	return from.distance_to(t * (r["position"] as Vector3))


## The asset a node belongs to: {node (what glows), id, params, emp, label, body}, or {} when it maps to no entry.
static func resolve(cos: Node, hit: Node) -> Dictionary:
	var cur := hit
	var child: Node = hit
	while cur != null and cur != cos:
		var info := _of(cos, cur, child, hit)
		if not info.is_empty() and _entry_exists(str(info["id"])):
			info["body"] = cos.has_method("bodies") and cur in cos.bodies() and cur != cos.get("ship")
			return info
		child = cur
		cur = cur.get_parent()
	return {}


static func _entry_exists(id: String) -> bool:
	return id != "" and not MorpheasAdapters.find(MorpheasAdapters.all(), id).is_empty()


static func _script_of(n: Node) -> String:
	var s: Variant = n.get_script()
	return (s as Script).resource_path if s is Script else ""


static func _of(cos: Node, cur: Node, child: Node, hit: Node) -> Dictionary:
	if cur.has_meta("asset"):
		var m: Dictionary = cur.get_meta("asset")
		return {"node": cur, "id": str(m.get("id", "")), "params": m.get("params", {}), "emp": m.get("emp", ""), "label": str(m.get("label", cur.name))}
	if cur is CosmosNpc:
		var mid := str(cur.get("model_id"))
		return {"node": cur, "id": "char_" + mid, "params": {}, "emp": "", "label": str(cur.get("label"))}
	if cur is CosmosCreature:
		var k: Dictionary = cur.get("kind")
		var sp := str(k.get("id", k.get("species", "")))
		if not CosmosFauna.SPECIES.has(sp):
			for key in CosmosFauna.SPECIES:
				if str(CosmosFauna.SPECIES[key][1]) == str(k.get("name", "")):
					sp = key
		return {"node": cur, "id": "fauna", "params": {"species": sp}, "emp": "", "label": str(k.get("name", sp))}
	if cur is CosmosNpcShip:
		var hk := str(cur.get("hull_kind"))
		return {"node": cur, "id": "ship", "params": {"size": hk} if hk in ["small", "big", "fighter", "patrol", "shuttle", "trader", "freighter", "hauler"] else {},
			"emp": str(cur.get("faction")), "label": str(cur.get("label")) if str(cur.get("label")) != "" else "Ship"}
	if cur is CosmosStation:
		var rec: Dictionary = cur.get("record")
		return {"node": cur, "id": "station", "params": {}, "emp": str(rec.get("empire", rec.get("faction", ""))), "label": str(rec.get("name", "Station"))}
	if cur is CosmosMonster:
		return {"node": cur, "id": "monster", "params": {"kind": str(cur.get("kind"))}, "emp": "", "label": str(cur.get("kind")).capitalize().replace("_", " ")}
	if cur is CosmosTown:
		var site: Dictionary = cur.get("site")
		var kind := str(site.get("kind", "village"))
		return {"node": child if child != cur else hit, "id": "town", "params": {"kind": kind if kind in ["village", "city"] else "village"},
			"emp": str(site.get("empire", "")), "label": "Town of %s" % str(site.get("name", ""))}
	var sp := _script_of(cur)
	if sp.ends_with("/farm_site.gd"):
		return _farm(cur, child)
	if sp.ends_with("/cosmos_rocks.gd"):
		return {"node": child, "id": "rock", "params": {}, "emp": "", "label": "Rocks"}
	if sp.ends_with("/cosmos_flora.gd"):
		return {"node": child, "id": "flora", "params": {}, "emp": "", "label": "Plants"}
	return {}


## A farm's piece by its node's name (farm_site.gd: Field3, Near3, Trees3, Farmhouse4, Market1, Warehouse2, Vehicle0 ...).
static func _farm(site: Node, child: Node) -> Dictionary:
	var nm := str(child.name)
	var emp := str((site.get("site") as Dictionary).get("empire", ""))
	var idx := -1
	var digits := ""
	for c in nm:
		if c >= "0" and c <= "9":
			digits += c
		elif digits != "":
			break
	if digits != "":
		idx = int(digits)
	var out := {"node": child, "emp": emp, "id": "farmland", "params": {"part": "field", "crop": "wheat"}, "label": "Farm field"}
	if nm.begins_with("Trees"):
		out["params"] = {"part": "olive"}
		out["label"] = "Olive trees"
	elif nm.begins_with("Farmhouse"):
		out["params"] = {"part": "farmhouse"}
		out["label"] = "Farmhouse"
	elif nm.begins_with("Market"):
		out["params"] = {"part": "market"}
		out["label"] = "Farm market"
	elif nm.begins_with("Warehouse") or nm.begins_with("CityWarehouse"):
		out["id"] = "farm_warehouses"
		out["params"] = {"kind": "depot" if nm.begins_with("City") else "warehouse"}
		out["label"] = "Farm warehouse"
	elif nm.begins_with("Vehicle") or nm.begins_with("Loader"):
		out["id"] = "farm_vehicles"
		out["params"] = {}
		out["label"] = "Farm vehicle"
	else:
		var fields: Array = (site.get("plan") as Dictionary).get("fields", [])
		if idx >= 0 and idx < fields.size():
			var crop := str((fields[idx] as Dictionary).get("crop", "wheat"))
			out["params"] = {"part": "field", "crop": crop}
			out["label"] = "%s field" % crop.capitalize()
			for fn in ["Field%d" % idx, "Near%d" % idx]:   # (its ground the node; its walls, plants, canopy, hedges glow with it)
				if site.has_node(fn):
					out["node"] = site.get_node(fn)
					break
			var also: Array = []
			for ch in site.get_children():
				var cn := str(ch.name)
				for pre in ["Near%d" % idx, "Plants%d_" % idx, "Canopy%d_" % idx, "Hedges%d_" % idx]:
					if (cn == pre or (pre.ends_with("_") and cn.begins_with(pre))) and ch != out["node"]:
						also.append(ch)
			out["also"] = also
	return out


# --- The glow -----------------------------------------------------------------------


static func _material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = RIM
		_mat.set_shader_parameter("rim_color", Vector3(NeonTheme.CYAN.r, NeonTheme.CYAN.g, NeonTheme.CYAN.b))
		_mat.render_priority = 10
	return _mat


static func _glow_nodes(root: Node) -> Array:
	var out: Array = []
	if root is GeometryInstance3D:
		out.append(root)
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		if out.size() >= MAX_GLOW:
			break
		out.append(n)
	return out


static func _glow(root: Node) -> void:
	for g: GeometryInstance3D in _glow_nodes(root):
		if g.material_overlay == _material():
			continue
		g.set_meta("pick_prev", g.material_overlay)
		g.material_overlay = _material()


static func _clear_glow(cos: Node) -> void:
	var st := _st(cos)
	for n in [st.get("node")] + (st.get("also", []) as Array):
		if not (n is Node and is_instance_valid(n)):
			continue
		for g: GeometryInstance3D in _glow_nodes(n):
			if g.has_meta("pick_prev"):
				g.material_overlay = g.get_meta("pick_prev")
				g.remove_meta("pick_prev")
			elif g.material_overlay == _material():
				g.material_overlay = null


# --- The menu -----------------------------------------------------------------------


static func _host(cos: Node) -> Control:
	var layer := cos.get_node_or_null("AssetMenuLayer") as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "AssetMenuLayer"
		layer.layer = 40
		cos.add_child(layer)
	var h := layer.get_node_or_null("Host") as Control
	if h == null:
		h = Control.new()
		h.name = "Host"
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.add_child(h)
	return h


static func _menu_of(cos: Node) -> Variant:
	var h := cos.get_node_or_null("AssetMenuLayer/Host")
	return h.get_meta("_menu") if h and h.has_meta("_menu") else null


static func _menu_open(cos: Node) -> bool:
	var m: Variant = _menu_of(cos)
	return m is Window and is_instance_valid(m) and (m as Window).visible and not (m as Node).has_meta("closing")


static func _close_menu(cos: Node) -> void:
	var m: Variant = _menu_of(cos)
	if m is Window and is_instance_valid(m) and (m as Window).visible:
		(m as Window).hide()


static func _open_menu(cos: Node, info: Dictionary, at: Vector2) -> void:
	var items: Array = [["m_edit", "Edit asset", "", "Opens Morpheas on %s - the game waits, saved first, and comes back when you leave." % str(info["label"]),
		Callable(load("res://scripts/world/game/asset_pick.gd"), "edit").bind(cos, info), true]]
	if bool(info.get("body", false)):
		items.append(["m_frame", "Target", "", "Targets it.", Callable(load("res://scripts/world/game/asset_pick.gd"), "target").bind(cos, info), true])
	items.append(["m_sel_none", "Capture mouse", "", "Closes this, lets the asset go and takes the mouse back to steer.",
		Callable(load("res://scripts/world/game/asset_pick.gd"), "capture").bind(cos), true])
	var menu: PopupPanel = load(MENU).popup_at(_host(cos), [items], at)
	menu.popup_hide.connect(func():   # (closed any way - an item, Esc, a click elsewhere: the pick goes with it)
		if is_instance_valid(cos):
			if Input.is_key_pressed(KEY_ESCAPE):   # (the menu closed by Esc: the mouse captured again too)
				cos.call_deferred("set_free_mouse", false)
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
				cos.set_meta("pick_swallow", true)
				cos.set_meta("pick_swallow_t", Time.get_ticks_msec())
			deselect(cos))


## The menu's Capture mouse: the menu closed, the asset let go, the mouse captured again (as a right click on nothing).
static func capture(cos: Node) -> void:
	_close_menu(cos)
	deselect(cos)
	cos.remove_meta("pick_swallow")
	cos.call("set_free_mouse", false)


static func target(cos: Node, info: Dictionary) -> void:
	if is_instance_valid(info["node"]):
		cos.set("target", info["node"])
		cos.hud.flash("Target: %s" % cos.label_of(info["node"]))


## Morpheas over the paused game (SaveGame.open_talos: leaving it - Esc / Back - returns to the game as it was),
## the game autosaved first, the entry selected with the asset's params.
static func edit(cos: Node, info: Dictionary) -> void:
	deselect(cos)
	SaveGame.autosave("editing an asset")
	if not SaveGame.open_talos():
		return
	var host := cos.get_tree().get_first_node_in_group("talos_host")
	if host == null:
		return
	host.call("show_tool", "morpheas")
	var m: Variant = (host.get("tools") as Dictionary).get("morpheas")
	if m is Node and (m as Node).has_method("select"):
		var emp: Variant = str(info["emp"]) if str(info.get("emp", "")) != "" else null
		(m as Node).call("select", str(info["id"]), info.get("params", {}), emp)
