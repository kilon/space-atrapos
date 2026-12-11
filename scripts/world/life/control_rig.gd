extends RefCounted
## Models moved by NAMED CONTROLS, not bones (2026-12-11, animation-control track C): ships (ShipKit / ShipRig - legs, wings,
## the stern door and ramp) and the stations' pads (lift, shutters). A provider of Stage3D.RIG_PROVIDERS like the plants' and
## creatures': ids "ship_<empire>_<s|b><variant>" (s small / b big design; empires minoa, athens, sparta, mycenae, ionia,
## cyclades, pirates, plain), "ship_yours" (the player's hull), "station_<empire>" (a pad's module - the hall's lift and shutters).
## A control is a value 0..1 keyed over time as a clip's POSITION track of a bone of its own ("Rig/Skeleton3D:<control>",
## Vector3(value, 0, 0)) - so the Animation editor's dope sheet, key fields, undo and saving (art/<id>_3d/clips/<clip>.tres)
## work unchanged; the bone is only the control's handle, the model beside it is posed from the values (`pose_model`):
##   ship:    legs (0 stowed .. 1 out), wings (0 spread .. 1 folded), ramp (0 shut .. 1 door down, ramp out)
##            clips land (all three 0 -> 1), take_off (1 -> 0), fold (wings only). The game samples land / take_off at the
##            progress of each control's own move (ShipRig.pose) - so the default clip is the game's own linear move.
##   station: lift (0 up on the platform .. 1 the shaft's depth down), shutters (0 open .. 1 shut)
##            clips dock (the lift down, the shutters shutting over it), undock (shutters open, the lift up) - sampled at the
##            time since the manoeuvre began (CosmosWorld._docking).
## No class_name: load by path. Static state only.

const FPS := 30.0
const RIG_PATH := "Rig/Skeleton3D"
const EMPIRES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "pirates", "plain"]
const SHIP_LEN := 2.0           # s: the default ship clips' length (the game samples them by progress: any length does)
const LIFT_DEPTH := 60.0        # m: the pad's shaft (CosmosWorld.LIFT_DEPTH)
const LIFT_TIME := 9.0          # s (CosmosWorld.LIFT_TIME)
const HATCH_TIME := 1.8         # s (CosmosWorld.HATCH_TIME)
const PAD := 36.0               # m: the preview pad's side

const GROUPS := {"legs": ["Leg"], "wings": ["Wing"], "ramp": ["Door", "Ramp", "Ram"]}
const LABELS := {"legs": "Landing legs", "wings": "Wings", "ramp": "Door and ramp", "lift": "Pad lift", "shutters": "Shutters"}

const AMB := "res://scripts/world/life/ambient_clips.gd"   # (town / props / nature motion - ids "ambient_*", their own file)

const FXC := "res://scripts/world/life/fx_clips.gd"      # (the effects on a timeline - ids "fx_<effect>")

const MORE := "res://scripts/world/life/more_clips.gd"   # (engine glow, rain / snow, doors, radar, fish schools - track F; checked before FXC: "fx_thrust")

static func _more_ids() -> Array:
	return (load(MORE) as GDScript).call("ids")

## The script that owns model `id` when it isn't a ship or a pad ("" - this one's).
static func _ext(id: String) -> String:
	if _more_ids().has(id):
		return MORE
	return AMB if id.begins_with("ambient_") else (FXC if id.begins_with("fx_") else "")

## Is `id`'s preview a MOVING stand-in (preview_motion.gd: a flame, rain, a school, a web ...)? The editor then animates it each frame.
static func live(id: String) -> bool:
	return (load("res://scripts/world/life/preview_motion.gd") as GDScript).call("live", id)


## Moves `model`'s stand-ins by `dt` from the control values `v` (the editor's playhead's) as the game would.
static func animate(model: Node3D, id: String, v: Dictionary, dt: float) -> void:
	(load("res://scripts/world/life/preview_motion.gd") as GDScript).call("animate", model, id, v, dt)


static var _scenes := {}
static var _hulls := {}    # id -> the hull's entry (EmpireHulls / MinoanShip: parts, core, ...)
static var _infos := {}


static func ids() -> Array:
	var out: Array = []
	for e in EMPIRES:
		for s in ["s", "b"]:
			for v in 2:
				out.append("ship_%s_%s%d" % [e, s, v])
		out.append("station_" + e)
	out.append("ship_yours")
	out.append_array((load(AMB) as GDScript).call("ids"))
	out.append_array((load(FXC) as GDScript).call("ids"))
	out.append_array(_more_ids())
	out.sort()
	return out


static func is_control(id: String) -> bool:
	if _ext(id) != "":
		return (load(_ext(id)) as GDScript).call("ids").has(id)
	if not (id.begins_with("ship_") or id.begins_with("station_")):
		return false
	return ids().has(id)


static func is_ship(id: String) -> bool:
	return id.begins_with("ship_")


static func empire_of(id: String) -> String:
	if id == "ship_yours":
		return "minoa"
	var e := id.get_slice("_", 1)
	return "" if e == "plain" else e


## The hull's entry (made once: EmpireHulls waits for its worker, yours is built here).
static func hull(id: String) -> Dictionary:
	if not _hulls.has(id):
		var e: Dictionary
		if id == "ship_yours":
			e = load("res://scripts/world/models/minoan_ship.gd").call("meshes")
		else:
			var tail := id.get_slice("_", 2)
			var big := tail.begins_with("b")
			var v := int(tail.substr(1))
			e = EmpireHulls._meshes(empire_of(id), big, v, EmpireHulls.BIG if big else EmpireHulls.SMALL)
		_hulls[id] = e
	return _hulls[id]


## The game's id for a placed ship's design (ShipRig.attach's "cid").
static func ship_id(emp: String, big: bool, v: int) -> String:
	return "ship_%s_%s%d" % ["plain" if emp == "" else emp, "b" if big else "s", v]


## The controls of `id`: [{name, label}] - those the design has parts for.
static func controls(id: String) -> Array:
	if _ext(id) != "":
		return (load(_ext(id)) as GDScript).call("controls", id)
	var out: Array = []
	if not is_ship(id):
		return [{"name": "lift", "label": LABELS["lift"]}, {"name": "shutters", "label": LABELS["shutters"]}]
	var e := hull(id)
	for c in GROUPS:
		if _first(e.get("parts", []), c) >= 0:
			out.append({"name": c, "label": LABELS[c]})
	return out


static func _first(parts: Array, control: String) -> int:
	for i in parts.size():
		if _in_group(str(parts[i]["name"]), control):
			return i
	return -1


static func _in_group(part_name: String, control: String) -> bool:
	for pre: String in GROUPS[control]:
		if part_name.begins_with(pre):
			return true
	return false


# --- the clips ---------------------------------------------------------------------------------------------------------

static func _track(a: Animation, control: String) -> int:
	var t := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(t, NodePath(RIG_PATH + ":" + control))
	a.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
	return t


static func _keys(a: Animation, control: String, pairs: Array) -> void:
	var t := _track(a, control)
	for p: Array in pairs:
		a.track_insert_key(t, float(p[0]), Vector3(float(p[1]), 0, 0))


static func _clip(length: float) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_NONE
	return a


## The generated default clips of `id` ({name: Animation}) - the game's own motion.
static func clips(id: String) -> Dictionary:
	if _ext(id) != "":
		return (load(_ext(id)) as GDScript).call("clips", id)
	var out := {}
	if not is_ship(id):
		var dock := _clip(LIFT_TIME)
		var lift := []
		for i in 19:
			lift.append([i * 0.5, smoothstep(0.0, 1.0, i * 0.5 / LIFT_TIME)])
		_keys(dock, "lift", lift)
		_keys(dock, "shutters", [[0.0, 0.0], [LIFT_TIME * 0.5, 0.0], [LIFT_TIME * 0.5 + HATCH_TIME, 1.0], [LIFT_TIME, 1.0]])
		out["dock"] = dock
		var t0 := HATCH_TIME * 0.9
		var und := _clip(t0 + LIFT_TIME)
		var down := [[0.0, 1.0]]
		for i in 19:
			down.append([t0 + i * 0.5, 1.0 - smoothstep(0.0, 1.0, i * 0.5 / LIFT_TIME)])
		_keys(und, "lift", down)
		_keys(und, "shutters", [[0.0, 1.0], [HATCH_TIME, 0.0], [t0 + LIFT_TIME, 0.0]])
		out["undock"] = und
		return out
	var names: Array = []
	for c: Dictionary in controls(id):
		names.append(c["name"])
	var land := _clip(SHIP_LEN)
	var off := _clip(SHIP_LEN)
	for n: String in names:
		_keys(land, n, [[0.0, 0.0], [SHIP_LEN, 1.0]])
		_keys(off, n, [[0.0, 1.0], [SHIP_LEN, 0.0]])
	out["land"] = land
	out["take_off"] = off
	if names.has("wings"):
		var fold := _clip(SHIP_LEN)
		_keys(fold, "wings", [[0.0, 0.0], [SHIP_LEN, 1.0]])
		out["fold"] = fold
	return out


## The value of `control` in `anim` at time `t` (`dflt` where the clip has no such track).
static func value(anim: Animation, control: String, t: float, dflt := 0.0) -> float:
	if anim == null:
		return dflt
	var tr := anim.find_track(NodePath(RIG_PATH + ":" + control), Animation.TYPE_POSITION_3D)
	if tr < 0 or anim.track_get_key_count(tr) == 0:
		return dflt
	return (anim.position_track_interpolate(tr, clampf(t, 0.0, maxf(anim.length, 0.0))) as Vector3).x


# --- the model (the editor's view) -----------------------------------------------------------------------------------

static func scene(id: String) -> PackedScene:
	if not _scenes.has(id):
		_scenes[id] = _scene_of(id)
	return _scenes[id]


static func info(id: String) -> Dictionary:
	if _ext(id) != "":
		return (load(_ext(id)) as GDScript).call("info", id)
	if not _infos.has(id):
		var cl := {}
		for n in clips(id):
			cl[n] = {"n": int(round((clips(id)[n] as Animation).length * FPS)), "loop": false}
		_infos[id] = {"fps": FPS, "clips": cl, "materials": {}, "stand_m": 2.0, "view": _view(id)}
	return _infos[id]


## The editor's camera for it: {dist, target}.
static func _view(id: String) -> Dictionary:
	if not is_ship(id):
		return {"dist": 120.0, "target": Vector3(0, -22, 0)}
	var e := hull(id)
	var s := 30.0
	var box = e.get("box")
	if box is Vector3:
		s = maxf((box as Vector3).z, (box as Vector3).x)
	elif box is AABB:
		s = maxf((box as AABB).size.z, (box as AABB).size.x)
	return {"dist": s * 1.7, "target": Vector3(0, s * 0.08, 0)}


static func _scene_of(id: String) -> PackedScene:
	if _ext(id) != "":
		return (load(_ext(id)) as GDScript).call("scene", id)
	var root := Node3D.new()
	root.name = id
	var rig := Node3D.new()
	rig.name = "Rig"
	root.add_child(rig)
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	rig.add_child(sk)
	var model := Node3D.new()
	model.name = "Model"
	root.add_child(model)
	var emp := empire_of(id)
	if is_ship(id):
		var e := hull(id)
		var parts: Array = e["parts"]
		for c: Dictionary in controls(id):
			var i := _first(parts, c["name"])
			var xf: Transform3D = parts[i]["at"]
			sk.add_bone(c["name"])
			sk.set_bone_rest(sk.get_bone_count() - 1, Transform3D(Basis.IDENTITY, Vector3(0, xf.origin.y, xf.origin.z)))   # (x = the control's value: 0 at rest)
		var body := MeshInstance3D.new()
		body.name = "Body"
		body.mesh = e["core"]
		body.material_override = EmpireKit.mat("hull", emp)
		body.extra_cull_margin = 100.0
		model.add_child(body)
		if e.get("glass") != null:
			var gl := MeshInstance3D.new()
			gl.name = "Glass"
			gl.mesh = e["glass"]
			gl.material_override = EmpireKit.canopy()
			model.add_child(gl)
		for i in parts.size():
			var mi := MeshInstance3D.new()
			mi.name = "P%d_%s" % [i, parts[i]["name"]]
			mi.mesh = parts[i]["mesh"]
			mi.material_override = body.material_override
			mi.extra_cull_margin = 100.0
			model.add_child(mi)
	else:
		_pad_nodes(model, sk, emp)
	for b in sk.get_bone_count():
		sk.set_bone_pose_position(b, sk.get_bone_rest(b).origin)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	var lib := AnimationLibrary.new()
	var cl := clips(id)
	for n in cl:
		lib.add_animation(n, cl[n])
	ap.add_animation_library("", lib)
	for n in root.find_children("*", "", true, false):
		n.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


static func _mat(c: Color, metal := 0.4, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m


static func _box(parent: Node3D, name: String, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


## A pad's module: the platform's slab round the hole, the shaft, the deck, two shutters.
static func _pad_nodes(model: Node3D, sk: Skeleton3D, emp: String) -> void:
	var look: Dictionary = EmpireKit.LOOKS.get(emp, EmpireKit.LOOKS[""])
	var slab := _mat((look["main"] as Color).darkened(0.1))
	var dark := _mat((look["iron"] as Color), 0.6, 0.5)
	var deck := _mat((look["accent"] as Color).lightened(0.2), 0.3, 0.7)
	var h := PAD * 0.5
	var th := 6.0
	_box(model, "SlabN", Vector3(PAD * 3.0, th, PAD), Vector3(0, -th * 0.5, -PAD), slab)
	_box(model, "SlabS", Vector3(PAD * 3.0, th, PAD), Vector3(0, -th * 0.5, PAD), slab)
	_box(model, "SlabW", Vector3(PAD, th, PAD), Vector3(-PAD, -th * 0.5, 0), slab)
	_box(model, "SlabE", Vector3(PAD, th, PAD), Vector3(PAD, -th * 0.5, 0), slab)
	for s in [-1.0, 1.0]:
		_box(model, "WallX" + str(s), Vector3(1.0, LIFT_DEPTH + 4.0, PAD), Vector3(s * (h + 0.5), -LIFT_DEPTH * 0.5 - 2.0, 0), dark)
		_box(model, "WallZ" + str(s), Vector3(PAD, LIFT_DEPTH + 4.0, 1.0), Vector3(0, -LIFT_DEPTH * 0.5 - 2.0, s * (h + 0.5)), dark)
	_box(model, "Floor", Vector3(PAD, 1.0, PAD), Vector3(0, -LIFT_DEPTH - 4.5, 0), dark)
	_box(model, "Deck", Vector3(PAD - 1.0, 2.0, PAD - 1.0), Vector3(0, -1.0, 0), deck)
	_box(model, "ShutterL", Vector3(h, 1.0, PAD), Vector3(-h * 1.5, -2.0, 0), dark)
	_box(model, "ShutterR", Vector3(h, 1.0, PAD), Vector3(h * 1.5, -2.0, 0), dark)
	for n in ["lift", "shutters"]:
		sk.add_bone(n)
		sk.set_bone_rest(sk.get_bone_count() - 1, Transform3D(Basis.IDENTITY, Vector3(0, 0.0 if n == "lift" else 4.0, h + 4.0)))


## The model's controls as the skeleton shows them now: {control: value} (the bones' position x).
static func values(model: Node) -> Dictionary:
	var out := {}
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk == null:
		return out
	for b in sk.get_bone_count():
		out[sk.get_bone_name(b)] = sk.get_bone_pose_position(b).x
	return out


## Poses `model` (a scene of `id`) from its control bones' values.
static func pose_model(model: Node3D, id: String, v: Dictionary = {}) -> void:
	if v.is_empty():
		v = values(model)
	if _ext(id) != "":
		(load(_ext(id)) as GDScript).call("pose_model", model, id, v)
		return
	var md: Node3D = model.get_node_or_null("Model")
	if md == null:
		return
	if not is_ship(id):
		var lift := float(v.get("lift", 0.0))
		var shut := clampf(float(v.get("shutters", 0.0)), 0.0, 1.0)
		var h := PAD * 0.5
		var d: Node3D = md.get_node_or_null("Deck")
		if d:
			d.position.y = -1.0 - lift * LIFT_DEPTH
		var l: Node3D = md.get_node_or_null("ShutterL")
		var r: Node3D = md.get_node_or_null("ShutterR")
		if l:
			l.position.x = -(h * 1.5 - h * 1.0 * shut)
		if r:
			r.position.x = h * 1.5 - h * 1.0 * shut
		return
	var e := hull(id)
	var parts: Array = e["parts"]
	var fr := ShipKit.frames(parts, ship_state(float(v.get("legs", 0.0)), float(v.get("wings", 0.0)), float(v.get("ramp", 0.0)), 0.0))
	for i in parts.size():
		var n: Node3D = md.get_node_or_null("P%d_%s" % [i, parts[i]["name"]])
		if n:
			n.transform = fr[i]


## The state ShipKit.frames poses a ship's parts at: the "gear" channel for its legs and wings (the wings by their own
## value: the "by" table), the "ramp" channel for the door and ramp.
static func ship_state(legs: float, wings: float, ramp: float, time: float) -> Dictionary:
	return {"gear": legs, "ramp": ramp, "time": time, "by": {"gear": {"Wing": wings}}}
