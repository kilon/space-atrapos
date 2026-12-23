extends Node
## The pirates' director on a planet (no class_name: loaded by path; a child of the Cosmos made if missing -
## PirateDirector.of). Builds a camp (small: a palisade, a few tents and shacks, crates, a mast, a fire - and its lord's
## ship landed beside it, legs out and the ramp down, clear ground before the ramp), turns the camp's People out as real
## NPCs when you come near (the first three the camp's guard, the rest bands of up to five), and drives each band.
##
## THE CONTRACT with the fighting AI: the director drives members ONLY through these metas on each pirate CosmosNpc -
##   "person"      People id (String)           "camp"      camp id, "camp:<planet>:<n>" (String)
##   "band"        band id ("" = home guard)    "band_mode" "camp" | "roam" | "hunt" | "return"
##   "band_goal"   Vector3, the planet's local space - where the band heads
##   "band_target" the Node hunted, or null     "band_lead" bool - the band's leader
## Moving to band_goal and fighting is the AI's job. Out of sight a band is numbers (PirateEmpire.abstract_raid).
## State is in metas (live-reload: no member variables).

const PE := "res://scripts/sim/pirate_empire.gd"
const DIR := "res://scripts/world/life/pirate_director.gd"
const SPAWN_R := 330.0           # m: a camp's people turn out this near you (LIFE_GONE frees them past 390)
const GUARDS := 3                # the home guard (the lord and the captains first)
const BAND_MAX := 5
const ROAM_TIME := 150.0
const SIGHT := 120.0             # m: a band's lead sees a target this near (you: further)
const HURT := 0.35
const VISIT_EVERY := 150.0       # s of galaxy time: a camp at strength gets a ship down and off again this often (plus up to 2 min)


static func of(c: Node) -> Node:
	var d := c.get_node_or_null("PirateDirector")
	if d == null:
		d = (load(DIR) as GDScript).new()
		d.name = "PirateDirector"
		c.add_child(d)
	return d


func _st() -> Dictionary:
	if not has_meta("st"):
		set_meta("st", {"npc": {}, "bands": {}, "t": 0.0})
	return get_meta("st")


func _cosmos() -> Node:
	return get_parent()


# --- The camp itself -------------------------------------------------------------------------

## The camp at planet-local `at` on `pl`: its props and palisade (a node of the planet's), its ship landed.
static func build_camp(c: Node, pl: CosmosPlanet, at: Vector3) -> Node3D:
	var idx := -1
	var cs: Array = c.camps_of(pl)
	for i in cs.size():
		if (cs[i][0] as Vector3).is_equal_approx(at):
			idx = i
	var key: String = load(PE).key_of(str(pl.rec.get("id", "")), idx)
	var rec: Dictionary = load(PE).camp(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))
	var n := Node3D.new()
	n.name = "PirateCamp"
	n.add_to_group("cam_solid")
	n.set_script(load("res://scripts/world/life/pirate_camp_cam.gd"))
	n.set_meta("cam_reach", 80.0)
	n.set_meta("camp_key", key)
	pl.add_child(n)
	var u := at.normalized()
	var fwd := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis.looking_at(fwd, u), at)
	var h0 := pl.shape.height(u)
	# The ships (the lord's, the captains') are made on workers - CosmosHull.ready_design starts the design's build, the
	# director's tick sets each one down when its task is done, one at a time. Their sizes alone (hull_of) set the layout.
	var plan := _plan(key, rec)
	var lay: Dictionary = plan["lay"]
	var ok: Array = plan["ok"]
	n.set_meta("layout", lay)
	n.set_meta("designs", ok)
	n.set_meta("ships_made", 0)
	if not ok.is_empty():
		CosmosHull.ready_design(str(ok[0]))   # (its build started now, at the approach)
		var d := of(c)
		var st: Dictionary = d._st()
		if not st.has("camps"):
			st["camps"] = []
		st["camps"].append(n)
	_dress_camp(c, pl, n, lay, h0)   # (its props: ECurve pieces made on workers, set out as each is done - a coroutine, never awaited here)
	return n


const LOOK := "res://scripts/world/looks/pirate_camp_look.gd"
const TACT := "res://scripts/world/life/npc_tactics.gd"
const SMALL_PROPS := ["crate", "barrels", "rock", "rack", "loot", "lean_to", "barrier", "generator", "cable"]   # (seen from this far only: the big ones always)
const SMALL_SEEN := 150.0
const PROPS_PER_FRAME := 3


## A camp's props from pirate_camp_look.gd (ECurve pieces: tents, shacks, crates and barrels, rocks, the mast, the fire, a
## weapon rack, lean-tos, loot, and the palisade of lashed stakes with its gate posts). Each kind's mesh is made once on a
## worker and shared by every camp; the nodes are put out a few a frame. The node's meta "props_sig" is the look's signature
## it wears: a camp wearing another (the look edited, live) or none (the old primitives) is dressed again by _props_heal.
## A coroutine: callers don't await it.
static func _dress_camp(c: Node, pl: CosmosPlanet, n: Node3D, lay: Dictionary, h0: float) -> void:
	var L: GDScript = load(LOOK)
	var sig: String = _props_sig(pl)
	load("res://scripts/world/life/shock_grenade.gd").warm()   # (their shock grenades' look, built on a worker before the first throw)
	if n.get_script() == null:   # (a camp made before the camera's script: given it live)
		n.set_script(load("res://scripts/world/life/pirate_camp_cam.gd"))
	n.set_meta("cam_reach", 80.0)
	h0 = n.position.length() - pl.radius   # (the camp's own level - its flats' - not the raw ground's under its middle)
	n.set_meta("props_sig", sig)
	n.set_meta("props_busy", Time.get_ticks_msec())
	n.add_to_group("pirate_camp")   # (push_walker's: the camps standing)
	var wanted := []
	for o in lay["props"]:
		var k := str(o["kind"])
		if (L.VARIANTS as Dictionary).has(k):
			wanted.append([k, L.variant_of(k, o["pos"])])
	var posts: Array = lay["posts"]
	if not posts.is_empty():
		wanted.append(["stakes", 0])
		wanted.append(["stakes", 1])
		wanted.append(["gatepost", 0])
		wanted.append(["gate", 0])
	var tree := c.get_tree()
	while L.pump(wanted) > 0:   # (the workers' builds, a frame at a time; the first of a session takes a moment)
		await tree.process_frame
		if not is_instance_valid(n):
			return
		n.set_meta("props_busy", Time.get_ticks_msec())
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	if _props_sig(pl) != sig:   # (the look was saved, or the camps' ground set again, while its pieces were made: again)
		_dress_camp(c, pl, n, lay, h0)
		return
	for ch in n.get_children():   # (the old primitives, or the last dressing)
		if ch is MeshInstance3D or ch is MultiMeshInstance3D or ch.name == "Props":
			n.remove_child(ch)
			ch.queue_free()
	var root := Node3D.new()
	root.name = "Props"
	n.add_child(root)
	var mat: Material = L.material()
	var made := 0
	var solids := []   # ([centre: Vector2 camp-local xz, yaw, half extents: Vector2] - push_walker's boxes)
	for o in lay["props"]:
		var k := str(o["kind"])
		if not (L.VARIANTS as Dictionary).has(k):
			continue
		var piece: Dictionary = L.get_piece(k, L.variant_of(k, o["pos"]))
		if piece.is_empty() or piece["body"] == null:
			continue
		var m := MeshInstance3D.new()
		m.name = k.capitalize()
		m.mesh = piece["body"]
		m.material_override = mat
		var lp: Vector3 = o["pos"]
		lp.y += _ground(pl, n, lp, h0)
		m.position = lp
		m.rotation.y = float(o["yaw"])
		if k in SMALL_PROPS:
			m.visibility_range_end = SMALL_SEEN
			m.visibility_range_end_margin = 20.0
		root.add_child(m)
		for lt: Array in piece.get("lights", []):   # (warm lights: no shadows, faded out beyond ~60 m)
			var ol := OmniLight3D.new()
			ol.name = "Lamp"
			ol.position = lt[0]
			ol.light_color = lt[1]
			ol.light_energy = float(lt[2])
			ol.omni_range = float(lt[3])
			ol.shadow_enabled = false
			ol.distance_fade_enabled = true
			ol.distance_fade_begin = 45.0
			ol.distance_fade_length = 15.0
			m.add_child(ol)
		if k == "fire":
			m.add_child(L.fire_fx())
		var own: Array = piece.get("solids", [])
		if not own.is_empty():   # (the big pieces' own boxes - the drawn walls, legs, counters, decks, treads: [centre xz, half xz, y0, y1] in the piece's frame)
			for sb: Array in own:
				var oc: Vector2 = sb[0]
				var wc := Vector3(oc.x, 0, oc.y).rotated(Vector3.UP, m.rotation.y)
				solids.append([Vector2(lp.x + wc.x, lp.z + wc.z), m.rotation.y, sb[1], lp.y + float(sb[2]), lp.y + float(sb[3])])
		elif not k in NOT_SOLID:
			var bb: AABB = (piece["body"] as Mesh).get_aabb()
			var f: float = SOLID_SHRINK.get(k, 0.9)
			var hc := Vector3(bb.get_center().x, 0, bb.get_center().z).rotated(Vector3.UP, m.rotation.y)
			solids.append([Vector2(lp.x + hc.x, lp.z + hc.z), m.rotation.y, Vector2(bb.size.x, bb.size.z) * 0.5 * f, lp.y + bb.position.y, lp.y + bb.end.y])
		made += 1
		if made % PROPS_PER_FRAME == 0:
			await tree.process_frame
			if not is_instance_valid(n) or not n.is_inside_tree():
				return
	n.set_meta("solids", solids)
	_dress_palisade(pl, n, lay, h0, root, mat)
	camp_bodies(n)
	n.set_meta("props_busy", 0)


## The palisade: a segment of lashed stakes between each pair of neighbouring posts (two variants, one multimesh each), a tall gate
## post at each side of a gap (where the layout leaves the gate), the segments' inside (their rails) toward the camp's centre.
static func _dress_palisade(pl: CosmosPlanet, n: Node3D, lay: Dictionary, h0: float, root: Node3D, mat: Material) -> void:
	var L: GDScript = load(LOOK)
	var posts: Array = lay["posts"]
	if posts.size() < 2:
		return
	var centre: Vector3 = lay.get("centre", Vector3.ZERO)
	var seg: Array = [[], []]
	var gates := []
	var gaps := []
	var walls := []   # ([a: Vector2, b: Vector2] camp-local xz - push_walker's)
	var np := posts.size()
	for i in np:
		var a: Vector3 = posts[i]
		var b: Vector3 = posts[(i + 1) % np]
		var d := Vector2(b.x - a.x, b.z - a.z).length()
		if d > 3.6:   # (a gap: the gate - a post each side, standing out)
			gates.append(a)
			gates.append(b)
			gaps.append([a, b])
			continue
		walls.append([Vector2(a.x, a.z), Vector2(b.x, b.z)])
		var mid := (a + b) * 0.5
		var x := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var z := x.cross(Vector3.UP)
		if z.dot(mid - centre) < 0.0:
			x = -x
			z = -z
		mid.y = _ground(pl, n, mid, h0)
		seg[i % 2].append(Transform3D(Basis(x * (d / L.STAKE_LEN), Vector3.UP, z), mid))
	for v in 2:
		var pc: Dictionary = L.get_piece("stakes", v)
		if pc.is_empty() or pc["body"] == null or (seg[v] as Array).is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pc["body"]
		mm.instance_count = (seg[v] as Array).size()
		for i in (seg[v] as Array).size():
			mm.set_instance_transform(i, seg[v][i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Stakes%d" % v
		mi.multimesh = mm
		mi.material_override = mat
		root.add_child(mi)
	var gp: Dictionary = L.get_piece("gatepost", 0)
	if not gp.is_empty() and gp["body"] != null:
		for g: Vector3 in gates:
			var m := MeshInstance3D.new()
			m.name = "GatePost"
			m.mesh = gp["body"]
			m.material_override = mat
			var out := Vector3(g.x - centre.x, 0, g.z - centre.z).normalized()
			m.basis = Basis(Vector3.UP, atan2(out.x, out.z))
			m.position = Vector3(g.x, _ground(pl, n, g, h0), g.z)
			root.add_child(m)
	var solids: Array = n.get_meta("solids", [])
	for g: Vector3 in gates:
		solids.append([Vector2(g.x, g.z), 0.0, Vector2(0.58, 0.58), -0.5, 5.0])
	n.set_meta("solids", solids)
	n.set_meta("walls", walls)
	var main := []   # (the leaves in the gates - the main one and the side ones: the other gaps are the landed ships' ramps')
	for mg: Vector3 in _gates_of(lay):
		for gap: Array in gaps:
			if (((gap[0] as Vector3) + (gap[1] as Vector3)) * 0.5).distance_to(mg) < 4.0:
				main.append(gap)
	_dress_gates(pl, n, h0, root, mat, main, centre)


## The gates: two plated leaves a gap, each half its width, sliding open along the inside of the palisade (pirate_gate.gd
## runs them); shut they meet in the gap's middle.
static func _dress_gates(pl: CosmosPlanet, n: Node3D, h0: float, root: Node3D, mat: Material, gaps: Array, centre: Vector3) -> void:
	var L: GDScript = load(LOOK)
	var pc: Dictionary = L.get_piece("gate", 0)
	if gaps.is_empty() or pc.is_empty() or pc["body"] == null:
		return
	var gn := Node3D.new()
	gn.name = "Gates"
	gn.set_script(load("res://scripts/world/life/pirate_gate.gd"))
	var list := []
	for gap: Array in gaps:
		var a: Vector3 = gap[0]
		var b: Vector3 = gap[1]
		var x := Vector3(b.x - a.x, 0, b.z - a.z)
		var d := x.length()
		x /= d
		var z := x.cross(Vector3.UP)
		var mid := (a + b) * 0.5
		if z.dot(mid - centre) < 0.0:
			z = -z   # (+z outward: the braces outside)
		var xb := -z.cross(Vector3.UP)   # (x so that x, up, z is right-handed)
		var wd := d * 0.5 + 0.1
		var basis := Basis(xb * (wd / float(L.GATE_LEN)), Vector3.UP, z)
		var leaves := []
		for side in [-1.0, 1.0]:
			var at: Vector3 = mid + x * (side * d * 0.25)
			at.y = _ground(pl, n, at, h0)
			var open: Vector3 = at + x * (side * (d * 0.5 + 0.15)) - z * 0.8   # (slid past its post, along the inside)
			open.y = _ground(pl, n, open, h0)
			var m := MeshInstance3D.new()
			m.name = "GateLeaf"
			m.mesh = pc["body"]
			m.material_override = mat
			m.transform = Transform3D(basis, at)
			root.add_child(m)
			leaves.append([m, Transform3D(basis, at), Transform3D(basis, open)])
		list.append({"c": Vector3(mid.x, _ground(pl, n, mid, h0), mid.z), "leaves": leaves, "k": 0.0, "half": wd * 0.5})
	gn.set_meta("gates", list)
	root.add_child(gn)


## A camp whose props wear another look than the file's now (edited live), or none (built before the pieces), is dressed
## again - every few seconds a look, one at a time, never while it's being dressed.
func _props_heal(n) -> void:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree() or not n.has_meta("layout"):
		return
	var now := Time.get_ticks_msec()
	var busy := int(n.get_meta("props_busy", 0))
	if busy > 0 and now - busy < 90000:
		return
	if now - int(n.get_meta("props_chk", 0)) < 3000:
		return
	n.set_meta("props_chk", now)
	if str(n.get_meta("props_sig", "")) == _props_sig(n.get_parent()) and n.get_node_or_null("Props") != null:
		return
	var pl: CosmosPlanet = n.get_parent()
	var h0 := pl.shape.height((n as Node3D).position.normalized())
	var key := str(n.get_meta("camp_key", ""))
	if key != "":   # (its layout worked out again - the same plan, the same draws: a layout made newer since gets in)
		var rec: Dictionary = load(PE).camp(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))
		n.set_meta("layout", _plan(key, rec)["lay"])
		_reslot(pl, n, h0)
	_dress_camp(_cosmos(), pl, n, n.get_meta("layout"), h0)


## The camp's own ships moved to their slots in its layout (laid out again - the pads added: every slot may have moved).
func _reslot(pl: CosmosPlanet, n: Node3D, h0: float) -> void:
	var lays: Array = (n.get_meta("layout") as Dictionary)["ships"]
	for sh in n.get_meta("ships", []):
		if not is_instance_valid(sh) or not sh.has_meta("slot") or int(sh.get_meta("slot")) >= lays.size():
			continue
		var sl: Dictionary = lays[int(sh.get_meta("slot"))]
		var lp: Vector3 = sl["pos"]
		sh.set_meta("camp_xf", Transform3D(Basis.from_euler(Vector3(0, float(sl["yaw"]), 0)), lp + Vector3(0, sh.rest_height() + _ground(pl, n, lp, h0), 0)))


## What a camp's props stand by: the look's signature and the camps' ground on its world (set again - a camp's flats - and
## they're placed again on it).
static func _props_sig(pl) -> String:
	return "%s|%s|%s" % [(load(LOOK) as GDScript).signature(), str(pl.get_meta("camp_ground", "")) if pl is Node else "", PLAN_V]


const NOT_SOLID := ["fire", "cable", "stakes", "gatepost", "gate"]   # (walked over or round by hand: the fire, the cables on the ground)
const SOLID_SHRINK := {"tent": 0.7, "lean_to": 0.75, "rack": 0.8, "mast": 0.45, "shack": 0.7}   # (guy ropes, overhangs: the solid part's inside the bounds)
const WALL_HALF := 0.3   # m: the palisade's half thickness


## The camps' solid parts against you on foot (Cosmos's walker pass): the palisade's segments, the gates' leaves where they
## stand (shut: a wall across the gap), the gate posts and the bigger props - boxes from their meshes' bounds.
func push_walker(w) -> void:
	if w == null or w.planet == null:
		return
	for n in get_tree().get_nodes_in_group("pirate_camp"):
		if is_instance_valid(n) and n.is_inside_tree() and n.get_parent() == w.planet and not n.get_meta("bodies_made", false):
			_push_body(n, w, CosmosWalker.BODY_R, 0.0)   # (a camp not yet in Collide: its own boxes; else walker_bumps' Collide.push)


const SLIDE := 1.6   # m/s: someone pressed against the palisade works along it to the gate


## Everyone else the same - the people (the camp's own too) and the creatures near a camp, after they've moved (the
## director's frame runs last: process_priority). Whoever presses on the palisade slides along it toward the gate, so the
## camp's people come and go through it.
const COLLIDE := "res://scripts/world/collide/collide.gd"


## A camp's collisions as Jolt bodies in its world's Collide (the hybrid - collide.gd): its props' boxes (the walls, legs,
## decks, treads of the big ones, a box round each small one) as one body, the palisade's walls as another, each gate leaf
## a body of its own (moved as it slides - _gates_sync). Dropped with the camp. Made again when its props are.
const SHOT_LAYER := 8   # (the camps' bodies' own layer: a shot's or a sight's line asks for them alone - bolt_t)


static func camp_bodies(n: Node3D) -> void:
	var pl := n.get_parent()
	var col = load(COLLIDE).of(pl)
	if col == null:
		return
	var pre := "camp:%s/" % str(n.get_meta("camp_key", n.name))
	col.drop_prefix(pre)
	var xf := n.transform
	var props := []
	for bx: Array in n.get_meta("solids", []):
		if bx.size() < 5:
			continue
		var c2: Vector2 = bx[0]
		var hf: Vector2 = bx[2]
		var y0 := float(bx[3])
		var y1 := float(bx[4])
		var local := Transform3D(Basis(Vector3.UP, float(bx[1])), Vector3(c2.x, (y0 + y1) * 0.5, c2.y))
		props.append([col.box(Vector3(hf.x * 2.0, maxf(0.1, y1 - y0), hf.y * 2.0)), xf * local])
	col.put(pre + "props", props, 1 | SHOT_LAYER)
	var walls := []
	var ws: Array = n.get_meta("walls", [])
	var wy: Array = of_any(n)._walls_y(n) if of_any(n) else []
	for i in ws.size():
		var a: Vector2 = ws[i][0]
		var b: Vector2 = ws[i][1]
		var y := float(wy[i]) if i < wy.size() else 0.0
		var x := Vector3(b.x - a.x, 0, b.y - a.y)
		var ln := x.length()
		if ln < 0.01:
			continue
		x /= ln
		var local := Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3((a.x + b.x) * 0.5, y + WALL_TOP * 0.5, (a.y + b.y) * 0.5))
		walls.append([col.box(Vector3(ln + WALL_HALF, WALL_TOP, WALL_HALF * 2.0)), xf * local])
	col.put(pre + "walls", walls, 1 | SHOT_LAYER)
	var gates := n.get_node_or_null("Props/Gates")
	if gates:
		var j := 0
		for g: Dictionary in gates.get_meta("gates", []):
			for lf: Array in g["leaves"]:
				if is_instance_valid(lf[0]):
					col.put(pre + "gate%d" % j, [[col.box(_leaf_size(lf[0])), xf * _leaf_xf(lf[0])]], 1 | SHOT_LAYER)
				j += 1
	n.set_meta("bodies_made", true)
	n.set_meta("bodies_shot", true)   # (on the shots' layer too: bolt_t asks Jolt)
	if not n.tree_exiting.is_connected(_camp_gone.bind(n, pre)):
		n.tree_exiting.connect(_camp_gone.bind(n, pre))


static func _camp_gone(n: Node3D, pre: String) -> void:
	var col = (n.get_parent().get_node_or_null("Collide") if n.get_parent() else null)
	if col:
		col.drop_prefix(pre)


## A gate leaf's box: as wide as the leaf is stretched, its height, plate-thick; its frame without the stretch.
static func _leaf_size(m: Node3D) -> Vector3:
	var L: GDScript = load(LOOK)
	return Vector3(float(L.GATE_LEN) * m.transform.basis.x.length(), float(L.GATE_H), 0.3)


static func _leaf_xf(m: Node3D) -> Transform3D:
	var t := m.transform
	var b := t.basis.orthonormalized()
	return Transform3D(b, t.origin + b.y * float((load(LOOK) as GDScript).GATE_H) * 0.5)


## The gate leaves' bodies where the leaves stand now (they slide open and shut).
func _gates_sync(n: Node3D) -> void:
	var gates := n.get_node_or_null("Props/Gates")
	var col := n.get_parent().get_node_or_null("Collide") if n.get_parent() else null
	if gates == null or col == null:
		return
	var pre := "camp:%s/" % str(n.get_meta("camp_key", n.name))
	var j := 0
	for g: Dictionary in gates.get_meta("gates", []):
		var k := float(g.get("k", 0.0))
		for lf: Array in g["leaves"]:
			var key := pre + "gate%d" % j
			j += 1
			if not is_instance_valid(lf[0]) or float(g.get("k_body", -1.0)) == k:
				continue
			col.move(key, [n.transform * _leaf_xf(lf[0])])
		g["k_body"] = k


## The director (any - a static's way to _walls_y).
static func of_any(n: Node) -> Node:
	var c := n
	while c != null and not c.has_method("walker_bumps"):
		c = c.get_parent()
	return c.get_node_or_null("PirateDirector") if c else null


func _push_people(delta: float) -> void:
	var camps := get_tree().get_nodes_in_group("pirate_camp")
	if camps.is_empty():
		return
	for n in camps:
		if is_instance_valid(n) and n.is_inside_tree():
			_gates_sync(n)   # (a gate's solid with its leaf every frame: nothing sent while it's still)
	# (who's by which camp looked up a few times a second, those held out of its solids every other frame each, half
	# of them a frame: every person and animal of the world against every camp each frame was the director's whole cost)
	var turn := int(get_meta("push_turn", 0)) + 1
	set_meta("push_turn", turn)
	var near: Array = get_meta("push_near", [])
	for i in range(turn & 1, near.size(), 2):
		var e: Array = near[i]
		if is_instance_valid(e[0]) and is_instance_valid(e[1]) and e[0].is_inside_tree() and e[1].is_inside_tree():
			_push_body(e[0], e[1], e[2], delta * 2.0)
	var left := float(get_meta("push_t", 0.0)) - delta
	set_meta("push_t", left)
	if left > 0.0:
		return
	set_meta("push_t", 0.2)
	near = []
	var c := _cosmos()
	var lists := []
	for nm in ["npcs", "creatures"]:
		var l = c.get(nm)
		if l is Array:
			lists.append(l)
	for n in camps:
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var pl = n.get_parent()
		if not n.get_meta("bodies_made", false) and int(n.get_meta("props_busy", 1)) == 0:
			camp_bodies(n)   # (a camp dressed before the bodies were: given them)
		var reach := float((n.get_meta("layout", {}) as Dictionary).get("radius", 30.0)) + 6.0
		var cg: Vector3 = (n as Node3D).global_position
		for l: Array in lists:
			for b in l:
				if b == null or not is_instance_valid(b) or b.get("planet") != pl or b.get("deck") != null:
					continue
				if (b as Node3D).global_position.distance_squared_to(cg) > (reach + 10.0) * (reach + 10.0):
					continue
				var r := 0.45 * float(b.get("scale_k")) if b.get("scale_k") != null else 0.45
				near.append([n, b, r])
	set_meta("push_near", near)


## One body held out of camp `n`'s solids (camp-local, flat); `slide` > 0: pressed on a wall, it's moved along the ring
## toward the main gate that far a second.
func _push_body(n: Node3D, b: Node3D, r: float, slide: float) -> void:
	var lp: Vector3 = n.to_local(b.global_position)
	var lay: Dictionary = n.get_meta("layout", {})
	if Vector2(lp.x, lp.z).length() > float(lay.get("radius", 30.0)) + 6.0 or absf(lp.y) > 10.0:
		return
	var col := n.get_parent().get_node_or_null("Collide")
	if col and n.get_meta("bodies_made", false):   # (the hybrid: the camp's parts are Jolt bodies - one native query)
		var pl := n.get_parent() as Node3D
		var fl := pl.to_local(b.global_position)
		var mv: Vector3 = col.push(fl, r)
		if mv == Vector3.ZERO:
			return
		if slide > 0.0 and lay.has("gate"):   # (pressed on the palisade: round the ring, the short way, to the nearest gate)
			var q := n.to_local(pl.to_global(fl + mv))
			var cen := Vector2(float(lay["centre"].x), float(lay["centre"].z))
			var rel := Vector2(q.x, q.z) - cen
			var g: Vector3 = _gate_near(lay, rel.angle())
			if rel.length() > float(lay.get("radius", 30.0)) * 0.7:   # (out by the wall, not among the tents)
				var turn := angle_difference(rel.angle(), (Vector2(g.x, g.z) - cen).angle())
				if absf(turn) > 0.01:
					var p2 := Vector2(q.x, q.z) + rel.orthogonal().normalized() * (-signf(turn)) * minf(SLIDE * slide, absf(turn) * rel.length())
					b.global_position = n.to_global(Vector3(p2.x, q.y, p2.y))
					return
		b.global_position = pl.to_global(fl + mv)
		return
	var p := Vector2(lp.x, lp.z)
	var p0 := p
	var wy := _walls_y(n)
	var walls: Array = n.get_meta("walls", [])
	for i in walls.size():
		if lp.y > wy[i] + WALL_TOP - 0.15:
			continue   # (over its top: on it, climbing over it - no wall up here)
		p = _out_seg(p, walls[i][0], walls[i][1], r + WALL_HALF)
	var walled := p != p0
	var gates := n.get_node_or_null("Props/Gates")
	if gates:
		var glen := float((load(LOOK) as GDScript).GATE_LEN) * 0.5
		for g: Dictionary in gates.get_meta("gates", []):
			for lf: Array in g["leaves"]:
				var m = lf[0]
				if not is_instance_valid(m):
					continue
				var t: Transform3D = (m as Node3D).transform
				var hx: Vector3 = t.basis.x * glen
				p = _out_seg(p, Vector2(t.origin.x - hx.x, t.origin.z - hx.z), Vector2(t.origin.x + hx.x, t.origin.z + hx.z), r + 0.15)
	var sol: Array = []   # (only the boxes within reach of the body: a camp has hundreds, a body touches a few)
	for bx: Array in n.get_meta("solids", []):
		var reach: float = (bx[2] as Vector2).length() + r + 1.0
		if (bx[0] as Vector2).distance_squared_to(p) < reach * reach:
			sol.append(bx)
	var ey := lp.y   # (the feet, lifted by what's stepped onto under the body's reach: a stair's treads are shallower than the body is wide)
	for _k in 3:
		for bx: Array in sol:
			if bx.size() > 4 and float(bx[4]) > ey and float(bx[4]) - ey <= 0.5 and float(bx[3]) < ey + 1.0 and _out_box(p, bx[0], float(bx[1]), bx[2], r) != p:
				ey = float(bx[4])
	for bx: Array in sol:
		if bx.size() > 4 and (ey > float(bx[4]) - 0.15 or ey + 1.8 < float(bx[3]) or float(bx[4]) - ey <= 0.5):
			continue   # (stood on its top, under it, or its top is only a step up: a stair's tread, a kerb - floor_top lifts you onto it)
		p = _out_box(p, bx[0], float(bx[1]), bx[2], r)
	if walled and slide > 0.0 and lay.has("gate"):   # (round the ring, the short way, to the nearest gate)
		var cen := Vector2(float(lay["centre"].x), float(lay["centre"].z))
		var rel := p - cen
		var g: Vector3 = _gate_near(lay, rel.angle())
		var turn := angle_difference(rel.angle(), (Vector2(g.x, g.z) - cen).angle())
		if absf(turn) > 0.01:
			p += rel.orthogonal().normalized() * (-signf(turn)) * minf(SLIDE * slide, absf(turn) * rel.length())
	if p != p0:
		b.global_position = n.to_global(Vector3(p.x, lp.y, p.y))


# --- Gates, patrols, the garrison ----------------------------------------------------------------------------------------
# Our own routing, not a NavigationMesh: the camps stand on spherical procedural ground built on workers and the palisade is
# one ring with a few gaps - a navmesh baked per camp (and again as its ground heals) would cost far more than the few lines
# of ring geometry below, run per walker only near a camp.

const GATE_HALF := 2.4     # m either side of a gate's middle: its way through (the gap is wider, its posts inside it)
const GATE_IN := 3.5       # m either side of the wall: a gate's two waypoints (the leaves open from NEAR 6.5)
const ROUTE_NEAR := 30.0   # m past the wall: farther off, no camp is in the way
const PATROLS := 2         # pirates of a camp out on the round (after the GUARDS)
const PATROL_OUT := 14.0   # m outside the wall: the round
const PATROL_PTS := 10


## The layout's gates (camp-local, flat): the main one and the side ones (an older layout: the main one alone).
static func _gates_of(lay: Dictionary) -> Array:
	if lay.has("gates"):
		return lay["gates"]
	return [lay["gate"]] if lay.has("gate") else []


## The gate nearest round the ring to angle `ang` (about the layout's centre).
static func _gate_near(lay: Dictionary, ang: float) -> Vector3:
	var cen := Vector2(float(lay["centre"].x), float(lay["centre"].z))
	var best: Vector3 = lay["gate"]
	var bd := INF
	for g: Vector3 in _gates_of(lay):
		var d := absf(angle_difference(ang, (Vector2(g.x, g.z) - cen).angle()))
		if d < bd:
			bd = d
			best = g
	return best


## The camps in the scene (one look a frame, shared).
static func _camp_nodes(tree: SceneTree) -> Array:
	var f := Engine.get_process_frames()
	var cache: Array = Engine.get_meta("pirate_camps_f", [-1, []])
	if int(cache[0]) != f:
		cache = [f, tree.get_nodes_in_group("pirate_camp")]
		Engine.set_meta("pirate_camps_f", cache)
	return cache[1]


## Someone on foot near a camp, moving `move` (world, its length the pace) toward `goal` (world; INF: on along `move`):
## the way turned so it goes through a gate - never into the palisade. Into or out of the camp: to the gate nearest the
## way, its near side, through, its far side, on; outside, a line through the camp walked round it instead. A garrison
## man is held inside: a goal past the wall becomes the inside of the gate nearest it (he holds it, firing out).
static func route(n: Node3D, move: Vector3, goal: Vector3) -> Vector3:
	if move.length_squared() < 1e-6 or not n.is_inside_tree():
		return move
	var me := n.global_position
	var pl = n.get("planet")
	for cn in _camp_nodes(n.get_tree()):
		if not is_instance_valid(cn) or cn.get_parent() != pl:
			continue
		var lay: Dictionary = cn.get_meta("layout", {})
		if not lay.has("ring"):
			continue   # (laid out before the gates: the palisade's slide alone)
		var R := float(lay["ring"])
		var cen := Vector2(float(lay["centre"].x), float(lay["centre"].z))
		var lp := (cn as Node3D).to_local(me)
		var p := Vector2(lp.x, lp.z) - cen
		if p.length() > R + ROUTE_NEAR or absf(lp.y) > 12.0:
			continue
		var bi := (cn as Node3D).global_basis.inverse()
		var lm: Vector3 = bi * move
		var q := p + Vector2(lm.x, lm.z).normalized() * 25.0
		if goal != Vector3.INF:
			var lg := (cn as Node3D).to_local(goal)
			q = Vector2(lg.x, lg.z) - cen
		var held := false
		if n.get_meta("garrison", false) and q.length() > R - 1.5:
			var gi: Vector3 = _gate_near(lay, q.angle())
			q = (Vector2(gi.x, gi.z) - cen).normalized() * (R - GATE_IN)
			held = true
		var gang: Array = []
		for g: Vector3 in _gates_of(lay):
			gang.append((Vector2(g.x, g.z) - cen).angle())
		var t := _route_2d(p, q, R, gang)
		if not held and t.is_equal_approx(q):
			return move
		var d := t - p
		if d.length() < 0.6:
			return Vector3.ZERO   # (there: holding)
		var w: Vector3 = (cn as Node3D).global_basis * Vector3(d.x, 0.0, d.y)
		return w.normalized() * move.length()
	return move


## The next point on the way from p to q (both about the ring's centre, flat) for a ring wall of radius R with gates at
## the angles `gang`.
static func _route_2d(p: Vector2, q: Vector2, R: float, gang: Array) -> Vector2:
	var inp := p.length() < R
	var inq := q.length() < R
	if inp and inq:
		return q   # (inside, the ring's convex: straight)
	if not inp and not inq:
		return _around(p, q, R)
	if gang.is_empty():
		return q
	var ap := p.angle()
	var aq := q.angle()
	var g := float(gang[0])
	var bd := INF
	for a in gang:
		var dd := absf(angle_difference(ap, float(a))) + absf(angle_difference(float(a), aq))
		if dd < bd:
			bd = dd
			g = float(a)
	var dir := Vector2.from_angle(g)
	var near_pt := dir * (R - GATE_IN if inp else R + GATE_IN)
	var far_pt := dir * (R + GATE_IN if inp else R - GATE_IN)
	var along := p.dot(dir)
	if absf(along - R) <= GATE_IN + 0.3 and absf(p.cross(dir)) < GATE_HALF:   # (in the gateway, or before it: straight through)
		return far_pt if p.distance_to(far_pt) > 0.8 else q
	if p.distance_to(near_pt) < 1.0:
		return far_pt
	return near_pt if inp else _around(p, near_pt, R)


## Outside the ring: toward t, or - the line through the camp - a step round the wall the short way.
static func _around(p: Vector2, t: Vector2, R: float) -> Vector2:
	var ab := t - p
	var k := clampf(-p.dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	if (p + ab * k).length() >= R + 1.0:
		return t
	var rr := R + GATE_IN + 2.0
	var rp := p.length()
	if rp < rr - 0.5:
		return p.normalized() * rr   # (off the stakes first)
	var a := p.angle()
	var d := angle_difference(a, t.angle())
	# (then round, steps short enough that each chord keeps 2 m off the stakes: never pressed on them)
	return Vector2.from_angle(a + signf(d) * minf(absf(d), 2.0 * acos(clampf((R + 2.0) / rp, -1.0, 1.0)))) * rp


## A patrol's next point (world; INF: no camp to walk round): PATROL_PTS round its camp PATROL_OUT outside the wall, each
## patrol its own way round (meta "patrol": its number) - out through a gate, round, in again when called home.
static func patrol_goal(n: Node3D) -> Vector3:
	var key := str(n.get_meta("camp", ""))
	for cn in _camp_nodes(n.get_tree()):
		if not is_instance_valid(cn) or str(cn.get_meta("camp_key", "")) != key or cn.get_parent() != n.get("planet"):
			continue
		var lay: Dictionary = cn.get_meta("layout", {})
		if not lay.has("ring"):
			return Vector3.INF
		var cen := Vector2(float(lay["centre"].x), float(lay["centre"].z))
		var i := int(n.get_meta("patrol_i", -1))
		var way := 1 if int(n.get_meta("patrol", 0)) % 2 == 0 else -1
		var rr := float(lay["ring"]) + PATROL_OUT
		var lp := (cn as Node3D).to_local(n.global_position)
		if i < 0:   # (the point nearest first)
			i = posmod(roundi((Vector2(lp.x, lp.z) - cen).angle() / TAU * PATROL_PTS) + way, PATROL_PTS)
		var a := TAU * float(i) / PATROL_PTS
		var pt := cen + Vector2.from_angle(a) * rr
		if Vector2(lp.x, lp.z).distance_to(pt) < 3.0:
			i = posmod(i + way, PATROL_PTS)
			a = TAU * float(i) / PATROL_PTS
			pt = cen + Vector2.from_angle(a) * rr
		n.set_meta("patrol_i", i)
		var pl = n.get("planet")
		var w := (cn as Node3D).to_global(Vector3(pt.x, 0.0, pt.y))
		if pl is CosmosPlanet:   # (on the ground there)
			var dd := ((w - pl.global_position) as Vector3).normalized()
			w = pl.global_position + dd * (pl.radius + maxf(pl.shape.height(pl.dir_local(dd)), 0.0))
		return w
	return Vector3.INF


const WALL_TOP := 2.9   # m: the palisade's stakes' height (a shot over it flies on)


## The ground's height (camp-local y) under each palisade wall's middle - its stakes stand on it: worked out once a camp
## (meta "walls_y", made when missing - an old camp's too).
func _walls_y(n: Node3D) -> Array:
	var walls: Array = n.get_meta("walls", [])
	var wy: Array = n.get_meta("walls_y", [])
	if wy.size() == walls.size():
		return wy
	wy = []
	var pl = n.get_parent()
	if pl is CosmosPlanet:
		var h0: float = n.position.length() - (pl as CosmosPlanet).radius
		for w: Array in walls:
			var m: Vector2 = ((w[0] as Vector2) + (w[1] as Vector2)) * 0.5
			wy.append(_ground(pl, n, Vector3(m.x, 0.0, m.y), h0))
	else:
		wy.resize(walls.size())
		wy.fill(0.0)
	n.set_meta("walls_y", wy)
	return wy


## (CosmosWalker.floor_at) The top of a camp's palisade or of a bigger prop under planet-local `local` - stood on, climbed
## over - if it's no higher than a step over it: metres over the planet's radius, or -INF.
func floor_top(pl: Node, local: Vector3) -> float:
	var best := -INF
	for n in get_tree().get_nodes_in_group("pirate_camp"):
		if not is_instance_valid(n) or n.get_parent() != pl:
			continue
		var n3 := n as Node3D
		var lp: Vector3 = n3.transform.affine_inverse() * local
		var lay: Dictionary = n3.get_meta("layout", {})
		var p := Vector2(lp.x, lp.z)
		if p.length() > float(lay.get("radius", 30.0)) + 4.0 or absf(lp.y) > 12.0:
			continue
		var top := -INF
		var wy := _walls_y(n3)
		var walls: Array = n3.get_meta("walls", [])
		for i in walls.size():
			if _seg_d(p, walls[i][0], walls[i][1]) < WALL_HALF + 0.12:
				top = maxf(top, float(wy[i]) + WALL_TOP)
		for bx: Array in n3.get_meta("solids", []):
			if bx.size() > 4 and _in_box(p, bx[0], float(bx[1]), bx[2], 0.2) and float(bx[4]) <= lp.y + 0.7:
				top = maxf(top, float(bx[4]))
		if top > -INF and top <= lp.y + 0.7:
			best = maxf(best, (n3.transform * Vector3(lp.x, top, lp.z)).length() - (pl as CosmosPlanet).radius)
	return best


static func _seg_d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var k := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * k)
const GATE_TOP := 2.8


## A shot's line (world a + dir * s, s up to `limit`) through the camps on `pl`: where it first strikes the palisade, a gate
## leaf, a gate post or a bigger prop - or INF (BoltBlock). One ray through their Jolt bodies; a camp whose bodies aren't made
## yet: its boxes one by one, in its own frame (a camp has hundreds: 0.4 ms a line, in a fight three a frame).
func bolt_t(pl: Node, a: Vector3, dir: Vector3, limit: float) -> float:
	var best := INF
	var asked := false
	for n in get_tree().get_nodes_in_group("pirate_camp"):
		if not is_instance_valid(n) or not n.is_inside_tree() or n.get_parent() != pl:
			continue
		if n.has_meta("bodies_shot"):
			if not asked:
				asked = true
				var col := pl.get_node_or_null("Collide")
				if col:
					best = minf(best, col.ray((pl as Node3D).to_local(a), (pl as Node3D).global_basis.inverse() * dir, minf(limit, best), SHOT_LAYER))
			continue
		var lay: Dictionary = n.get_meta("layout", {})
		var rad := float(lay.get("radius", 30.0)) + 4.0
		var o: Vector3 = n.to_local(a)
		var d: Vector3 = (n as Node3D).global_basis.inverse() * dir
		var m: Vector3 = o + d * (limit * 0.5)
		if Vector2(m.x, m.z).length() > rad + limit * 0.5 or absf(m.y) > limit * 0.5 + 12.0:
			continue
		var lim := minf(limit, best)
		lim = _boxes_t(_bolt_boxes(n), o, d, lim)
		var gates := n.get_node_or_null("Props/Gates")
		if gates:
			var glen := float((load(LOOK) as GDScript).GATE_LEN) * 0.5
			for g: Dictionary in gates.get_meta("gates", []):
				for lf: Array in g["leaves"]:
					var leaf = lf[0]
					if not is_instance_valid(leaf):
						continue
					var t: Transform3D = (leaf as Node3D).transform
					var bx := t.basis.x
					lim = minf(lim, _box_t(o, d, Vector2(t.origin.x, t.origin.z), atan2(-bx.z, bx.x), Vector2(glen * Vector2(bx.x, bx.z).length(), 0.15), t.origin.y - 0.2, t.origin.y + GATE_TOP, lim))
		if lim < minf(limit, best):   # (struck something - lim left at the limit is a miss)
			best = lim
	return best


## A camp's walls and bigger props as one flat list, BOX_N numbers each - centre x, z, reach (its half diagonal), its
## turn, half extents x, z, bottom, top: gathered once (meta "bolt_boxes", again when their count changes).
const BOX_N := 8


func _bolt_boxes(n: Node3D) -> PackedFloat32Array:
	var wl: Array = n.get_meta("walls", [])
	var sl: Array = n.get_meta("solids", [])
	var had: Array = n.get_meta("bolt_boxes", [])
	if had.size() == 3 and int(had[0]) == wl.size() and int(had[1]) == sl.size():
		return had[2]
	var out := PackedFloat32Array()
	var wys := _walls_y(n)
	for i in wl.size():
		var ab: Vector2 = (wl[i][1] as Vector2) - (wl[i][0] as Vector2)
		var c: Vector2 = ((wl[i][0] as Vector2) + (wl[i][1] as Vector2)) * 0.5
		var gy: float = wys[i] if i < wys.size() else 0.0
		var yaw := atan2(-ab.y, ab.x)
		var h := Vector2(ab.length() * 0.5, WALL_HALF)
		out.append_array(PackedFloat32Array([c.x, c.y, h.length(), yaw, h.x, h.y, gy - 0.6, gy + WALL_TOP]))
	for b: Array in sl:
		var c: Vector2 = b[0]
		var h: Vector2 = b[2]
		var tall := b.size() > 4
		out.append_array(PackedFloat32Array([c.x, c.y, h.length(), float(b[1]), h.x, h.y, float(b[3]) if tall else -0.5, float(b[4]) if tall else 2.5]))
	n.set_meta("bolt_boxes", [wl.size(), sl.size(), out])
	return out


## The first of `bx` (_bolt_boxes) the ray o + d * s enters, s up to `lim` - `lim` if none (as _box_t, box by box). Those the
## line doesn't pass near are dropped by two products: a camp has a hundred, and a sight line across it nears a few.
static func _boxes_t(bx: PackedFloat32Array, o: Vector3, d: Vector3, lim: float) -> float:
	var fl := sqrt(d.x * d.x + d.z * d.z)
	var ux := d.x / fl if fl > 1e-6 else 1.0
	var uz := d.z / fl if fl > 1e-6 else 0.0
	for i in range(0, bx.size(), BOX_N):
		var x := bx[i] - o.x
		var z := bx[i + 1] - o.z
		var r := bx[i + 2]
		if absf(x * uz - z * ux) > r:
			continue
		var along := x * ux + z * uz
		if along < -r or along > lim * fl + r:
			continue
		lim = minf(lim, _box_t(o, d, Vector2(bx[i], bx[i + 1]), bx[i + 3], Vector2(bx[i + 4], bx[i + 5]), bx[i + 6], bx[i + 7], lim))
	return lim


## Where a ray (camp-local o + d * s) enters a box (centre c in xz, turned `yaw` about up, half extents `half` in x/z,
## y from y0 to y1) - INF if it misses within `limit`, or starts inside it (a shot from against it isn't stopped at once).
static func _box_t(o: Vector3, d: Vector3, c: Vector2, yaw: float, half: Vector2, y0: float, y1: float, limit: float) -> float:
	var inv := Basis(Vector3.UP, yaw).inverse()
	var q := inv * Vector3(o.x - c.x, o.y, o.z - c.y)
	var v := inv * d
	var lo := Vector3(-half.x, y0, -half.y)
	var hi := Vector3(half.x, y1, half.y)
	var t0 := 0.0
	var t1 := limit
	var inside := true
	for i in 3:
		if q[i] < lo[i] or q[i] > hi[i]:
			inside = false
		if absf(v[i]) < 1e-8:
			if q[i] < lo[i] or q[i] > hi[i]:
				return INF
			continue
		var ta := (lo[i] - q[i]) / v[i]
		var tb := (hi[i] - q[i]) / v[i]
		if ta > tb:
			var x := ta
			ta = tb
			tb = x
		t0 = maxf(t0, ta)
		t1 = minf(t1, tb)
		if t0 > t1:
			return INF
	return INF if inside else t0


## `p` kept `r` from the segment a-b (pushed out to the side it's on).
static func _out_seg(p: Vector2, a: Vector2, b: Vector2, r: float) -> Vector2:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p
	var q := a + ab * clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	var d := p - q
	var dl := d.length()
	if dl >= r:
		return p
	if dl < 0.0001:
		d = Vector2(-ab.y, ab.x).normalized()
		dl = 1.0
	return q + d / dl * r


## `p` kept `r` out of a box (centre `c`, turned `yaw` about up as a node's rotation.y, half extents `half`).
## Is p within the oriented box (centre c, yaw, half), grown by m - where a body's edge touches a tread or a kerb.
static func _in_box(p: Vector2, c: Vector2, yaw: float, half: Vector2, m: float) -> bool:
	var q3 := Basis(Vector3.UP, yaw).inverse() * Vector3(p.x - c.x, 0, p.y - c.y)
	return absf(q3.x) <= half.x + m and absf(q3.z) <= half.y + m


static func _out_box(p: Vector2, c: Vector2, yaw: float, half: Vector2, r: float) -> Vector2:
	var bs := Basis(Vector3.UP, yaw)
	var q3 := bs.inverse() * Vector3(p.x - c.x, 0, p.y - c.y)
	var q := Vector2(q3.x, q3.z)
	if absf(q.x) > half.x + r or absf(q.y) > half.y + r:
		return p
	var cl := q.clamp(-half, half)
	var d := q - cl
	var dl := d.length()
	if dl >= r:
		return p
	if dl > 0.0001:
		q = cl + d / dl * r
	else:   # (inside: out by the nearest side)
		var ex := half.x + r - absf(q.x)
		var ez := half.y + r - absf(q.y)
		if ex < ez:
			q.x = signf(q.x if q.x != 0.0 else 1.0) * (half.x + r)
		else:
			q.y = signf(q.y if q.y != 0.0 else 1.0) * (half.y + r)
	var o := bs * Vector3(q.x, 0, q.y)
	return Vector2(o.x + c.x, o.z + c.y)


## A camp's plan: its ships (design ids that fit) and its layout - from the designs' sizes alone (no ship made).
static func _plan(key: String, rec: Dictionary) -> Dictionary:
	if rec.has("plan_ships"):   # (fixed the first time: the camp's ground and layout never change as its captains die)
		var fixed: Array = rec["plan_ships"]
		return _plan_of(key, rec, fixed)
	var designs: Array = load(PE).ships_of(key) if People.populated else (rec["ships"] as Array).duplicate()
	var plan := _plan_of(key, rec, designs)
	if People.populated:
		rec["plan_ships"] = (plan["ok"] as Array).duplicate() if not (plan["ok"] as Array).is_empty() else designs.duplicate()
	return plan


## Layouts worked out are kept (Engine meta "pirate_plans": key -> {sig, plan}): a camp's layout is made once, not each look.
static func _plan_cached(key: String, rec: Dictionary) -> bool:
	if not rec.has("plan_ships"):
		return false
	var cache: Dictionary = Engine.get_meta("pirate_plans", {})
	return cache.has(key) and str(cache[key]["sig"]) == str([int(rec["size"]), rec["plan_ships"], PLAN_V])


static func _plan_of(key: String, rec: Dictionary, designs: Array) -> Dictionary:
	var cache: Dictionary = Engine.get_meta("pirate_plans", {})
	Engine.set_meta("pirate_plans", cache)
	var sig := str([int(rec["size"]), designs, PLAN_V])
	if cache.has(key) and str(cache[key]["sig"]) == sig:
		return (cache[key]["plan"] as Dictionary).duplicate(true)
	var plan := _plan_made(key, rec, designs)
	cache[key] = {"sig": sig, "plan": plan}
	return plan.duplicate(true)


## The plan of a camp not planned yet, worked out on a worker (20 to 60 ms: never a frame's) - true once it's there.
static func _plan_soon(key: String, rec: Dictionary) -> bool:
	if not People.populated or _plan_cached(key, rec):
		return true   # (no people: planned as it's asked - `_plan`)
	var jobs: Dictionary = Engine.get_meta("pirate_plan_jobs", {})
	Engine.set_meta("pirate_plan_jobs", jobs)
	if not jobs.has(key):
		var designs: Array = (rec["plan_ships"] as Array).duplicate() if rec.has("plan_ships") else load(PE).ships_of(key)
		var ho := _halves(designs)
		var P: GDScript = load(PE)   # (loaded here: no load() on a worker)
		var size := int(rec["size"])
		var box := {}
		jobs[key] = {"box": box, "ok": ho[1], "designs": designs, "size": size,
			"job": Jobs.add(func(): box["lay"] = _lay_out(P, key, size, ho[0]), false, "camp plan")}
		return false
	var j: Dictionary = jobs[key]
	if not Jobs.done(int(j["job"])):
		return false
	Jobs.wait(int(j["job"]))
	jobs.erase(key)
	var lay: Dictionary = (j["box"] as Dictionary).get("lay", {})
	if lay.is_empty() or int(rec["size"]) != int(j["size"]):
		return false   # (the camp's grown meanwhile: again)
	var plan := {"lay": lay, "ok": (j["ok"] as Array).slice(0, (lay["ships"] as Array).size())}
	if not rec.has("plan_ships"):
		rec["plan_ships"] = (plan["ok"] as Array).duplicate() if not (plan["ok"] as Array).is_empty() else (j["designs"] as Array).duplicate()
		if (rec["plan_ships"] as Array).size() < (j["designs"] as Array).size():
			return false   # (some left out: laid out again for those it's fixed to, as it always will be)
	var cache: Dictionary = Engine.get_meta("pirate_plans", {})
	Engine.set_meta("pirate_plans", cache)
	# (kept under the ships it's fixed to, as `_plan` asks for it from now on)
	cache[key] = {"sig": str([int(rec["size"]), rec["plan_ships"], PLAN_V]), "plan": plan}
	return true


## Whether camp `i` of `pl` can be built without its plan made in the same frame.
static func plan_ready(pl: CosmosPlanet, i: int) -> bool:
	var key: String = load(PE).key_of(str(pl.rec.get("id", "")), i)
	return _plan_soon(key, load(PE).camp(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", ""))))


## Of ships `designs`: [their half lengths, those there are].
static func _halves(designs: Array) -> Array:
	var halves: Array = []
	var ok: Array = []
	for dsg in designs:
		if ShipDesigns.types().has(dsg):
			halves.append(float(ShipDesigns.hull_of(str(dsg))["reach"]))
			ok.append(dsg)
	if halves.is_empty():
		halves = [12.0]
	return [halves, ok]


static func _plan_made(key: String, rec: Dictionary, designs: Array) -> Dictionary:
	var ho := _halves(designs)
	var lay := _lay_out(load(PE), key, int(rec["size"]), ho[0])
	return {"lay": lay, "ok": (ho[1] as Array).slice(0, (lay["ships"] as Array).size())}


## (any thread; `P`: pirate_empire.gd) The layout of a camp of `size` for ships of half lengths `halves`.
static func _lay_out(P: GDScript, key: String, size: int, halves: Array) -> Dictionary:
	# (PADS more slots in the row, each for the camp's biggest hull: where its visitors - recruits' ships, a counterattack's -
	# land inside the palisade; the layout drops them first if the camp would grow too big - then they land outside)
	var big: float = halves.max()
	var lay: Dictionary = {}
	for k in range(PADS, 0, -1):   # (as many pads as keep the camp under PAD_MAX_R)
		var all := halves.duplicate()
		for i in k:
			all.append(big)
		var l: Dictionary = P._layout(hash(key), size, all, maxf(6.0, float(halves[0]) * 0.4), 2.5)
		if float(l["radius"]) <= PAD_MAX_R:
			lay = l
			break
	if lay.is_empty():
		lay = P.layout(hash(key), size, halves, maxf(6.0, float(halves[0]) * 0.4), 2.5)
	var slots: Array = lay["ships"]
	lay["pads"] = slots.slice(halves.size())
	lay["ships"] = slots.slice(0, halves.size())
	return lay


const PADS := 2                  # landing pads inside a camp for its visitors
const PAD_MAX_R := 95.0         # m: a camp with its pads at most this big (else fewer pads; none - the visitors land outside)
const PLAN_V := "yard1"         # (the layouts' version: a camp laid out before is laid out again)


## A free pad inside the camp for a visitor of half length `half` (camp-local {pos, yaw, h, pad}); {} none free / too small.
func _pad_spot(pl: CosmosPlanet, n: Node3D, half: float) -> Dictionary:
	var pads: Array = (n.get_meta("layout") as Dictionary).get("pads", [])
	var taken := {}
	for s in _cosmos().npc_ships:
		if is_instance_valid(s) and (s.get_meta("camp_node") if s.has_meta("camp_node") else null) == n and s.has_meta("pad"):
			taken[int(s.get_meta("pad"))] = true
	var h0 := pl.shape.height(n.transform.origin.normalized())
	for i in pads.size():
		var sl: Dictionary = pads[i]
		if taken.has(i) or float(sl.get("half", 0.0)) + 0.01 < half:
			continue
		var lp: Vector3 = sl["pos"]
		return {"pos": lp, "yaw": float(sl["yaw"]), "h": _ground(pl, n, lp, h0), "pad": i}
	return {}


const GROUND_MARGIN := 8.0       # m: the camp's cleared, level ground reaches this far past its palisade
const GROUND_BLEND := 25.0       # m: and the ground is blended back to the land's over this

## The camps' yards told to the planet's ground (terrain.gdshader's camp_yard: trodden earth inside each palisade): each camp's
## middle, planet-local, and its ring. Set only when they've changed.
static func _yards(pl: CosmosPlanet, camps: Array) -> void:
	var mat = pl.get("material")
	if not mat is ShaderMaterial:
		return
	var list := PackedVector4Array()
	for i in mini(camps.size(), 8):
		var at: Vector3 = camps[i][0]
		var key: String = load(PE).key_of(str(pl.rec.get("id", "")), i)
		var rec: Dictionary = load(PE).camp(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))
		if not _plan_cached(key, rec):
			continue
		var lay: Dictionary = _plan(key, rec)["lay"]
		var u := at.normalized()
		var fwd := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()   # (as build_camp stands it)
		var c := Transform3D(Basis.looking_at(fwd, u), at) * (lay["centre"] as Vector3)
		list.append(Vector4(c.x, c.y, c.z, float(lay["ring"])))
	if (mat as ShaderMaterial).get_meta("camp_yards", PackedVector4Array()) == list:
		return
	(mat as ShaderMaterial).set_meta("camp_yards", list)
	(mat as ShaderMaterial).set_shader_parameter("camp_yard_n", list.size())
	list.resize(8)
	(mat as ShaderMaterial).set_shader_parameter("camp_yard", list)


## A planet's camps' ground: each camp a PlanetShape flat - level at the camp's own height, nothing growing (trees, plants,
## rock scatter keep off `cleared`) past its palisade plus a margin - as the towns' are. The flats are set again (the
## planet's others kept, the camps' tagged "camp") when they're not all there (a world's flats set again by something
## else wipes them: self-healing), and the ground near you rebuilt in place (CosmosPlanet._rebuild_near: queued, a few
## patches a frame, on workers). Returns true when it changed them.
static func ensure_ground(pl: CosmosPlanet, camps: Array, here: Vector3) -> bool:
	var sh: PlanetShape = pl.shape
	var now := Time.get_ticks_msec()
	if now - int(pl.get_meta("camp_ground_t", -99999)) < 10000 and int(pl.get_meta("camp_ground_n", -1)) == camps.size():
		return false   # (looked at lately: the plans worked out every ten seconds, not each tick)
	pl.set_meta("camp_ground_t", now)
	pl.set_meta("camp_ground_n", camps.size())
	var want: Array = []
	var sig := ""
	var wcamp: Array = []   # (the camps in `want`: those planned so far)
	for i in camps.size():
		var cp: Vector3 = camps[i][0]
		var key: String = load(PE).key_of(str(pl.rec.get("id", "")), i)
		var rec: Dictionary = load(PE).camp(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))
		if not _plan_soon(key, rec):   # (being worked out on a worker: looked at again soon)
			pl.set_meta("camp_ground_t", now - 9600)
			continue
		var rr: float = float((_plan(key, rec)["lay"] as Dictionary)["radius"]) + GROUND_MARGIN
		want.append([cp.normalized(), cos(rr / pl.radius), cos((rr + GROUND_BLEND) / pl.radius), cp.length() - pl.radius, cos((rr + 4.0) / pl.radius), null, "camp"])
		wcamp.append(i)
		sig += "%s:%d;" % [key, roundi(rr)]
	var have := 0
	var mine := ""
	for f in sh.flats:
		if f.size() > 6 and str(f[6]) == "camp":
			have += 1
	mine = str(pl.get_meta("camp_ground", ""))
	if have == want.size() and mine == sig:
		_yards(pl, camps)
		return false
	var list: Array = []
	for f in sh.flats:
		if not (f.size() > 6 and str(f[6]) == "camp"):
			list.append(f)
	list.append_array(want)
	sh.set_flats(list)
	pl.set_meta("camp_ground", sig)
	_yards(pl, camps)
	for j in want.size():   # (the ground and its plants near you built again: on workers, queued)
		var cp: Vector3 = camps[wcamp[j]][0]
		if cp.distance_to(here) < 2500.0:
			pl._rebuild_near(cp, float(cos_to_m(want[j][1], pl.radius)) + GROUND_BLEND + 10.0)
	return true


static func cos_to_m(c: float, radius: float) -> float:
	return acos(clampf(c, -1.0, 1.0)) * radius


## How far the ground at camp-local `lp` lies above the camp's own (m).
static func _ground(pl: CosmosPlanet, n: Node3D, lp: Vector3, h0: float) -> float:
	# (the ground's point there in the camp's own frame - its y: the camp is level (a plane), the world round; the radial
	# height over the camp's own (height - h0) would add the sphere's bow to the plane's own - things standing off it)
	var d: Vector3 = (n.transform * lp).normalized()
	var g: Vector3 = n.transform.affine_inverse() * (d * (pl.radius + pl.shape.height(d)))
	return clampf(g.y, -3.0, 3.0)


## A landed camp ship's each frame (CosmosNpcShip's traffic hook): held to its place in the camp, legs out, ramp down.
func fly(s: CosmosNpcShip, delta: float) -> void:
	var n = (s.get_meta("camp_node") if s.has_meta("camp_node") else null)
	if n == null or not is_instance_valid(n) or n.is_queued_for_deletion():
		s.set("traffic", null)
		_cosmos().npc_ships.erase(s)
		s.queue_free()
		return
	if not (n as Node3D).is_inside_tree():
		return   # (its camp out of the tree a moment - a world's moved: kept, held where it was)
	# Its round (meta "cs": state down / wait - on its spot, legs out, ramp down; up - ramp in, legs in, lifting and climbing away;
	# away - gone (hidden, far over the spot); in - coming down onto the spot, legs out - then down). The spot stays clear.
	var cs: Dictionary = s.get_meta("cs", {"state": "down", "t": 0.0})
	s.set_meta("cs", cs)
	var rest: Transform3D = n.global_transform * (s.get_meta("camp_xf") as Transform3D)
	var u := rest.basis.y
	var out := rest.basis.x.normalized()
	cs["t"] = float(cs["t"]) + delta
	var tt: float = cs["t"]
	match str(cs["state"]):
		"up":
			s._gear_step(1.0 if tt < 6.0 else 0.0, 0.0, delta)
			var h := 0.0
			var o := 0.0
			if tt > 4.0:
				var v := tt - 4.0
				h = minf(v, 8.0) * minf(v, 8.0) * 1.9
				if v > 8.0:
					var w := v - 8.0
					h += 30.0 * w + 6.0 * w * w
					o = 10.0 * w * w
			s.global_transform = Transform3D(rest.basis, rest.origin + u * h + out * o)
			s._engines_glow(0.8 if tt > 3.0 else 0.0)
			if tt > 16.0:
				cs["state"] = "away"
				cs["t"] = 0.0
		"away":
			if s.has_meta("claimed"):   # (an abandoned ship salvaged: flown off the world - gone for good)
				var ships: Array = n.get_meta("ships", [])
				ships.erase(s)
				if (n.get_meta("ship") if n.has_meta("ship") else null) == s:
					n.remove_meta("ship")
				s.set("traffic", null)
				_cosmos().npc_ships.erase(s)
				s.queue_free()
				return
			if s.has_meta("fled_until") and Galaxy.time > float(s.get_meta("fled_until")):   # (fled the shooting: back down on its spot)
				s.remove_meta("fled_until")
				cs["state"] = "in"
				cs["t"] = 0.0
				return
			if s.has_meta("visitor"):   # (a recruits' ship, unloaded and gone: no spot of its own to keep)
				s.set("traffic", null)
				_cosmos().npc_ships.erase(s)
				s.queue_free()
				return
			s.visible = false
			s.global_position = rest.origin + u * 5000.0
			s._engines_glow(0.0)
		"in":
			s.visible = true
			var k := clampf(tt / 20.0, 0.0, 1.0)
			var q := (1.0 - k) * (1.0 - k)
			s.global_transform = Transform3D(rest.basis, rest.origin + u * q * 900.0 + out * q * 1200.0)
			s._gear_step(1.0 if k > 0.3 else 0.0, 0.0, delta)
			s._engines_glow(0.8)
			if k >= 1.0:
				cs["state"] = "down"
				cs["t"] = 0.0
		_:
			s.visible = true
			if _keep_grounded(s, n):
				rest = n.global_transform * (s.get_meta("camp_xf") as Transform3D)
			s.global_transform = rest
			s._gear_step(1.0, 1.0, delta)
			s._engines_glow(0.0)
			_unload_storm(s, n, cs, delta)
			_alarm(s, n, cs)


## (A landed camp ship, about once a second) Its height over the camp kept on the ground as it is now: a spot worked out
## before the camp levelled its ground (or its legs' length known) left it standing in the ground or over it - the ground
## read again under it (cheap: one height), and its legs' rest height again. A ship on a pad keeps the pad's. True if moved.
func _keep_grounded(s: Node3D, n: Node3D) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(s.get_meta("settle_ms", 0)) < 1000 or s.has_meta("pad") or not s.has_meta("slot"):
		return false
	s.set_meta("settle_ms", now)
	var pl = n.get_parent()
	if not (pl is CosmosPlanet):
		return false
	var lx: Transform3D = s.get_meta("camp_xf")
	var lp := Vector3(lx.origin.x, 0.0, lx.origin.z)
	var y: float = s.rest_height() + _ground(pl, n, lp, 0.0)
	if absf(y - lx.origin.y) < 0.05:
		return false
	lx.origin.y = y
	s.set_meta("camp_xf", lx)
	return true


# --- A landed ship's crew hears the shooting ---------------------------------------------------------------------------
const HEAR := 70.0          # m: a shot this near a landed camp ship is heard aboard
const HEARD_FRESH := 1500   # ms: a shot this recent
const STORM_AFTER := [165.0, 195.0]   # s of the game's clock: a ship that fled is back this long after - and not alone
const STORM_SHIPS := 2       # ships with it, of the camp's designs, landed outside the palisade
const STORM_TROOPS := 4      # pirates down each one's ramp (the one that fled: one fewer - its crew)
const STORM_GAP := 0.8       # s between one down the ramp and the next
const STORM_STAY := 12.0     # s on the ground once unloaded, then off again (the ones that came with it)
const STORM_HUNT_R := 200.0  # m from the camp you must be for the troops to come out hunting you - else they settle in it
const STORM_SETTLE_R := 320.0  # m: hunting, they give it up and settle in the camp once you're this far (or down)

## (A landed camp ship, each frame) A shot heard near it, it does one of two things, once (meta "alarm"): its crew rush
## out down the ramp, armed, to fight (pirates of the planet from then on - tactics, the camp's); or it takes off and
## goes, back on its spot a while later. Never with you aboard (its crew fight you there - ship_crew._fight).
func _alarm(s: Node3D, n: Node3D, cs: Dictionary) -> void:
	if s.has_meta("visitor") or (s.has_meta("alarm") and Galaxy.time - float(s.get_meta("alarm")) < 300.0):
		return   # (one alarm a few minutes: its crew already out)
	var c := _cosmos()
	var gf: Array = c.get_meta("gunfire", [])
	if gf.is_empty() or Time.get_ticks_msec() - int(gf[2]) > HEARD_FRESH:
		return
	var pl: Node3D = n.get_parent()
	if pl == null or pl.get_instance_id() != int(gf[0]):
		return
	if (pl.to_local(s.global_position) as Vector3).distance_to(gf[1]) > HEAR + float(s.get("reach")):
		return
	var w = c.get("walker")
	var inn: Node3D = s.get("interior")
	if w != null and inn != null and w.get("deck") == inn:
		return
	var crew: Node = inn.get_node_or_null("Crew") if inn else null
	var men: Array = []
	if crew:
		for m: Dictionary in crew.get("members"):
			if m.get("npc") != null and is_instance_valid(m["npc"]) and not m["npc"].dead:
				men.append(m)
	var r := RandomNumberGenerator.new()
	r.seed = hash([s.get_instance_id(), int(gf[2])])
	if not men.is_empty() and r.randf() < 0.5:
		s.set_meta("alarm", Galaxy.time)
		var foot := _foot_of(pl, s)
		var k := 0
		for m: Dictionary in men:
			var x: CosmosNpc = m["npc"]
			m["npc"] = null   # (the crew's no more: the planet's)
			x.remove_meta("crew_fight")
			x.reparent(c.world, true)
			x.role = "pirate"
			x.camp = foot
			x.cosmos = c
			x.set_meta("camp", str(n.get_meta("camp_key", "")))
			x.set_meta("band", "")
			x.set_meta("band_mode", "camp")
			x.set_meta("band_goal", foot)
			x.set_meta("band_target", null)
			x.set_meta("band_lead", false)
			x.remove_meta("crew_of")
			c.npcs.append(x)
			get_tree().create_timer(0.6 * k, false).timeout.connect(func():   # (one after another down the ramp)
				if is_instance_valid(x) and is_instance_valid(s):
					x.planet = pl   # (the planet's from now: till then he waits aboard, still - planet null)
					x.disembark(s))
			k += 1
	else:
		s.set_meta("alarm", Galaxy.time - 300.0)   # (fled: free to again once it's back down)
		var back := Galaxy.time + r.randf_range(STORM_AFTER[0], STORM_AFTER[1])
		s.set_meta("fled_until", back)   # (back with the others: the counterattack)
		s.set_meta("storm_troops", STORM_TROOPS - 1)
		cs["state"] = "up"
		cs["t"] = 0.0
		var key := str(n.get_meta("camp_key", ""))
		var storms: Dictionary = _st().get_or_add("storm", {})
		if not storms.has(key):
			storms[key] = {"t": back, "pl": pl}


# --- The counterattack: the ship that fled comes back with others, and they storm the camp -----------------------------

## (Each second) A counterattack due (st "storm"[camp key] = {t, pl}): STORM_SHIPS ships of the camp's designs sent in to
## land outside its palisade (the one that fled lands on its own spot at the same time - its "fled_until").
func _storm_tick() -> void:
	_storm_settle()
	var storms: Dictionary = _st().get("storm", {})
	for key in storms.keys():
		var e: Dictionary = storms[key]
		if Galaxy.time < float(e["t"]):
			continue
		var pl = e.get("pl")
		storms.erase(key)
		if pl == null or not is_instance_valid(pl):
			continue
		var n: Node3D = null
		for ch in pl.get_children():
			if ch.has_meta("camp_key") and str(ch.get_meta("camp_key")) == key:
				n = ch
		if n == null or (n.get_meta("designs", []) as Array).is_empty():
			continue
		var designs: Array = n.get_meta("designs")
		# (as many of them as the camp has room for are its own from now on - replenished: People's records, kept)
		var fled: Array = (_st().get_or_add("panic_pids", {}) as Dictionary).get(key, [])   # (those who fled with it come back first)
		_st()["panic_pids"].erase(key)
		fled = fled.filter(func(i): return People.person(str(i)).get("alive", false))
		(_st().get_or_add("storm_pids", {}) as Dictionary)[key] = fled + load(PE).storm_recruits(key, STORM_SHIPS * STORM_TROOPS + STORM_TROOPS - 1)
		for i in STORM_SHIPS:
			var id := str(designs[(i + 1) % designs.size()])
			if not CosmosHull.ready_design(id):
				id = str(designs[0])
				if not CosmosHull.ready_design(id):
					continue
			var spot := _storm_spot(pl, n, float(ShipDesigns.hull_of(id)["reach"]), i)
			if spot.is_empty():
				continue
			var c := _cosmos()
			var sh := CosmosNpcShip.new()
			sh.setup("pirate", c, hash([key, "storm", i, int(Galaxy.time)]), "pirates", "", id)
			sh.set("traffic", self)
			sh.label = "Pirate %s" % load(PE).ship_name(id)
			sh.name = "StormShip"
			c.world.add_child(sh)
			c.npc_ships.append(sh)
			sh._make_gear()
			var lp: Vector3 = spot["pos"]
			var lx := Transform3D(Basis.from_euler(Vector3(0, float(spot["yaw"]), 0)), lp + Vector3(0, sh.rest_height() + float(spot["h"]), 0))
			sh.set_meta("camp_node", n)
			sh.set_meta("camp_xf", lx)
			if spot.has("pad"):
				sh.set_meta("pad", int(spot["pad"]))   # (on a pad inside the camp: kept for it)
			sh.set_meta("visitor", key)   # (not the camp's: gone for good once it's flown off)
			sh.set_meta("alarm", Galaxy.time + 9999.0)   # (it came to fight: never flees)
			sh.set_meta("storm_troops", STORM_TROOPS)
			sh.set_meta("cs", {"state": "in", "t": 0.0})
			sh.global_transform = n.global_transform * lx
		var c2 := _cosmos()
		if c2.get("hud") and c2.walker and is_instance_valid(c2.walker) and c2.walker.get("planet") == pl \
				and c2.walker.global_position.distance_to(n.global_position) < 600.0:
			c2.hud.flash("Pirate ships inbound", 3.0)
		GameLog.post("Pirate ships are coming back to their camp", "warn")


## The `skip`th spot (0 the first) outside the palisade where a ship of half length `half` sets down - as _visitor_spot,
## each a different way round the camp. {} none.
func _storm_spot(pl: CosmosPlanet, n: Node3D, half: float, skip: int) -> Dictionary:
	var pad := _pad_spot(pl, n, half)   # (inside the camp, on a free pad - the ship before it already set on its own)
	if not pad.is_empty():
		return pad
	var lay: Dictionary = n.get_meta("layout")
	var rr := float(lay["radius"]) + half * 0.95 + 6.0
	var h0 := pl.shape.height(n.transform.origin.normalized())
	var found := 0
	for a in [0.9, -0.9, 2.2, -2.2, 0.0, PI, 1.55, -1.55]:
		var dv := Vector3(sin(a), 0, cos(a))
		var ok := true
		var hs := 0.0
		for f in [-1.0, 0.0, 1.0]:
			var d: Vector3 = (n.transform * (dv * (rr + f * half * 0.8))).normalized()
			var h := pl.shape.height(d)
			if h < 0.5:
				ok = false
			hs += h
		if ok:
			if found == skip:
				return {"pos": dv * rr, "yaw": a + PI, "h": hs / 3.0 - h0}
			found += 1
	return {}


## (A ship down on its spot, each frame) Its stormers out, one after another down the ramp once it's all the way down -
## a band of their own ("storm:<camp>") hunting you, the camp their home after (its centre their goal, you gone). A
## ship that came with them lifts and goes STORM_STAY s after the last one's out.
func _unload_storm(s: Node3D, n: Node3D, cs: Dictionary, delta: float) -> void:
	var left := int(s.get_meta("storm_troops", 0))
	if left <= 0:
		if s.has_meta("storm_done") and s.has_meta("visitor") and Galaxy.time - float(s.get_meta("storm_done")) > STORM_STAY:
			s.remove_meta("storm_done")
			cs["state"] = "up"
			cs["t"] = 0.0
		return
	if float(s.get("_ramp_k")) < 0.95:
		return   # (the ramp still coming down)
	var t := float(s.get_meta("storm_gap", 0.0)) - delta
	if t > 0.0:
		s.set_meta("storm_gap", t)
		return
	s.set_meta("storm_gap", STORM_GAP)
	var pl: CosmosPlanet = n.get_parent()
	var key := str(n.get_meta("camp_key", ""))
	var c := _cosmos()
	var cp: Vector3 = n.transform.origin
	var npc := CosmosNpc.new()
	npc.cosmos = c
	npc.setup(pl, cp, hash([s.get_instance_id(), left, int(Galaxy.time)]))
	var pids: Array = (_st().get_or_add("storm_pids", {}) as Dictionary).get(key, [])
	if not pids.is_empty():   # (one of the camp's new men - or one who fled with the ship: his record, his name, the camp's)
		var pid := str(pids.pop_front())
		var p: Dictionary = People.person(pid)
		if not p.is_empty():
			p.erase("arriving")
			p["away"] = false
			npc.pid = pid
			npc.label = load(PE).title_of(p)
			npc.set_meta("person", pid)
			_st()["npc"][pid] = npc
	var band := "storm:" + key
	npc.set_meta("camp", key)
	if _storm_hunts(pl, n):   # (you're about: out to find you)
		npc.set_meta("band", band)
		npc.set_meta("band_mode", "hunt")
		npc.set_meta("band_goal", cp)
		npc.set_meta("band_target", c.get("walker"))
		npc.set_meta("band_lead", not _st().get("storm_lead", {}).has(band) or not is_instance_valid(_st()["storm_lead"][band]))
		if npc.get_meta("band_lead"):
			(_st().get_or_add("storm_lead", {}) as Dictionary)[band] = npc
	else:   # (you're not: down the ramp, into the camp - its people again)
		_settle(npc, cp)
	c.world.add_child(npc)
	c.npcs.append(npc)
	npc.disembark(s)
	_maybe_claim(npc, key, n)   # (an unclaimed ship of the camp's standing: he takes it and flies it off)
	left -= 1
	s.set_meta("storm_troops", left)
	if left <= 0:
		s.remove_meta("storm_troops")
		s.set_meta("storm_done", Galaxy.time)


## The camp's last men panic (each second): a camp in a fight (its fight_t within PANIC_FIGHT s) down to PANIC_LEFT or
## fewer of its pirates (a quarter of its size, a big camp), with a ship of its own landed, runs for it - each up its ramp (CosmosNpc.board_pirate: band_board,
## roam) and aboard (gone: People's "away", their ids kept for the way back); all aboard or PANIC_T s up, it lifts off and
## goes - and comes back STORM_AFTER on with the counterattack (_storm_tick), the ones who fled first down the ramps.
## State: st "panic"[key] = {ship, t, men: [npc], pids: [], back}.
const PANIC_LEFT := 2
const PANIC_FIGHT := 45.0
const PANIC_T := 30.0


func _panic_tick() -> void:
	var c := _cosmos()
	var w = c.get("walker") if c else null
	if w == null or not is_instance_valid(w) or w.get("planet") == null:
		return
	var pl: Node3D = w.get("planet")
	var st := _st()
	var panics: Dictionary = st.get_or_add("panic", {})
	for n in pl.get_children():
		if not n.has_meta("camp_key"):
			continue
		var key := str(n.get_meta("camp_key"))
		if panics.has(key):
			_panic_run(key, panics[key], pl, n)
			continue
		var rec: Dictionary = load(PE).camps().get(key, {})
		if rec.is_empty() or Galaxy.time - float(rec.get("fight_t", -9999.0)) > PANIC_FIGHT or (st.get("storm", {}) as Dictionary).has(key):
			continue
		var men: Array = []
		for x in c.npcs:
			if is_instance_valid(x) and not x.dead and x.planet == pl and str(x.get_meta("camp", "")) == key and x.role == "pirate" \
					and x.ride == null and x.get("_off") == 0:
				men.append(x)
		if men.is_empty() or men.size() > maxi(PANIC_LEFT, int(rec.get("size", 0)) / 4):   # (a few left: two, or a quarter of a big camp)
			continue
		var ship: Node3D = null
		var bd := INF
		for sh in n.get_meta("ships", []):
			if is_instance_valid(sh) and not sh.has_meta("visitor") and str((sh.get_meta("cs", {"state": "down"}) as Dictionary).get("state", "down")) == "down":
				var d: float = (sh as Node3D).global_position.distance_to((men[0] as Node3D).global_position)
				if d < bd:
					bd = d
					ship = sh
		if ship == null:
			continue   # (no ship to run to: they fight it out)
		var back := Galaxy.time + randf_range(STORM_AFTER[0], STORM_AFTER[1])
		panics[key] = {"ship": ship, "t": PANIC_T, "men": men, "pids": [], "back": back}
		for x in men:
			x.set_meta("band", "")
			x.set_meta("band_mode", "roam")
			x.set_meta("band_goal", _foot_of(pl, ship))
			x.set_meta("band_board", ship)
			x.set_meta("band_target", null)
			x.set_meta("band_lead", false)
			x.set_meta("panic", true)   # (running, not walking: CosmosNpc._to_ride)
		var hud = c.get("hud")
		if hud and (w as Node3D).global_position.distance_to(n.global_position) < 600.0:
			hud.flash("The pirates break and run for their ship", 3.0)
		GameLog.post("The last pirates of the camp run for their ship - they'll be back with more", "warn")


func _panic_run(key: String, e: Dictionary, pl: Node3D, n: Node3D) -> void:
	var ship = e["ship"]
	e["t"] = float(e["t"]) - 1.0
	var keep: Array = []
	for x in (e["men"] as Array):
		if not is_instance_valid(x) or x.dead:
			continue
		if bool(x.get_meta("boarded", false)):   # (up the ramp and in: aboard, gone with it)
			var pid := str(x.get_meta("person", ""))
			var p: Dictionary = People.person(pid)
			if not p.is_empty():
				p["away"] = true
				p["away_until"] = float(e["back"]) + 120.0
				(e["pids"] as Array).append(pid)
			_st()["npc"].erase(pid)
			_cosmos().npcs.erase(x)
			x.queue_free()
			continue
		keep.append(x)
	e["men"] = keep
	if not is_instance_valid(ship):
		_st()["panic"].erase(key)
		return
	if keep.is_empty() or float(e["t"]) <= 0.0:
		for x in keep:   # (not there in time: left behind)
			x.remove_meta("band_board")
			x.remove_meta("panic")
			x.set_meta("band_mode", "camp")
		_st()["panic"].erase(key)
		if (e["pids"] as Array).is_empty() and not keep.is_empty():
			return   # (nobody made it aboard: no flight)
		var cs: Dictionary = ship.get_meta("cs", {"state": "down", "t": 0.0})
		ship.set_meta("cs", cs)
		cs["state"] = "up"
		cs["t"] = 0.0
		ship.set_meta("alarm", Galaxy.time)   # (no second alarm on the way out)
		ship.set_meta("fled_until", float(e["back"]))
		ship.set_meta("storm_troops", maxi(STORM_TROOPS - 1, (e["pids"] as Array).size()))
		(_st().get_or_add("panic_pids", {}) as Dictionary)[key] = e["pids"]
		var storms: Dictionary = _st().get_or_add("storm", {})
		if not storms.has(key):
			storms[key] = {"t": float(e["back"]), "pl": pl}


## Whether a storm's troops come out hunting you: you're on foot on this world, alive, within STORM_HUNT_R of the camp.
func _storm_hunts(pl: Node3D, n: Node3D) -> bool:
	var w = _cosmos().get("walker")
	return w != null and is_instance_valid(w) and w.get("planet") == pl and not w.get("downed") and w.get("deck") == null \
		and (w as Node3D).global_position.distance_to(n.global_position) < STORM_HUNT_R


## One of a storm's troops (or a hunt given up) made the camp's: pacing about it, fighting what comes near.
static func _settle(npc: Node, cp: Vector3) -> void:
	npc.set_meta("band", "")
	npc.set_meta("band_mode", "camp")
	npc.set_meta("band_goal", cp)
	npc.set_meta("band_target", null)
	npc.set_meta("band_lead", false)
	npc.set("camp", cp)


## Every 2 s: the storm troops still hunting you, with you down, gone off the world or far from their camp (and no
## fight on), settle in their camp - it's theirs now (the named ones its recruits; People's records keep them).
func _storm_settle() -> void:
	var st := _st()
	st["settle_t"] = float(st.get("settle_t", 0.0)) - get_process_delta_time()
	if float(st["settle_t"]) > 0.0:
		return
	st["settle_t"] = 2.0
	var c := _cosmos()
	if c == null:
		return
	var w = c.get("walker")
	for x in c.npcs:
		if not is_instance_valid(x) or x.dead or not str(x.get_meta("band", "")).begins_with("storm:"):
			continue
		var cp: Vector3 = x.camp
		var gone: bool = w == null or not is_instance_valid(w) or w.get("downed") or w.get("planet") != x.planet \
			or (w as Node3D).global_position.distance_to(x.planet.to_global(cp)) > STORM_SETTLE_R
		var fighting := str((x.get_meta("tac", {}) as Dictionary).get("mode", "idle")) != "idle"
		if gone and not fighting:
			_settle(x, cp)


## One ship a tick at most (the director's _process): the next of a camp's designs, once its worker has made it, set down
## landed - the build's mesh placed here (a wait that's already over), never made here.
func _pump_ships() -> void:
	var st := _st()
	var camps: Array = st.get("camps", [])
	for i in range(camps.size() - 1, -1, -1):
		var n = camps[i]
		if not is_instance_valid(n) or not (n as Node3D).is_inside_tree():
			camps.remove_at(i)
			continue
		var designs: Array = n.get_meta("designs")
		var made: int = n.get_meta("ships_made")
		if made >= designs.size():
			camps.remove_at(i)
			continue
		if _claimed_of(str(n.get_meta("camp_key", ""))).has(made):   # (taken off by salvagers: not there)
			n.set_meta("ships_made", made + 1)
			n.set_meta("ships_pending", designs.size() - made - 1)
			return
		var id := str(designs[made])
		if not CosmosHull.ready_design(id):
			n.set_meta("ships_pending", designs.size() - made)
			return   # (its worker still at it: asked again next tick)
		_land_ship(n, id, made)
		n.set_meta("ships_made", made + 1)
		n.set_meta("ships_pending", designs.size() - made - 1)
		if made + 1 < designs.size():
			CosmosHull.ready_design(str(designs[made + 1]))   # (the next one's build started)
		return


func _land_ship(n: Node3D, id: String, i: int) -> void:
	var c := _cosmos()
	var pl: CosmosPlanet = n.get_parent()
	var key := str(n.get_meta("camp_key"))
	var lay: Dictionary = n.get_meta("layout")
	var sl: Dictionary = (lay["ships"] as Array)[i]
	var sh := CosmosNpcShip.new()
	sh.setup("pirate", c, hash([key, i]), "pirates", "", id)
	sh.set("traffic", self)
	sh.label = "Pirate %s" % load(PE).ship_name(id)
	sh.name = "CampShip"
	c.world.add_child(sh)
	c.npc_ships.append(sh)
	sh._make_gear()
	sh._gear_k = 1.0
	sh._ramp_k = 1.0
	sh._gear_show()
	var h0 := pl.shape.height(n.transform.origin.normalized())
	var lp: Vector3 = sl["pos"]
	var lx := Transform3D(Basis.from_euler(Vector3(0, float(sl["yaw"]), 0)), lp + Vector3(0, sh.rest_height() + _ground(pl, n, lp, h0), 0))
	sh.set_meta("camp_node", n)
	sh.set_meta("camp_xf", lx)
	sh.set_meta("slot", i)
	sh.global_transform = n.global_transform * lx
	if not n.has_meta("ship"):
		n.set_meta("ship", sh)
	var all: Array = n.get_meta("ships", [])
	all.append(sh)
	n.set_meta("ships", all)


## A camp's landed ship gone (freed - not off raiding: those stay, hidden): set down again in its slot, one a tick.
func _ships_heal(n) -> void:
	if n == null or not is_instance_valid(n) or not n.has_meta("designs") or not n.is_inside_tree():
		return
	var designs: Array = n.get_meta("designs")
	if designs.is_empty() or int(n.get_meta("ships_made", 0)) < designs.size():
		return   # (still being set down the first time)
	if Time.get_ticks_msec() - int(n.get_meta("heal_ms", -999999)) < 120000:
		return   # (at most one a couple of minutes: never a loop with whatever took it)
	var have: Dictionary = {}
	var keep: Array = []
	for sh in n.get_meta("ships", []):
		if is_instance_valid(sh):
			keep.append(sh)
			if not sh.has_meta("slot"):   # (landed before slots were kept: the layout's nearest)
				var lays: Array = (n.get_meta("layout") as Dictionary)["ships"]
				var best := 0
				for j in lays.size():
					if absf((lays[j]["pos"] as Vector3).x - (sh.get_meta("camp_xf") as Transform3D).origin.x) < absf((lays[best]["pos"] as Vector3).x - (sh.get_meta("camp_xf") as Transform3D).origin.x):
						best = j
				sh.set_meta("slot", best)
			have[int(sh.get_meta("slot"))] = true
	var gone := _claimed_of(str(n.get_meta("camp_key", "")))
	if keep.size() + gone.size() >= designs.size():
		return
	n.set_meta("ships", keep)
	if not is_instance_valid((n.get_meta("ship") if n.has_meta("ship") else null)):
		n.remove_meta("ship")
	for i in designs.size():
		if not have.has(i) and not gone.has(i) and (keep.size() < designs.size()):
			if CosmosHull.ready_design(str(designs[i])):
				n.set_meta("heal_ms", Time.get_ticks_msec())
				_land_ship(n, str(designs[i]), i)
			return


func _exit_tree() -> void:
	pass   # (no design waited for here: one still being made may need the main thread - waiting froze the game as you
	# left a world; they're kept for later, and quitting collects any still running - Jobs.quit_when_quiet)


# --- Its people -------------------------------------------------------------------------------

## Each life tick, for the camp `i` of `pl` (cw_life): its people out as real NPCs when you're near.
func camp_tick(pl: CosmosPlanet, i: int, camp: Array, here: Vector3) -> void:
	var c := _cosmos()
	var cp: Vector3 = camp[0]
	var dist := cp.distance_to(here)
	var pe: GDScript = load(PE)
	var key: String = pe.key_of(str(pl.rec.get("id", "")), i)
	if camp.size() < 4:
		camp.append(key)
	var rec0: Dictionary = pe.camp(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))
	if camp[1] != null and is_instance_valid(camp[1]) and (camp[1] as Node).has_meta("designs") and not ((camp[1] as Node).get_meta("designs") as Array).is_empty() \
			and rec0.get("plan_ships", []) != (camp[1] as Node).get_meta("designs"):
		rec0["plan_ships"] = ((camp[1] as Node).get_meta("designs") as Array).duplicate()   # (the plan the standing camp was built on: its ground follows it)
	_ships_heal(camp[1])
	_props_heal(camp[1])
	if pe.abandoned(key) and dist > SPAWN_R:
		_salvage_unseen(key, rec0, camp[1])
	ensure_ground(pl, c.camps_of(pl), here)   # (their ground cleared and levelled - every camp of the world at once; healed if wiped)
	if dist > c.CAMP_NEAR * 3.0:
		return
	var rec: Dictionary = pe.camp(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))
	rec["live"] = Galaxy.time
	if dist < SPAWN_R and not rec.get("found", false):
		rec["found"] = true   # (come upon: on the compass from now on - CosmosHud.compass_marks)
	if not People.populated:   # (no people yet - a test, an old start: its three guards as they were, nobody in particular)
		if dist < SPAWN_R and int(camp[2]) < GUARDS:
			camp[2] = int(camp[2]) + 1
			_spawn(pl, cp, "", key, "", camp[2] - 1)
		elif dist > c.CAMP_NEAR * 2.0:
			camp[2] = 0
		return
	var st := _st()
	var arr: Dictionary = _arrival(pl, key, cp)
	if dist > SPAWN_R:
		return
	_fight_watch(key)
	var ids: Array = pe.folk(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))
	if pe.abandoned(key):
		_salvage_tick(pl, key, rec, camp[1])
		return
	if arr.is_empty():
		var coming: Array = ids.filter(func(i): return People.persons[i].has("arriving"))
		if not coming.is_empty():
			_send_ship(pl, key, coming)
		else:
			_visit_tick(pl, key, rec)
	var pat := PATROLS if ids.size() >= GUARDS + PATROLS + 2 else 0   # (a round only where a band of two still goes raiding)
	for k in ids.size():   # (one a tick: a model each, not all in one frame)
		var pid: String = ids[k]
		if People.persons[pid].has("arriving"):
			continue   # (on their way by ship: they come down its ramp when it lands)
		var have = st["npc"].get(pid)
		if is_instance_valid(have) and str(have.get_meta("band", "x")) == "" and not have.has_meta("garrison") and not have.has_meta("patrol"):
			if k < GUARDS:   # (one turned out before the garrison and the round were: given his part)
				have.set_meta("garrison", true)
			elif k < GUARDS + pat:
				have.set_meta("patrol", k - GUARDS)
		if bool(People.persons[pid].get("away", false)) and Galaxy.time > float(People.persons[pid].get("away_until", 0.0)):
			People.persons[pid]["away"] = false   # (their ship never came back to this camp's ground: home again - by ship, down
			People.persons[pid]["arriving"] = true   # its ramp like any recruit (_send_ship), never out of thin air)
			continue
		if is_instance_valid(have) or bool(People.persons[pid].get("away", false)):
			continue
		var band := "" if k < GUARDS + pat else "%s#%d" % [key, (k - GUARDS - pat) / BAND_MAX]
		var via: Dictionary = arr if pid in arr.get("pids", []) and arr.has("foot") else {}
		var k0: int = c.npcs.size()
		_spawn(pl, cp, pid, key, band, k, via)
		if not via.is_empty() and c.npcs.size() > k0:   # (a recruit down the ramp: an unclaimed ship of the camp's - his to fly off)
			_maybe_claim(c.npcs[c.npcs.size() - 1], key, camp[1])
		return


func _spawn(pl: CosmosPlanet, cp: Vector3, pid: String, key: String, band: String, k: int, via: Dictionary = {}) -> void:
	var c := _cosmos()
	var npc := CosmosNpc.new()
	npc.cosmos = c
	npc.setup(pl, cp, hash([cp, k, pid]))
	var p: Dictionary = People.person(pid)
	if not p.is_empty():
		npc.pid = pid
		npc.label = load(PE).title_of(p)
		match str(p.get("rank", "raider")):
			"lord":
				npc.max_hp *= 1.5
			"captain":
				npc.max_hp *= 1.25
		npc.hp = npc.max_hp
		if p.has("hp_k"):
			npc.hp = npc.max_hp * float(p["hp_k"])
	npc.set_meta("person", pid)
	if (p.get("stolen", {}) as Dictionary).size() > 0:   # (what he took off you when you fell: he carries it still)
		npc.set_meta("stolen", (p["stolen"] as Dictionary).duplicate())
	npc.set_meta("camp", key)
	npc.set_meta("band", band)
	npc.set_meta("band_mode", "camp")
	npc.set_meta("band_goal", cp)
	npc.set_meta("band_target", null)
	npc.set_meta("band_lead", false)
	if k % 4 == 3:   # (every fourth of a camp a medic: his healing gun on his mates - npc_medic)
		npc.set_meta("medic", true)
		npc.label += " (medic)"
	if band == "" and k < GUARDS:
		npc.set_meta("garrison", true)   # (the camp's own guard: never drawn off it - route holds them inside the palisade)
	elif band == "" and k < GUARDS + PATROLS:
		npc.set_meta("patrol", k - GUARDS)   # (out round the camp - patrol_goal)
	c.world.add_child(npc)
	var u := cp.normalized()
	var off := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized().rotated(u, k * 2.1) * (6.0 + float(k % 3) * 3.0)
	var bb: Dictionary = _st()["bands"].get(band, {}) if band != "" else {}
	if bb.has("foot") and float(bb.get("foot_t", 0.0)) > Galaxy.time:   # (a band just landed: out down its ramp, not out of thin air)
		off = (bb["foot"] as Vector3) - cp + u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized() * float(k % 3) * 1.2
	var landed = bb.get("landed", null) if bb.has("foot") and float(bb.get("foot_t", 0.0)) > Galaxy.time else null
	if via.has("foot"):   # (a recruit, come in on the ship landed outside the palisade: down its ramp, then walks into camp)
		off = (via["foot"] as Vector3) - cp + u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized() * float(k % 3) * 1.2
		landed = via.get("ship")
	var d := (cp + off).normalized()
	npc.global_position = pl.to_global(d * (pl.radius + maxf(pl.shape.height(d), 0.0)))
	if landed != null and is_instance_valid(landed) and npc.has_method("disembark"):
		npc.disembark(landed)   # (out of the ship it came back in: from its door down its ramp - never out of thin air)
	c.npcs.append(npc)
	if pid != "":
		_st()["npc"][pid] = npc
	if band != "":
		var bands: Dictionary = _st()["bands"]
		if not bands.has(band):
			bands[band] = {"camp": key, "mode": "camp", "t": 6.0, "goal": cp, "ids": [], "lost": 0.0, "pl": pl}
		if not pid in bands[band]["ids"]:
			bands[band]["ids"].append(pid)


# --- Reinforcements: by ship only ---------------------------------------------------------------

## A camp's recruits on their way (People's "arriving"): a ship of the camp's designs flies in from far off and lands
## outside the palisade, its stern to the camp; on touchdown they come down its ramp one by one and walk in, then it lifts
## and goes. Its record, st "arrive"[key]: {ship, pids, foot (planet-local, once landed), t}. Returns it ({} none).
func _arrival(pl: CosmosPlanet, key: String, cp: Vector3) -> Dictionary:
	var all: Dictionary = _st().get_or_add("arrive", {})
	var a: Dictionary = all.get(key, {})
	if a.is_empty():
		return a
	var sh = a.get("ship")
	if sh == null or not is_instance_valid(sh):
		all.erase(key)   # (its camp's ground gone from the world: those not landed come another time)
		return {}
	var cs: Dictionary = sh.get_meta("cs", {})
	var state := str(cs.get("state", ""))
	if state == "down" and not a.has("foot") and sh._ramp_k > 0.95:   # (on its legs, the ramp all the way down)
		a["foot"] = _foot_of(pl, sh)
		a["t"] = Galaxy.time
		for pid in a["pids"]:
			if People.persons.has(pid):
				People.persons[pid].erase("arriving")   # (landed: they're the director's to turn out, down the ramp)
	elif state == "down" and a.has("foot"):
		var out := true
		for pid in a["pids"]:
			if People.person(pid).get("alive", false) and not is_instance_valid(_st()["npc"].get(pid)):
				out = false
		if (out and Galaxy.time - float(a["t"]) > 8.0) or Galaxy.time - float(a["t"]) > 60.0:
			cs["state"] = "up"   # (unloaded: off again)
			cs["t"] = 0.0
			a.erase("pids")
			a["pids"] = []
	return a


## A camp at strength still gets a ship now and then: it comes down outside the palisade, lets its ramp down, waits and lifts
## off again (no crew to leave - the camp is full). Paced by galaxy time, per camp, in the director's state (st "visit").
func _visit_tick(pl: CosmosPlanet, key: String, rec: Dictionary) -> void:
	var vis: Dictionary = _st().get_or_add("visit", {})
	var now := Galaxy.time
	if not vis.has(key):
		vis[key] = now + 25.0 + float(hash([key, "visit"]) % 40)   # (the first not at once: you see it come)
		return
	if now < float(vis[key]) or now - float(rec.get("fight_t", -999.0)) < load(PE).FIGHT_QUIET:
		return
	vis[key] = now + VISIT_EVERY + float(hash([key, int(now)]) % 120)
	_send_ship(pl, key, [])


## A ship for `pids` sent in to the camp `key` (one of its own designs, made already), coming down outside the palisade.
func _send_ship(pl: CosmosPlanet, key: String, pids: Array) -> void:
	var n: Node3D = null
	for ch in pl.get_children():
		if ch.has_meta("camp_key") and str(ch.get_meta("camp_key")) == key:
			n = ch
	if n == null or (n.get_meta("designs", []) as Array).is_empty():
		return
	var id := str((n.get_meta("designs") as Array)[0])
	if not CosmosHull.ready_design(id):
		return   # (its build still on a worker: sent next tick)
	var spot := _visitor_spot(pl, n, float(ShipDesigns.hull_of(id)["reach"]))
	if spot.is_empty():
		return
	var c := _cosmos()
	var sh := CosmosNpcShip.new()
	sh.setup("pirate", c, hash([key, "recruits", int(Galaxy.time)]), "pirates", "", id)
	sh.set("traffic", self)
	sh.label = "Pirate %s" % load(PE).ship_name(id)
	sh.name = "RecruitShip"
	c.world.add_child(sh)
	c.npc_ships.append(sh)
	sh._make_gear()
	var lp: Vector3 = spot["pos"]
	var lx := Transform3D(Basis.from_euler(Vector3(0, float(spot["yaw"]), 0)), lp + Vector3(0, sh.rest_height() + float(spot["h"]), 0))
	sh.set_meta("camp_node", n)
	sh.set_meta("camp_xf", lx)
	if spot.has("pad"):
		sh.set_meta("pad", int(spot["pad"]))   # (on a pad inside the camp: kept for it)
	sh.set_meta("visitor", key)
	sh.set_meta("cs", {"state": "in", "t": 0.0})
	sh.global_transform = n.global_transform * lx
	(_st().get_or_add("arrive", {}) as Dictionary)[key] = {"ship": sh, "pids": pids.duplicate(), "t": Galaxy.time}


## Where a recruits' ship of half length `half` sets down: just outside the palisade, on land, its stern (the ramp) to the
## camp - camp-local {pos, yaw, h (the ground's height over the camp's)}; {} if the camp is ringed by sea.
func _visitor_spot(pl: CosmosPlanet, n: Node3D, half: float) -> Dictionary:
	var pad := _pad_spot(pl, n, half)   # (inside the camp, on a pad of its own, when one's free)
	if not pad.is_empty():
		return pad
	var lay: Dictionary = n.get_meta("layout")
	var rr := float(lay["radius"]) + half * 0.95 + 6.0
	var h0 := pl.shape.height(n.transform.origin.normalized())
	for a in [0.0, 0.7, -0.7, 1.5, -1.5, 2.3, -2.3, PI]:
		var dv := Vector3(sin(a), 0, cos(a))
		var ok := true
		var hs := 0.0
		for f in [-1.0, 0.0, 1.0]:   # (its bow, middle and stern on land)
			var d: Vector3 = (n.transform * (dv * (rr + f * half * 0.8))).normalized()
			var h := pl.shape.height(d)
			if h < 0.5:
				ok = false
			hs += h
		if ok:
			return {"pos": dv * rr, "yaw": a + PI, "h": hs / 3.0 - h0}
	return {}


## The camp's people in a fight (the fighting AI's mode): the camp marked fighting - no recruits till it's quiet.
func _fight_watch(key: String) -> void:
	for pid in _st()["npc"]:
		var n = _st()["npc"][pid]
		if is_instance_valid(n) and str(n.get_meta("camp", "")) == key and n.has_meta("tac") \
				and str((n.get_meta("tac") as Dictionary).get("mode", "idle")) in ["cover", "ring", "ambush", "melee", "retreat", "room", "press"]:
			load(PE).fighting(key)
			return


# --- Claims: the reinforcements take the ships nobody owns ------------------------------------------

## (The user's, 2026-12-17: "when reinforcement arrive some npc if they find abandoned spaceships they collect them and leave
## with them, so that no spaceships remains unclaimed".) A camp still manned keeps a ship for each living lord and captain
## (their "pship", PirateEmpire.ships_of); one standing whose owner is dead is unclaimed. Each reinforcement coming down a
## ramp (a storm's troops, recruits) takes one, if there is one nobody's gone for yet: he walks to it and up its ramp
## (CosmosNpc.board_pirate - band_board, roam: never vanishing), and it lifts and flies off with him (its slot "claimed":
## never landed again); he's away from the camp a while, then home by ship like anyone. Shot down on the way, or not
## there in CLAIM_WAIT s: the ship's free for the next. Never flown off with you aboard. State: st "claims" [{man, ship, key}].
const CLAIM_WAIT := 120.0      # s to get aboard
const CLAIM_AWAY := 600.0      # s he's away with it before he's back (by ship)


## The camp `n`'s (key `key`) standing ships nobody living owns, nobody's gone for.
func _unclaimed_ships(key: String, n) -> Array:
	var out: Array = []
	if n == null or not is_instance_valid(n) or load(PE).abandoned(key):
		return out   # (an abandoned camp's: the salvagers')
	var owned := {}
	for id in load(PE).members(key):
		var p: Dictionary = People.persons[id]
		if str(p.get("rank", "")) != "raider" and str(p.get("pship", "")) != "" and bool(p.get("alive", true)):
			owned[str(p["pship"])] = int(owned.get(str(p["pship"]), 0)) + 1
	var designs: Array = n.get_meta("designs", [])
	var fleeing := {}
	for e in (_st().get("panic", {}) as Dictionary).values():
		if is_instance_valid(e.get("ship")):
			fleeing[e["ship"]] = true
	for sh in _abandoned_ships(n):
		if fleeing.has(sh) or sh.has_meta("claim_by"):
			continue
		var slot := int(sh.get_meta("slot"))
		var d := str(designs[slot]) if slot >= 0 and slot < designs.size() else ""
		if int(owned.get(d, 0)) > 0:
			owned[d] = int(owned[d]) - 1   # (its owner alive: his)
		else:
			out.append(sh)
	return out


## A reinforcement `man` just down a ramp at camp `key`: the nearest unclaimed ship his to take, if any.
func _maybe_claim(man: Node3D, key: String, n) -> void:
	if not is_instance_valid(man) or man.get_meta("garrison", false):
		return
	var left := _unclaimed_ships(key, n)
	if left.is_empty():
		return
	var target: Node3D = left[0]
	for x in left:
		if (x as Node3D).global_position.distance_to(man.global_position) < target.global_position.distance_to(man.global_position):
			target = x
	var pl: Node3D = (n as Node3D).get_parent()
	man.set_meta("band", "")
	man.set_meta("band_lead", false)
	man.set_meta("band_mode", "roam")
	man.set_meta("band_goal", _foot_of(pl, target))
	man.set_meta("band_board", target)
	man.set_meta("band_target", null)
	man.set_meta("claimer", true)
	target.set_meta("claim_by", man)
	(_st().get_or_add("claims", []) as Array).append({"man": man, "ship": target, "key": key, "t": Galaxy.time})


## (Each second) The claims under way: aboard - it flies off; failed - the ship free again.
func _claims_tick() -> void:
	var list: Array = _st().get("claims", [])
	if list.is_empty():
		return
	var now := Galaxy.time
	var keep: Array = []
	for e: Dictionary in list:
		var man = e["man"]
		var sh = e["ship"]
		if sh == null or not is_instance_valid(sh):
			continue
		var gone_man: bool = man == null or not is_instance_valid(man) or man.dead
		if gone_man or (now - float(e["t"]) > CLAIM_WAIT and not bool(man.get_meta("boarded", false))):
			sh.remove_meta("claim_by")
			if not gone_man:
				man.remove_meta("band_board")
				man.remove_meta("claimer")
				man.set_meta("band_mode", "camp")
			continue
		var w0 = _cosmos().get("walker")
		var you_in: bool = w0 != null and is_instance_valid(w0) and w0.get("deck") != null \
				and (w0 as Node3D).global_position.distance_to((sh as Node3D).global_position) < float(sh.get("reach")) + 5.0
		if bool(man.get_meta("boarded", false)):
			if you_in:
				keep.append(e)   # (you aboard it: it waits - never flown off with you in it)
				continue
			var pid := str(man.get_meta("person", ""))
			var p: Dictionary = People.person(pid)
			if not p.is_empty():
				p["away"] = true   # (off with the ship: back a while later, by ship - camp_tick)
				p["away_until"] = now + CLAIM_AWAY
			if pid != "":
				_st()["npc"].erase(pid)
			_cosmos().npcs.erase(man)
			man.queue_free()   # (up the ramp and in: aboard it)
			sh.remove_meta("claim_by")
			sh.set_meta("claimed", true)
			sh.set_meta("alarm", now)
			var tcs: Dictionary = sh.get_meta("cs", {"state": "down", "t": 0.0})
			sh.set_meta("cs", tcs)
			tcs["state"] = "up"
			tcs["t"] = 0.0
			var rec: Dictionary = load(PE).camps().get(str(e["key"]), {})
			if not rec.is_empty():
				(rec.get_or_add("claimed", []) as Array).append(int(sh.get_meta("slot")))
			var hud = _cosmos().get("hud")
			if hud and w0 and is_instance_valid(w0) and (w0 as Node3D).global_position.distance_to((sh as Node3D).global_position) < 600.0:
				hud.flash("A pirate takes an unclaimed ship and flies it off", 3.0)
			else:
				GameLog.post("A pirate takes an unclaimed ship from the camp and flies it off", "warn")
			continue
		if man.get("ride") == null and str(man.get_meta("band_mode", "")) != "roam":
			man.set_meta("band_mode", "roam")   # (shaken off it by a fight: back to the ship)
			man.set_meta("band_board", sh)
		keep.append(e)
	_st()["claims"] = keep


# --- Salvage: an abandoned camp's ships claimed ---------------------------------------------------

const SALVAGE_FIRST := 35.0     # s (the game's clock) after you're near an abandoned camp with ships standing: the first salvager
const SALVAGE_EVERY := 70.0     # s between one salvager and the next (and after one that failed)
const SALVAGE_WAIT := 100.0     # s a landed salvager waits for its man to get aboard the abandoned ship, then gives it up
const SALVAGE_UNSEEN := 900.0   # s abandoned, out of your sight: its ships taken off unseen

## The slots of the camp `key`'s ships salvaged (the camp's record, "claimed" - kept in the save; a resettled camp's cleared).
func _claimed_of(key: String) -> Array:
	var out: Array = []
	for i in (load(PE).camps().get(key, {}) as Dictionary).get("claimed", []):
		out.append(int(i))
	return out


## The camp `n`'s ships standing abandoned (on their legs, nobody claiming them yet).
func _abandoned_ships(n: Node3D) -> Array:
	var out: Array = []
	if n == null or not is_instance_valid(n):
		return out
	for sh in n.get_meta("ships", []):
		if is_instance_valid(sh) and not sh.has_meta("visitor") and not sh.has_meta("claimed") and sh.has_meta("slot") \
				and str((sh.get_meta("cs", {"state": "down"}) as Dictionary).get("state", "down")) == "down":
			out.append(sh)
	return out


## (An abandoned camp, you near) Pirates come for the ships its dead left standing: a salvager lands outside the palisade
## (its stern to the camp, like a recruits' ship), one man comes down its ramp, walks to an abandoned ship and up its ramp
## (CosmosNpc.board_pirate - the tactics' band_board) - and that ship lifts and flies off the world for good (fly: "claimed",
## its slot in the camp's record); the salvager follows it. Then the next, till none's left. Its state: st "salvage"[key]
## {next, ship, target, man, t}.
func _salvage_tick(pl: CosmosPlanet, key: String, rec: Dictionary, n) -> void:
	if n == null or not is_instance_valid(n) or not (n as Node3D).is_inside_tree() or (n.get_meta("designs", []) as Array).is_empty():
		return
	var all: Dictionary = _st().get_or_add("salvage", {})
	var e: Dictionary = all.get_or_add(key, {"next": Galaxy.time + SALVAGE_FIRST})
	var now := Galaxy.time
	var sh = e.get("ship", null)
	if sh == null:
		if now < float(e["next"]) or _abandoned_ships(n).is_empty():
			return
		var id := str((n.get_meta("designs") as Array)[0])
		if not CosmosHull.ready_design(id):
			return   # (its build on a worker: asked next tick)
		var spot := _visitor_spot(pl, n, float(ShipDesigns.hull_of(id)["reach"]))
		if spot.is_empty():
			e["next"] = now + SALVAGE_EVERY
			return
		var c := _cosmos()
		sh = CosmosNpcShip.new()
		sh.setup("pirate", c, hash([key, "salvage", int(now)]), "pirates", "", id)
		sh.set("traffic", self)
		sh.label = "Pirate salvager %s" % load(PE).ship_name(id)
		sh.name = "SalvageShip"
		c.world.add_child(sh)
		c.npc_ships.append(sh)
		sh._make_gear()
		var lp: Vector3 = spot["pos"]
		sh.set_meta("camp_node", n)
		sh.set_meta("camp_xf", Transform3D(Basis.from_euler(Vector3(0, float(spot["yaw"]), 0)), lp + Vector3(0, sh.rest_height() + float(spot["h"]), 0)))
		if spot.has("pad"):
			sh.set_meta("pad", int(spot["pad"]))
		sh.set_meta("visitor", key)   # (no spot of its own: freed once away)
		sh.set_meta("alarm", now)     # (no crew to rush out of it)
		sh.set_meta("cs", {"state": "in", "t": 0.0})
		sh.global_transform = n.global_transform * (sh.get_meta("camp_xf") as Transform3D)
		e["ship"] = sh
		e["t"] = now
		return
	if not is_instance_valid(sh):
		_salvage_end(e, null, now)
		return
	var cs: Dictionary = sh.get_meta("cs", {})
	if str(cs.get("state", "")) != "down":
		return   # (coming down - or lifting off, done)
	var man = e.get("man", null)
	if man == null:
		if sh._ramp_k < 0.95:
			return
		var left := _abandoned_ships(n)
		if left.is_empty():
			_salvage_end(e, sh, now)
			return
		var target: Node3D = left[0]
		for x in left:
			if (x as Node3D).global_position.distance_to(sh.global_position) < target.global_position.distance_to(sh.global_position):
				target = x
		var c := _cosmos()
		var k0: int = c.npcs.size()
		_spawn(pl, (n as Node3D).position, "", key, "", 0, {"foot": _foot_of(pl, sh), "ship": sh})
		if c.npcs.size() <= k0:
			return
		man = c.npcs[c.npcs.size() - 1]
		man.label = "Pirate salvager"
		man.set_meta("salvager", true)
		man.set_meta("band_mode", "roam")
		man.set_meta("band_goal", _foot_of(pl, target))
		man.set_meta("band_board", target)
		man.set_meta("band_target", null)
		e["man"] = man
		e["target"] = target
		e["t"] = now
		return
	var target = e.get("target", null)
	if not is_instance_valid(man) or man.dead or target == null or not is_instance_valid(target):
		if is_instance_valid(man) and not man.dead:
			man.remove_meta("band_board")
			man.set_meta("band_mode", "camp")
		_salvage_end(e, sh, now)   # (its man shot down - or the ship gone: off it goes, another time)
		return
	var w0 = _cosmos().get("walker")
	if bool(man.get_meta("boarded", false)) and w0 != null and is_instance_valid(w0) and w0.get("deck") != null \
			and (w0 as Node3D).global_position.distance_to(target.global_position) < float(target.get("reach")) + 5.0:
		return   # (you aboard it: it waits - never flown off with you in it)
	if bool(man.get_meta("boarded", false)):
		_cosmos().npcs.erase(man)
		man.queue_free()   # (up the ramp and in: aboard it)
		target.set_meta("claimed", true)
		target.set_meta("alarm", now)
		var tcs: Dictionary = target.get_meta("cs", {"state": "down", "t": 0.0})
		target.set_meta("cs", tcs)
		tcs["state"] = "up"
		tcs["t"] = 0.0
		var cl: Array = rec.get_or_add("claimed", [])
		cl.append(int(target.get_meta("slot")))
		var hud = _cosmos().get("hud")
		if hud and w0 and is_instance_valid(w0) and (w0 as Node3D).global_position.distance_to(target.global_position) < 600.0:
			hud.flash("Pirates claim an abandoned ship and fly it off", 3.0)   # (the flash goes to the log too)
		else:
			GameLog.post("Pirates claim an abandoned ship at the old camp and fly it off", "warn")
		_salvage_end(e, sh, now + 6.0)   # (it lifts a few seconds after)
		return
	if man.get("ride") == null and str(man.get_meta("band_mode", "")) != "roam":
		man.set_meta("band_mode", "roam")   # (shaken off it by a fight: back to the ship)
		man.set_meta("band_board", target)
		man.set_meta("band_goal", _foot_of(pl, target))
	if now - float(e["t"]) > SALVAGE_WAIT:
		man.remove_meta("band_board")
		man.set_meta("band_mode", "camp")
		_salvage_end(e, sh, now)


## A salvage over: its ship off again (lifting `at` the game's clock... at once - the state's own round), the next one later.
func _salvage_end(e: Dictionary, sh, at: float) -> void:
	if sh != null and is_instance_valid(sh):
		var cs: Dictionary = sh.get_meta("cs", {"state": "down", "t": 0.0})
		sh.set_meta("cs", cs)
		cs["state"] = "up"
		cs["t"] = minf(0.0, Galaxy.time - at)   # (a few seconds' wait first when `at` is ahead)
	e.erase("ship")
	e.erase("man")
	e.erase("target")
	e["next"] = Galaxy.time + SALVAGE_EVERY


## (An abandoned camp out of your sight) Its ships taken off unseen once it's lain abandoned SALVAGE_UNSEEN.
func _salvage_unseen(key: String, rec: Dictionary, n) -> void:
	var since := float(rec.get("abandoned", -1.0))
	if since < 0.0 or Galaxy.time - since < SALVAGE_UNSEEN or n == null or not is_instance_valid(n):
		return
	for sh in _abandoned_ships(n):
		var cl: Array = rec.get_or_add("claimed", [])
		cl.append(int(sh.get_meta("slot")))
		(n.get_meta("ships", []) as Array).erase(sh)
		if (n.get_meta("ship") if n.has_meta("ship") else null) == sh:
			n.remove_meta("ship")
		sh.set("traffic", null)
		_cosmos().npc_ships.erase(sh)
		sh.queue_free()


# --- Bands --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if process_priority != 100:
		process_priority = 100   # (after the people and creatures have moved: _push_people)
	_push_people(delta)
	var st := _st()
	st["ship_t"] = float(st.get("ship_t", 0.0)) + delta
	if st["ship_t"] > 0.25:
		st["ship_t"] = 0.0
		_pump_ships()
	st["t"] = float(st["t"]) + delta
	if float(st["t"]) < 1.0:
		return
	var dt: float = st["t"]
	st["t"] = 0.0
	_mourn()
	_storm_tick()
	_panic_tick()
	_claims_tick()
	for bid in st["bands"].keys():
		_band(bid, st["bands"][bid], dt)


## The dead among the spawned: People's record dies of it (the camp's places filled); the freed ones noted.
func _mourn() -> void:
	var st := _st()
	var c := _cosmos()
	for pid in st["npc"].keys():
		var n = st["npc"][pid]   # (untyped: a freed one is checked, never assigned to a Node)
		if not is_instance_valid(n):
			st["npc"].erase(pid)
			continue
		if n.get("dead") and not n.has_meta("mourned"):
			n.set_meta("mourned", true)
			var by := ""
			if c.get("walker") and is_instance_valid(c.walker) and c.walker.global_position.distance_to(n.global_position) < 80.0:
				by = "an offworlder"
			load(PE).killed(str(pid), by)
			st["npc"].erase(pid)


func _alive(band: Dictionary) -> Array:
	var out: Array = []
	var npcs: Dictionary = _st()["npc"]
	for pid in band["ids"]:
		var n = npcs.get(pid)
		if is_instance_valid(n) and not n.get("dead"):
			out.append(n)
	return out


func _band(bid: String, b: Dictionary, dt: float) -> void:
	var c := _cosmos()
	var pl: CosmosPlanet = b["pl"] if is_instance_valid(b["pl"]) else null
	var live := _alive(b)
	var pe: GDScript = load(PE)
	if pl == null:
		_st()["bands"].erase(bid)
		return
	if str(b["mode"]) == "away":
		_away(bid, b, dt, pl)
		return
	if b.has("board"):
		_boarding(bid, b, dt, pl, live)
		return
	if live.is_empty():
		# (out of your sight - or all dead: a roaming band resolves by numbers, once)
		if str(b["mode"]) in ["roam", "hunt"]:
			b["lost"] = float(b["lost"]) + dt
			if float(b["lost"]) > 20.0:
				var ids: Array = (b["ids"] as Array).filter(func(i): return People.person(i).get("alive", false))
				if ids.size() >= 2:
					var r := RandomNumberGenerator.new()
					r.seed = hash([bid, int(Galaxy.time)])
					var res: Dictionary = pe.abstract_raid(str(b["camp"]), r, ids)
					_touch_prey(b, pl, res, r)
				b.erase("prey")
				b["mode"] = "camp"
				b["t"] = 30.0
				b["lost"] = 0.0
		elif float(b["lost"]) > 0.0:
			b["lost"] = 0.0
		return
	b["lost"] = 0.0
	var lead: Node = live[0]
	var camp_pos: Vector3 = (lead.get("camp") as Vector3)
	b["t"] = float(b["t"]) - dt
	var hurt := 0
	for n in live:
		if float(n.hp) < float(n.max_hp) * HURT:
			hurt += 1
	var mode: String = b["mode"]
	var target = b.get("target")
	if target != null and not is_instance_valid(target):
		target = null
	match mode:
		"camp":
			b["goal"] = camp_pos
			if float(b["t"]) <= 0.0 and hurt * 2 < live.size() and live.size() >= 2:
				b["mode"] = "roam"
				b["t"] = ROAM_TIME
				var sh = _free_ship(pl, str(b["camp"])) if live.size() >= 3 and randf() < 0.35 else null
				if sh != null:   # (by ship: its raiders walk to the foot of the ramp and up it)
					b["board"] = sh
					b["foot"] = _foot_of(pl, sh)
					b["goal"] = b["foot"]
					b["t"] = 50.0
					(sh.get_meta("cs") as Dictionary)["state"] = "wait"
				else:
					b["goal"] = _pick_goal(pl, camp_pos, c, b)
		"roam":
			var prey: Dictionary = b.get("prey", {})
			if str(prey.get("kind", "")) == "caravan":   # (the road's group moves on: its place followed)
				var g: Dictionary = prey["g"]
				if g.get("gone", false):
					b.erase("prey")
				elif g.has("road") and not CosmosRoads.of(c).roads_of(pl).is_empty():
					b["goal"] = CosmosCaravans.where(pl, CosmosRoads.of(c).roads_of(pl), g, float(g["s"]))
			var seen := _find_prey(pl, lead, c, b)
			if seen != null:
				b["mode"] = "hunt"
				b["target"] = seen
				b["t"] = 60.0
				if str(prey.get("kind", "")) == "caravan" and not prey["g"].get("raid", false):
					prey["g"]["raid"] = true
					prey["g"]["raided"] = true
					GameLog.post("Raiders of the Sea Peoples fall on the %s!" % str(prey["g"]["title"]), "danger")
			elif hurt * 2 >= live.size() or float(b["t"]) <= 0.0:
				b["mode"] = "return"
				b["goal"] = camp_pos
			elif lead.global_position.distance_to(pl.to_global(b["goal"])) < 30.0:
				b["goal"] = _pick_goal(pl, camp_pos, c, b)
		"hunt":
			if target == null or target.get("dead"):
				if target != null and target.get("dead"):   # (the prey down: the lead's kill, the camp's gain)
					pe.kill_credit(str(lead.get_meta("person", "")), str(target.get("label") if target.get("label") != null else "a traveller"))
					_raid_won(b, live, pl, c)
				b["target"] = null
				b["mode"] = "roam"
				b["t"] = maxf(float(b["t"]), 40.0)
				b["goal"] = _pick_goal(pl, camp_pos, c, b)
			elif hurt * 2 >= live.size() or lead.global_position.distance_to(target.global_position) > SIGHT * 2.5 or float(b["t"]) <= 0.0:
				b["target"] = null
				b["mode"] = "return"
				b["goal"] = camp_pos
			else:
				b["goal"] = pl.to_local(target.global_position)
		"return":
			b["goal"] = camp_pos
			if lead.global_position.distance_to(pl.to_global(camp_pos)) < 25.0:
				b["mode"] = "camp"
				b["t"] = 45.0
				b["target"] = null
	for k in live.size():
		var n: Node = live[k]
		n.set_meta("band_mode", b["mode"])
		n.set_meta("band_goal", b["goal"])
		n.set_meta("band_target", b.get("target") if str(b["mode"]) == "hunt" else null)
		n.set_meta("band_lead", k == 0)


## A point on the planet's ground 250-700 m from the camp - toward you now and then (they look for you).
func _roam_goal(pl: CosmosPlanet, camp_pos: Vector3, c: Node) -> Vector3:
	var r := RandomNumberGenerator.new()
	r.randomize()
	if c.get("walker") and is_instance_valid(c.walker) and c.walker.planet == pl and r.randf() < 0.4:
		var wl: Vector3 = pl.to_local(c.walker.global_position)
		if wl.distance_to(camp_pos) < 1200.0:
			return wl
	var u := camp_pos.normalized()
	for t in 8:
		var ax := u.cross(Vector3(r.randfn(), r.randfn(), r.randfn())).normalized()
		if ax.length() < 0.5:
			continue
		var d := u.rotated(ax, r.randf_range(250.0, 700.0) / pl.radius)
		var h := pl.shape.height(d)
		if h > 2.0 or pl.shape.sea <= 0:
			return d * (pl.radius + h)
	return camp_pos


## The nearest prey the lead sees: you on foot (further), a townsperson, a traveller - never another pirate.
func _find_prey(pl: CosmosPlanet, lead: Node, c: Node, b: Dictionary = {}) -> Node:
	var best: Node = null
	var bd := SIGHT
	var prey: Dictionary = b.get("prey", {})
	if str(prey.get("kind", "")) == "caravan":   # (the caravan it's after: its people, as the caravans node holds them)
		for x in (prey["g"].get("nodes", []) as Array):
			if x != null and is_instance_valid(x) and not x.get("dead"):
				var dd: float = lead.global_position.distance_to(x.global_position)
				if dd < SIGHT * 1.5 and dd < bd * 1.5:
					bd = dd / 1.5
					best = x
		if best != null:
			return best
	var w: Node3D = c.get("walker") as Node3D
	if w and is_instance_valid(w) and w.get("planet") == pl and not w.get("downed"):
		var d: float = lead.global_position.distance_to(w.global_position)
		if d < load(TACT).seen_reach(w, SIGHT * 1.5) and load(TACT).sees(lead, w, SIGHT * 1.5):   # (crouched or flat, or behind something: unseen)
			return w
	for list in [c.get("npcs"), c.get("citizens")]:
		if list == null:
			continue
		for x in list:
			if not is_instance_valid(x) or x.get("dead") or str(x.get("role")) == "pirate":
				continue
			if x.get("planet") != pl and x.get("town") == null:
				continue
			var d: float = lead.global_position.distance_to(x.global_position)
			if d < bd:
				bd = d
				best = x
	return best


# --- Raids on the roads and the towns' edges ---------------------------------------------------------

## Where a roaming band heads next, and whom: a caravan on a road near its camp (the road's group - CosmosCaravans), the edge
## of a town (its outskirts, where its armed folk meet them), or just ground. Sets b["prey"] ({} none).
func _pick_goal(pl: CosmosPlanet, camp_pos: Vector3, c: Node, b: Dictionary, force := -1.0) -> Vector3:
	b.erase("prey")
	var r := RandomNumberGenerator.new()
	r.randomize()
	var roll := r.randf() if force < 0.0 else force
	if roll < 0.45:
		var cw := CosmosCaravans.world_of(pl)
		var rl: Array = CosmosRoads.of(c).roads_of(pl)
		if not cw.is_empty() and not rl.is_empty():
			var best: Dictionary = {}
			var bat := Vector3.ZERO
			var bd := 1800.0
			for g in cw["groups"]:
				if g.get("gone", false) or str(g["kind"]) == "patrol":
					continue
				var at := CosmosCaravans.where(pl, rl, g, float(g["s"]))
				if at.distance_to(camp_pos) < bd:
					bd = at.distance_to(camp_pos)
					best = g
					bat = at
			if not best.is_empty():
				b["prey"] = {"kind": "caravan", "g": best}
				return bat
	elif roll < 0.75 and not pl.towns.is_empty():
		var bi := -1
		var bd := 3000.0
		for i in pl.towns.size():
			var dd: float = ((pl.towns[i]["dir"] as Vector3) * pl.radius).distance_to(camp_pos)
			if dd < bd:
				bd = dd
				bi = i
		if bi >= 0:
			var s: Dictionary = pl.towns[bi]
			var tu: Vector3 = s["dir"]
			var cu := camp_pos.normalized()
			var ax := tu.cross(cu)
			if ax.length() > 0.001:
				var d := tu.rotated(ax.normalized(), minf(float(s["r"]) * 1.0 / pl.radius, acos(clampf(tu.dot(cu), -1.0, 1.0))))   # (its edge on the camp's side)
				b["prey"] = {"kind": "town", "i": bi}
				return d * (pl.radius + maxf(pl.shape.height(d), 0.0))
	return _roam_goal(pl, camp_pos, c)


## A hunt's prey down: if it was the caravan's last, or a town's edge defender, the band loots - the goods in its members' meta
## "goods" (CosmosLoot drops them on death), the camp's people's purses up, the lead's log.
func _raid_won(b: Dictionary, live: Array, pl: CosmosPlanet, c: Node) -> void:
	var prey: Dictionary = b.get("prey", {})
	var goods := {}
	var what := ""
	match str(prey.get("kind", "")):
		"caravan":
			var g: Dictionary = prey["g"]
			for x in (g.get("nodes", []) as Array):
				if x != null and is_instance_valid(x) and not x.get("dead") and str(x.get("role")) != "donkey":
					return   # (some of its people still on their feet)
			for m in g["members"]:
				for good in m["goods"]:
					goods[good] = int(goods.get(good, 0)) + int(m["goods"][good])
				m["goods"] = {}
			what = "the %s" % str(g["title"])
		"town":
			var st: Dictionary = CosmosCaravans.stock_of(pl, int(prey["i"]))
			var top := ""
			for good in st:
				if good != "parcels" and float(st[good]) > float(st.get(top, 0.0)):
					top = str(good)
			if top != "":
				var n := mini(int(float(st[top]) * 0.3), 8)
				st[top] = float(st[top]) - n
				goods[top] = n
			what = "the edge of %s" % str(pl.towns[int(prey["i"])].get("name", "a town"))
		_:
			return
	var value := 40
	for good in goods:
		value += int(goods[good]) * 8
		var each := int(goods[good]) / maxi(1, live.size())
		for n in live:
			var carried: Dictionary = n.get_meta("goods", {})
			carried[good] = int(carried.get(good, 0)) + maxi(each, 1 if live[0] == n else 0)
			n.set_meta("goods", carried)
	load(PE).add_loot(str(b["camp"]), value, what, str(live[0].get_meta("person", "")))
	b.erase("prey")


## A band lost to the numbers: if it was after a caravan and won, that group is robbed for real (CosmosCaravans._far_raid:
## its remains in the road), if a town, its stock lessened.
func _touch_prey(b: Dictionary, pl: CosmosPlanet, res: Dictionary, r: RandomNumberGenerator) -> void:
	if res.is_empty() or not res.get("won", false):
		return
	var prey: Dictionary = b.get("prey", {})
	match str(prey.get("kind", "")):
		"caravan":
			var g: Dictionary = prey["g"]
			var cv = _cosmos().get_node_or_null("Caravans")
			if cv != null and not g.get("gone", false) and not g.get("out", false):
				cv._far_raid(g, pl, CosmosCaravans.where(pl, CosmosRoads.of(_cosmos()).roads_of(pl), g, float(g["s"])), r)
		"town":
			var st: Dictionary = CosmosCaravans.stock_of(pl, int(prey["i"]))
			for good in st:
				if good != "parcels" and float(st[good]) > 8.0:
					st[good] = float(st[good]) - 4.0
					break


# --- Leaving and coming back by ship ------------------------------------------------------------------

## The camp's ship waiting on its spot (round state down), or null.
func _free_ship(pl: CosmosPlanet, key: String) -> Node:
	for ch in pl.get_children():
		if ch.has_meta("camp_key") and str(ch.get_meta("camp_key")) == key:
			for sh in ch.get_meta("ships", []):
				if is_instance_valid(sh) and sh.has_meta("cs") and str((sh.get_meta("cs") as Dictionary).get("state", "down")) == "down" and sh._ramp_k > 0.9:
					return sh
	return null


## Where its ramp comes down on the ground (planet-local).
func _foot_of(pl: CosmosPlanet, sh: Node3D) -> Vector3:
	var door: Dictionary = sh.ramp_info()
	var z := float(door.get("z", sh.reach)) + float(door.get("len", 6.0)) * cos(float(door.get("ang", 0.3)))
	var g: Vector3 = sh.to_global(Vector3(0, -sh.rest_height(), z))
	var l: Vector3 = pl.to_local(g)
	return l


## The band walking to the ramp (band_goal = its foot, mode "roam", meta "band_board" the ship): each that gets there goes up
## the ramp - gone aboard; when all are, or the time's up, the ship lifts and the band's raid is the numbers' till it's back.
func _boarding(bid: String, b: Dictionary, dt: float, pl: CosmosPlanet, live: Array) -> void:
	var sh = b["board"]
	if sh == null or not is_instance_valid(sh):
		b.erase("board")
		b["mode"] = "camp"
		return
	b["t"] = float(b["t"]) - dt
	var foot: Vector3 = b["foot"]
	for n in live.duplicate():
		if n.has_meta("boarded") and bool(n.get_meta("boarded")):   # (up the ramp, in at the door, on the deck: CosmosNpc.board_pirate)
			var p: Dictionary = People.person(str(n.get_meta("person", "")))
			if not p.is_empty():
				p["away"] = true
				p["away_until"] = Galaxy.time + 400.0
			_st()["npc"].erase(str(n.get_meta("person", "")))
			live.erase(n)
			n.queue_free()   # (aboard - walked up the ramp and in)
			b["aboard"] = int(b.get("aboard", 0)) + 1
		else:
			n.set_meta("band_mode", "roam")
			n.set_meta("band_goal", foot)
			n.set_meta("band_board", sh)
			n.set_meta("band_target", null)
	if live.is_empty() or float(b["t"]) <= 0.0:
		for n in live:
			n.set_meta("band_mode", "camp")
			n.remove_meta("band_board")
		if int(b.get("aboard", 0)) > 0:
			(sh.get_meta("cs") as Dictionary)["state"] = "up"
			(sh.get_meta("cs") as Dictionary)["t"] = 0.0
			b["mode"] = "away"
			b["away_t"] = randf_range(70.0, 140.0)
		else:
			b["mode"] = "camp"
		b.erase("board")
		b["aboard"] = 0


## The band away by ship: the raid by the numbers, then the ship back down on its spot - its people out down the ramp.
func _away(bid: String, b: Dictionary, dt: float, pl: CosmosPlanet) -> void:
	var sh = b.get("ship_ref", null)
	if sh == null:
		sh = _free_any(pl, str(b["camp"]))
		b["ship_ref"] = sh
	var st: String = str((sh.get_meta("cs", {}) as Dictionary).get("state", "")) if sh != null and is_instance_valid(sh) else "gone"
	if st == "gone":   # (its camp's ground gone from the world meanwhile: they're home)
		_land_band(b, pl, null)
		return
	if st == "away":
		b["away_t"] = float(b.get("away_t", 0.0)) - dt
		if float(b["away_t"]) <= 0.0:
			var r := RandomNumberGenerator.new()
			r.seed = hash([bid, int(Galaxy.time)])
			var ids: Array = (b["ids"] as Array).filter(func(i): return People.person(i).get("alive", false))
			if ids.size() >= 2:
				var res: Dictionary = load(PE).abstract_raid(str(b["camp"]), r, ids)
				_touch_prey(b, pl, res, r)
			b.erase("prey")
			(sh.get_meta("cs") as Dictionary)["state"] = "in"
			(sh.get_meta("cs") as Dictionary)["t"] = 0.0
	elif st == "down" and float(b.get("away_t", 1.0)) <= 0.0:
		_land_band(b, pl, sh)


func _land_band(b: Dictionary, pl: CosmosPlanet, sh) -> void:
	for pid in b["ids"]:
		var p: Dictionary = People.person(pid)
		if not p.is_empty():
			p["away"] = false
	if sh != null:
		b["foot"] = _foot_of(pl, sh)
		b["foot_t"] = Galaxy.time + 60.0
		b["landed"] = sh   # (its raiders come out of it: in at its door, down its ramp - CosmosNpc.disembark)
	b.erase("ship_ref")
	b["mode"] = "camp"
	b["t"] = 25.0


func _free_any(pl: CosmosPlanet, key: String) -> Node:
	for ch in pl.get_children():
		if ch.has_meta("camp_key") and str(ch.get_meta("camp_key")) == key:
			for sh in ch.get_meta("ships", []):
				if is_instance_valid(sh) and str((sh.get_meta("cs", {"state": "down"}) as Dictionary).get("state", "down")) in ["up", "away", "in"]:
					return sh
	return null
