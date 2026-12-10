extends Node
## Preview in game (the mesh editor's toolbar, Talos opened over a game): the model as it is in
## the editor - unsaved edits too - set down in the game world in front of the camera, Talos hidden
## and the game running, to walk or fly round it; F8 or Esc: it's gone and you're back in the editor
## as you left it. Only a look: the copy is a node of the scene, never in the save, never written
## to the game's files.
## Talos opened from the title (no game under it): launch() carries Talos itself - the model, its
## unsaved edits and undo history - into your latest save (a new game if there's none) under the
## loading veil, sets it back down over the game and previews the model there.
##   ModelPreview.start(mesh_editor)    (null: no game under Talos to preview in)
##   ModelPreview.launch(mesh_editor)   (from the title: into a game first)

const BADGE_LAYER := 390   # (above the game's HUD, under Talos)

var copy: Node3D
var badge: CanvasLayer
var _overlay: CanvasLayer
var _overlay_mode := Node.PROCESS_MODE_ALWAYS
var _mouse := Input.MOUSE_MODE_VISIBLE
## (launch: the model carried across the scene change - {model, path, variant, curves, nid, dirty})
var carried := {}
var _wait := 0
var _ed: Node


## The game world under Talos (null: Talos isn't over a game, or it has no 3D world).
static func world(tree: SceneTree) -> Node3D:
	if SaveGame.talos_overlay() == null:
		return null
	var g := tree.current_scene
	var w = g.get("world") if g else null
	return w if w is Node3D and (w as Node3D).is_inside_tree() else null


## Starts previewing `ed`'s model in the game under Talos (the running preview, or null).
static func start(ed: Node) -> Node:
	var tree := ed.get_tree()
	var w := world(tree)
	if w == null or ed.get("model") == null:
		return null
	var cam := _game_camera(tree)
	if cam == null:
		return null
	var p: Node = load("res://scripts/editor/mesh/model_preview.gd").new()
	p.name = "ModelPreview"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(p)
	p.call("_begin", ed, w, cam)
	return p


## The game's 3D camera (the root viewport's - Talos's own 3D views are in sub-viewports).
static func _game_camera(tree: SceneTree) -> Camera3D:
	return tree.root.get_camera_3d()


func _begin(ed: Node, w: Node3D, cam: Camera3D) -> void:
	_ed = ed
	var src: Node3D = ed.get("model")
	copy = src.duplicate() as Node3D
	copy.name = "Preview_" + str(src.name)
	copy.set_meta("model_preview", true)
	SelectOutline.show(copy, false)   # (the editor's selection outline: not on the copy)
	for mi: MeshInstance3D in ([copy] if copy is MeshInstance3D else []) + copy.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("in_game_material"):
			mi.material_override = mi.get_meta("in_game_material")   # (an editor's aid - a see-through hull - as the game draws it)
	w.add_child(copy)
	# (in front of the camera, facing it - as far as it takes to see it whole)
	var box := _bounds(copy)
	var up := cam.global_basis.y.normalized()
	var fwd := -cam.global_basis.z
	fwd = (fwd - up * fwd.dot(up)).normalized() if absf(fwd.dot(up)) < 0.95 else fwd.normalized()
	var r := maxf(0.25, box.size.length() * 0.5)
	var at := cam.global_position + fwd * maxf(2.0, r * 2.5)
	copy.global_basis = Basis.looking_at(fwd, up) * Basis.from_scale(src.basis.get_scale())   # (its front, +Z, to you)
	var mid := copy.global_transform * box.get_center() if box.size != Vector3.ZERO else copy.global_position
	copy.global_position += at - mid
	# An interior (the host says where to stand in it - Morpheas: its build's "eye"): you put inside it as your
	# automaton, its floors walked - it set up high over the ground, clear of the world round it.
	var host: Node = ed.get("host")
	var eye: Array = host.call("preview_eye") if host != null and host.has_method("preview_eye") else []
	if not eye.is_empty():
		var inside: Transform3D = src.global_transform.affine_inverse() * (eye[2] as Transform3D)   # (the eye's frame in the model's space)
		var eye_m: Vector3 = inside * (eye[0] as Vector3)
		var g: Node = get_tree().current_scene
		var pl: Node3D = g.call("planet_below", cam.global_position, 3000.0) if g and g.has_method("planet_below") else null
		if pl != null:
			# (by a world: set down on its ground, upright to it - its floor a little over the ground under it all;
			# out of its door you're on the world's ground, its gravity)
			var wu := (cam.global_position - pl.global_position).normalized()
			var wf := fwd - wu * fwd.dot(wu)
			wf = wf.normalized() if wf.length() > 0.01 else wu.cross(Vector3.RIGHT).normalized()
			copy.global_basis = Basis.looking_at(wf, wu) * Basis.from_scale(src.basis.get_scale())
			# (the flattest spot round you, clear of where you stand: the ground under its corners and middle the most even -
			# its floor just over the highest of it, so its door's not high over the ground)
			var bb := _bounds(copy)
			var reach := bb.size.length() * 0.6 + 12.0
			var at_ground := cam.global_position + wf * reach
			var top := -INF
			var best := INF
			for ring in [reach, reach + 40.0]:
				for k in 8:
					var dir: Vector3 = wf.rotated(wu, TAU * k / 8.0)
					var cand: Vector3 = cam.global_position + dir * float(ring)
					var hi := -INF
					var lo := INF
					for q9 in 9:
						var q := Vector3(lerpf(bb.position.x, bb.end.x, float(q9 % 3) / 2.0), 0.0, lerpf(bb.position.z, bb.end.z, float(q9 / 3) / 2.0)) - Vector3(eye_m.x, 0, eye_m.z)
						var lq: Vector3 = pl.to_local(cand + copy.global_basis * q)
						var gh := float(pl.call("ground_at", lq))
						hi = maxf(hi, gh)
						lo = minf(lo, gh)
					if hi - lo < best:
						best = hi - lo
						at_ground = cand
						top = hi
			var floor_w := pl.global_position + wu * (float(pl.get("radius")) + top + 0.25)
			copy.global_position = at_ground + wu * (floor_w - at_ground).dot(wu) + wu * 1.65 - copy.global_basis * eye_m
		else:
			copy.global_basis = Basis.from_scale(src.basis.get_scale())
			copy.global_position = cam.global_position + up * 400.0 - copy.global_basis * eye_m   # (in space: high over where you were, floating)
		_walk_in(copy, copy.global_transform * (inside * (eye[0] as Vector3)), copy.global_basis * (inside.basis * (eye[1] as Vector3)))
	else:
		_on_ground(copy, cam, src.basis.get_scale())
	# Talos hidden (and deaf), the game running
	_overlay = SaveGame.talos_overlay()
	if _overlay:
		_overlay_mode = _overlay.process_mode
		_overlay.visible = false
		_overlay.process_mode = Node.PROCESS_MODE_DISABLED
		# (its own layers - the starfield, the opaque ground - aren't hidden with it: hidden too)
		for l in _overlay.find_children("*", "CanvasLayer", true, false):
			if (l as CanvasLayer).visible:
				l.set_meta("preview_hid", true)
				(l as CanvasLayer).visible = false
	_mouse = Input.mouse_mode
	get_tree().paused = false
	badge = CanvasLayer.new()
	badge.layer = BADGE_LAYER
	var nm := str(ed.get("path")).get_file().get_basename() if str(ed.get("path")) != "" else ("your model" if str(src.name).begins_with("@") else str(src.name))
	if host != null and host.has_method("view_name") and str(host.call("view_name")) != "":
		nm = str(host.call("view_name"))   # (Morpheas: the asset's name)
	var l := UI.label("Preview: %s  ·  F8 / Esc: back to the editor" % nm, 14, UI.GOLD)
	l.position = Vector2(16, 12)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(l)
	add_child(badge)


## (Not an interior) By a world: the model stood upright on its ground ahead of you, clear of you, its lowest point
## just over the highest ground under it - never sunk into the world because the camera looked down at it
## (a big ship, set as far along the view as it takes to see it whole, went tens of metres under). In space: as placed.
func _on_ground(cp: Node3D, cam: Camera3D, scale: Vector3) -> void:
	var g: Node = get_tree().current_scene
	var pl: Node3D = g.call("planet_below", cam.global_position, 3000.0) if g and g.has_method("planet_below") else null
	if pl == null or not pl.has_method("ground_at"):
		return
	var wu := (cam.global_position - pl.global_position).normalized()
	var fwd := -cam.global_basis.z
	var wf := fwd - wu * fwd.dot(wu)
	wf = wf.normalized() if wf.length() > 0.01 else wu.cross(Vector3.RIGHT).normalized()
	cp.global_basis = Basis.looking_at(wf, wu) * Basis.from_scale(scale)
	var bb := _bounds(cp)
	var c := bb.get_center()
	var r := maxf(1.0, maxf(bb.size.x, bb.size.z) * 0.5)
	var centre := cam.global_position + wf * (r * 1.6 + 4.0)
	var top := -INF   # (the highest ground under its footprint: its corners, edges and middle)
	for q9 in 9:
		var q := Vector3(lerpf(bb.position.x, bb.end.x, float(q9 % 3) / 2.0) - c.x, 0.0, lerpf(bb.position.z, bb.end.z, float(q9 / 3) / 2.0) - c.z)
		top = maxf(top, float(pl.call("ground_at", pl.to_local(centre + cp.global_basis * q))))
	var ground := pl.global_position + wu * (float(pl.get("radius")) + top + 0.1)
	cp.global_position = centre - cp.global_basis * Vector3(c.x, bb.position.y, c.z)
	cp.global_position += wu * (ground - centre).dot(wu)


var _deck: PreviewDeck
var _was := {}   # (where you were before the preview put you inside: put back after)


## You (the walker: stood up from your seat if you were flying) put inside the copy at `at` (world, your
## eyes' height), facing `look` - on a deck made of its floors and walls (PreviewDeck).
func _walk_in(cp: Node3D, at: Vector3, look: Vector3) -> void:
	var c: Node = get_tree().current_scene
	if c == null or not c.has_method("get_out"):
		return
	_deck = PreviewDeck.new()
	cp.add_child(_deck)
	_deck.setup(cp)
	var w: Node3D = c.get("walker")
	if w == null:
		_was = {"seat": true}
		c.call("get_out")
		w = c.get("walker")
	else:
		_was = {"deck": w.get("deck"), "planet": w.get("planet"), "at": w.global_position}
	if w == null:
		return
	var feet := at - cp.global_basis.y.normalized() * 1.65   # (down as the model stands: upright to a world, its up isn't the world's y)
	# (a few steps on, where the floor goes on level and there's headroom: the camera behind you inside too)
	var lf := _deck.to_local(feet)
	var ld := (_deck.global_basis.inverse() * look)
	ld.y = 0.0
	if ld.length() > 0.01:
		ld = ld.normalized()
		for k in [4.0, 3.0, 2.0]:
			var q: Vector3 = lf + ld * float(k)
			if _deck.ray(lf + Vector3(0, 1.0, 0), ld, float(k) + 0.5) < INF:
				continue   # (a wall before it)
			var fy := _deck.floor_y(q)
			if absf(fy - lf.y) < 0.3 and _deck.ceiling_y(q) - fy > 2.0:
				feet = _deck.to_global(Vector3(q.x, fy, q.z))
				break
	w.call("set_deck", _deck)
	w.global_position = feet
	w.set("_dl", _deck.to_local(feet))
	w.set("velocity", Vector3.ZERO)
	var cu := cp.global_basis.y.normalized()
	var f := (look - cu * look.dot(cu)).normalized() if (look - cu * look.dot(cu)).length() > 0.01 else -cp.global_basis.z.normalized()
	w.set("heading", f)
	w.set("facing", f)


## You back where you were before the preview (at the controls again if you were flying).
func _walk_out() -> void:
	var c: Node = get_tree().current_scene if get_tree() else null
	var w: Node3D = c.get("walker") if c else null
	if c == null or w == null or _was.is_empty():
		return
	if _was.get("seat", false):
		var inn: Node3D = c.get("ship").get("interior")
		w.call("set_deck", inn)
		w.global_position = inn.to_global(CosmosShipInterior.SEAT)
		w.set("_dl", CosmosShipInterior.SEAT)
		c.call("board")
	else:
		var d: Variant = _was.get("deck")
		w.call("set_deck", d if is_instance_valid(d) else null)
		if is_instance_valid(_was.get("planet")):
			w.set("planet", _was["planet"])
		w.global_position = _was["at"]
		if is_instance_valid(d):
			w.set("_dl", (d as Node3D).to_local(_was["at"]))
		w.set("velocity", Vector3.ZERO)
	_was = {}


## The copy's meshes' bounds in its own space.
static func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var inv := n.global_transform.affine_inverse()
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var b := (inv * mi.global_transform) * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out = (n as MeshInstance3D).get_aabb() if first else out.merge((n as MeshInstance3D).get_aabb())
	return out


func _input(event: InputEvent) -> void:
	if copy == null:
		return   # (the launch runner: no preview yet)
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and (Keybinds.pressed(event, "pause") or Keybinds.pressed(event, "talos")):
		get_viewport().set_input_as_handled()
		stop()


## The preview over: the copy gone, Talos back as it was (the game paused under it).
func stop() -> void:
	if is_queued_for_deletion():
		return
	_walk_out()
	if is_instance_valid(copy):
		copy.queue_free()
	if is_instance_valid(_overlay):
		_overlay.visible = true
		_overlay.process_mode = _overlay_mode
		for l in _overlay.find_children("*", "CanvasLayer", true, false):
			if l.has_meta("preview_hid"):
				l.remove_meta("preview_hid")
				(l as CanvasLayer).visible = true
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _mouse == Input.MOUSE_MODE_CAPTURED else _mouse
	if is_instance_valid(_ed) and _ed.has_method("_say"):
		_ed._say("Back from the preview.")
	queue_free()


func _exit_tree() -> void:
	if carried.get("host") is Node and is_instance_valid(carried["host"]) and not (carried["host"] as Node).is_inside_tree():
		(carried["host"] as Node).queue_free()   # (the launch never got there: Talos freed, not leaked)
	if is_instance_valid(copy) and not copy.is_queued_for_deletion():
		copy.queue_free()   # (whatever ends it: the copy never outlives the preview)


# --- from the title: into a game first --------------------------------------------------------

## Talos itself - the mesh editor with its model, undo history and selection, every other tool as it
## is - carried into the latest save (a new game if there's none), set back down over it and the
## model previewed there: nothing of Talos is lost on the way.
static func launch(ed: Node) -> void:
	var tree := ed.get_tree()
	var scene := tree.current_scene
	if scene == null:
		return
	var r: Node = load("res://scripts/editor/mesh/model_preview.gd").new()
	r.name = "ModelPreviewLaunch"
	r.process_mode = Node.PROCESS_MODE_ALWAYS
	r.carried = {"host": scene, "ed": ed}
	tree.root.add_child(r)   # (the root's: it outlives the scene change)
	r.call_deferred("_detach", scene)   # (after this click: Talos taken out whole, kept)
	Cosmos.arrive_from = ""
	if not SaveGame.read_save(-1).is_empty():
		LoadVeil.change_to(Cosmos.SCENE, "Preview", func(_progress): CosmosGame.begin(true), "Loading your save")
	else:
		LoadVeil.change_to(Cosmos.SCENE, "Preview", func(progress):
			await Galaxy.new_game_async(progress, true)
			CosmosGame.begin(false)
			CosmosGame.start_on_foot(), "Charting the galaxy")


func _detach(scene: Node) -> void:
	var tree := get_tree()
	if scene.get_parent():
		scene.get_parent().remove_child(scene)
	var stand_in := Node.new()   # (the scene the change frees in its place)
	stand_in.name = "TalosAway"
	tree.root.add_child(stand_in)
	tree.current_scene = stand_in


## (launch's runner) The game ready - the veil gone - Talos put back over it as it was, on the mesh
## editor, and the preview started.
func _process(_dt: float) -> void:
	if carried.is_empty():
		return
	var tree := get_tree()
	if tree.root.get_node_or_null("LoadVeil") != null or not world_ready(tree):
		_wait = 0
		return
	_wait += 1
	if _wait < 10:
		return   # (a few frames for the world to settle)
	var host: Node = carried["host"]
	var ed: Node = carried["ed"]
	if not is_instance_valid(host) or not is_instance_valid(ed):
		carried = {}
		queue_free()
		return
	if SaveGame.talos_overlay() == null:
		if not SaveGame.open_talos(host):
			return
	if host.has_method("show_tool"):
		host.show_tool("mesh")
	if not ed.is_visible_in_tree():
		return
	carried = {}
	start(ed)
	queue_free()


static func world_ready(tree: SceneTree) -> bool:
	var g := tree.current_scene
	if g == null or not g.has_method("get_save_data") or SaveGame.travelling:
		return false
	return not g.has_method("build_settled") or g.build_settled()
