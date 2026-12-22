extends RefCounted
## The weapon in your hands, seen through your own eyes (CosmosCam's first person on foot): the body's own is held at
## the hip, under the view - so a copy of it rides the camera, low and to the right, raised a little as you aim,
## kicking back as it fires, grown and shrunk as it's drawn and put away (the walker's "gun_k"). The same weapon as
## the body's: the rifle merged into it (the player's gear - its own asset, Stage3D) or the loadout's other weapon
## (EquipmentLook's pieces on the "gun" bone). Its pieces are in the gun bone's space: +Y along the barrel, +Z up.
## Looking well down the body's own is in view (with the hands): this one fades out there. A child node of the camera
## ("FPGun", made when missing, rebuilt when the weapon changes) - loaded by path, no class name (live code).

const LOW := Vector3(0.27, -0.28, -0.6)      # (held: low and to the right)
const RAISED := Vector3(0.18, -0.21, -0.55) # (aiming: up towards the sightline)
const LOW_PISTOL := Vector3(0.17, -0.235, -0.50)      # (a pistol: smaller - nearer, both hands on it)
const RAISED_PISTOL := Vector3(0.11, -0.185, -0.48)
const LOW_BLADE := Vector3(0.27, -0.34, -0.52)        # (a blade: its haft up across the corner of the view, in the right hand)
const BLADE_TILT := Vector3(0.95, 0.30, 0.0)          # rad: its head up, and in towards the middle
const BLOW_PUSH := Vector3(-0.04, 0.13, -0.26)        # m: a blow as the body strikes it, brought up and out before your eyes
const BLOW_FAR := 0.62        # m out at most (further, the arm's cut end would show)
const TOE_IN := Vector2(0.035, 0.055)       # rad: the barrel up and in, to where you look
const KICK := 0.035                         # m it jumps back a shot
const ADS_EYE := 0.30                       # m from the eye to the sight's back, aiming down it
const DOWN := -0.55                         # rad: looking further down than this - the body's own in view, this one gone


## (Each frame, through your eyes) The copy placed and shown - or hidden (no weapon out, a blade, looking down).
static func step(cam: Camera3D, w: Node3D, pitch: float, delta: float) -> void:
	var kind := weapon_of(w)
	var holder := cam.get_node_or_null("FPGun") as Node3D
	if holder == null:
		if kind == "":
			return
		holder = Node3D.new()
		holder.name = "FPGun"
		cam.add_child(holder)
	var made := _made_of(kind)
	if str(holder.get_meta("kind", "")) != kind or int(holder.get_meta("made", 0)) != made:
		holder.set_meta("made", made)
		_build(holder, kind, w)
	elif kind != "" and holder.get_child_count() == 0 and Time.get_ticks_msec() - int(holder.get_meta("retry_ms", 0)) > 500:
		holder.set_meta("retry_ms", Time.get_ticks_msec())   # (built before its look was made - a worker's: empty - made again once it's there)
		_build(holder, kind, w)
	var k := float(w.get_meta("gun_k", 0.0)) if w.get("arms") != null and not (w.has_method("melee") and w.melee()) else 1.0
	var show := kind != "" and k > 0.02 and pitch > DOWN and not bool(w.get("swimming")) and not bool(w.get("diving"))
	holder.visible = show
	var ahead := pitch > DOWN and not bool(w.get("swimming")) and not bool(w.get("diving"))
	_body_gun(w, not ahead)   # (looking ahead the body's own is shrunk away - drawn, held, put away: only the copy's ever in view, never two)
	if not show:
		_arms(holder, w)   # (the hands hidden with it)
		return
	var arms: Object = w.get("arms")
	var aim := float(arms.get("aim_k")) if arms != null else 0.0
	var shot := float(w.get("_shot_t")) if w.get("_shot_t") != null else 9.0
	var kick := maxf(0.0, 1.0 - shot / 0.12)
	var blade := w.has_method("melee") and bool(w.melee())
	var pistol := kind.ends_with("pistol")
	var at := (LOW_PISTOL if pistol else LOW).lerp(RAISED_PISTOL if pistol else RAISED, aim) + Vector3(0, 0, KICK * kick)
	var ads := smoothstep(0.0, 1.0, float(w.get_meta("ads_k", 0.0)))
	if ads > 0.0:   # (down the sights - the right button held: its sight line on the view's centre, close to the eye)
		var sight: Vector3 = holder.get_meta("sight", Vector3(0.0, 0.0, 0.08))   # (gun space: x across, y along, z up)
		at = at.lerp(Vector3(-sight.x, -sight.z, -ADS_EYE + sight.y) + Vector3(0, 0, KICK * kick * 0.6), ads)
	var b := _frame() * Basis(Vector3.RIGHT, -0.12 * kick * (1.0 - ads * 0.6))   # (the barrel ahead, its top up; a shot tips it)
	b = Basis(Vector3.UP, TOE_IN.y * (1.0 - ads)) * Basis(Vector3.RIGHT, TOE_IN.x * (1.0 - ads)) * b
	if blade:
		at = LOW_BLADE
		b = Basis(Vector3.UP, BLADE_TILT.y) * Basis(Vector3.RIGHT, BLADE_TILT.x) * _frame()
	var s := smoothstep(0.0, 1.0, k)
	at.y -= 0.3 * (1.0 - s)   # (drawn up into view, put away down out of it)
	var was: Transform3D = holder.get_meta("at", Transform3D(b, at))
	var t := Transform3D(b, was.origin.lerp(at, 1.0 - exp(-delta * 18.0)))
	holder.set_meta("at", t)
	var swing := 0.0
	if blade:   # (a blow: the weapon as the body swings it - its pose as drawn, brought before your eyes)
		var eq = _equip_of(w)
		swing = smoothstep(0.0, 1.0, float(eq.get("hand_k"))) if eq != null else 0.0
		if swing > 0.0 and holder.has_meta("body_gun"):
			t = t.interpolate_with(holder.get_meta("body_gun"), swing)
	holder.set_meta("swing", swing)
	holder.transform = Transform3D(t.basis.scaled(Vector3.ONE * maxf(s, 0.001)), t.origin)
	_arms(holder, w)


## The hands on it: the camera's "FPView" - a copy of the automaton (fp_arms.gd: only its arms left) where your body
## is, turned up and down with your look - its hands reached onto this copy of the weapon as the body's grip its own.
## Made when missing (and the walker's FPCopy with it); shown with the weapon.
static func _arms(holder: Node3D, w: Node3D) -> void:
	var cam := holder.get_parent() as Node3D
	var view := cam.get_node_or_null("FPView") as Node3D
	var sk = w.get_meta("fp_gun_sk") if w.has_meta("fp_gun_sk") else null
	if sk == null or not is_instance_valid(sk) or not w.has_method("up"):
		if view:
			view.visible = false
		return
	var cp := (sk as Node).get_node_or_null("FPCopy")
	if cp == null:
		cp = (load("res://scripts/world/player/fp_copy.gd") as GDScript).new()
		cp.name = "FPCopy"
		(sk as Node).add_child(cp)
	elif cp.get_index() != (sk as Node).get_child_count() - 1:
		(sk as Node).move_child(cp, -1)   # (the last modifier: the pose as drawn)
	if view == null:
		if not Stage3D._scenes.has("player") or Stage3D._scenes["player"] == null:
			return   # (the body's own made first - never built here, on the main thread)
		view = (Stage3D._scenes["player"] as PackedScene).instantiate()
		view.name = "FPView"
		cam.add_child(view)
		CosmosModels.apply(view, "player", [], ["gear:rifle"])   # (the weapon's the copy's own - the arms only here)
		var ap := view.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap:
			ap.stop()
			ap.active = false
		for mi in view.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(mi as MeshInstance3D).extra_cull_margin = 2.0
		var vs := view.find_children("*", "Skeleton3D", true, false)
		if vs.is_empty():
			return
		var m: Node = (load("res://scripts/world/player/fp_arms.gd") as GDScript).new()
		m.name = "FPArms"
		m.set_meta("src", cp)
		(vs[0] as Node).add_child(m)
		view.set_meta("sk", vs[0])
	var vsk = view.get_meta("sk", null)
	if vsk == null or not is_instance_valid(vsk):
		return
	view.visible = holder.visible
	cp.set_meta("hide_arms", view.visible)
	if not view.visible:
		return
	var u: Vector3 = w.up()
	var h: Vector3 = w.get("heading") if w.get("heading") != null else -w.global_basis.z
	h = (h - u * h.dot(u)).normalized()
	var level := Transform3D(Basis.looking_at(h, u), cam.global_position)   # (the camera without its pitch)
	var body: Transform3D = level.affine_inverse() * (sk as Node3D).global_transform   # (your skeleton, as seen level from your eyes)
	var rel := Transform3D.IDENTITY   # (the copy's skeleton in it - its rig's nodes)
	var n: Node = vsk
	while n != view and n != null:
		rel = (n as Node3D).transform * rel
		n = n.get_parent()
	var vk := body   # (as a child of the camera: turned up and down with your look)
	view.transform = vk * rel.affine_inverse()
	var gun := Transform3D(holder.transform.basis.orthonormalized(), holder.transform.origin)
	var m: Node = (vsk as Node).get_node("FPArms")
	m.set_meta("src", cp)   # (each time: the body is made again as its weapon changes - its FPCopy with it)
	m.set_meta("grip", vk.affine_inverse() * gun)
	m.set_meta("eye", vk.basis.orthonormalized().inverse())
	m.set_meta("what", (load("res://scripts/world/player/hand_grip.gd") as GDScript).set_of(str(holder.get_meta("kind", "")), w.has_method("melee") and bool(w.melee())))
	m.set_meta("swing", float(holder.get_meta("swing", 0.0)))
	var poses: Array = cp.get_meta("poses", [])
	var gb := (sk as Skeleton3D).find_bone("gun")
	if gb >= 0 and gb < poses.size():   # (the body's weapon as it's held, in the camera's space - its place in a blow)
		var bg: Transform3D = vk * (poses[gb] as Transform3D)
		var to := bg.origin + BLOW_PUSH
		to.z = maxf(to.z, -BLOW_FAR)
		holder.set_meta("body_gun", Transform3D(bg.basis.orthonormalized(), to))


## The walker's EquipNode (its weapon's place - "Equip" on its skeleton), or null.
static func _equip_of(w: Node3D):
	var sk = w.get_meta("fp_gun_sk") if w.has_meta("fp_gun_sk") else null
	return (sk as Node).get_node_or_null("Equip") if sk != null and is_instance_valid(sk) else null


## Hidden (out of your eyes, in the ship).
static func off(cam: Camera3D) -> void:
	var holder := cam.get_node_or_null("FPGun") as Node3D
	if holder:
		holder.visible = false
	var fv := cam.get_node_or_null("FPView") as Node3D
	if fv:
		fv.visible = false
	var w = cam.get("walker")
	if w != null and is_instance_valid(w):
		var bsk = w.get_meta("fp_gun_sk") if w.has_meta("fp_gun_sk") else null
		var cp: Node = (bsk as Node).get_node_or_null("FPCopy") if bsk != null and is_instance_valid(bsk) else null
		if cp:
			cp.set_meta("hide_arms", false)
		_body_gun(w, true)


## The body's own weapon (its "gun" bone - the rifle's bones and the other weapons' pieces ride it) shown, or shrunk
## to nothing (like the head through your eyes); a pose scale - the clips never key it.
static func _body_gun(w: Node3D, on: bool) -> void:
	var arms = w.get("arms")   # (the arms layer sizes the gun bone every frame from the draw - told to keep it hidden too)
	if arms is Object and is_instance_valid(arms) and bool(arms.get_meta("fp_hide", false)) != (not on):
		arms.set_meta("fp_hide", not on)
	var got = w.get_meta("fp_gun_sk") if w.has_meta("fp_gun_sk") else null   # (found once, again after it's remade)
	if got == null or not is_instance_valid(got) or not w.is_ancestor_of(got):
		got = w.find_child("Skeleton3D", true, false)
		if got == null:
			return
		w.set_meta("fp_gun_sk", got)
	var sk: Skeleton3D = got
	var b := sk.find_bone("gun")
	if b >= 0:
		var s := Vector3.ONE if on else Vector3.ONE * 0.001
		if sk.get_bone_pose_scale(b) != s:
			sk.set_bone_pose_scale(b, s)


## What weapon `kind` is made from, as it stands: another once its code has changed and it's made anew (live code) - its copy
## then built again too.
static func _made_of(kind: String) -> int:
	if kind == "rifle":
		var ps = Stage3D._scenes.get("rifle")
		return ps.get_instance_id() if ps is Object and is_instance_valid(ps) else 0
	var rig: GDScript = load("res://scripts/world/models/equip_rig.gd")
	return int(rig.get("_stamp"))


## The weapon in hand: "rifle" (the gear merged into the body), another weapon's kind (EquipmentLook's), or "".
static func weapon_of(w: Node3D) -> String:
	if not w.has_method("loadout"):
		return ""
	var kind := Gear.kind_of(str(w.loadout().get("weapon", "")))
	if kind != "" and load("res://scripts/world/looks/equipment_look.gd").has_look(kind):
		return kind
	return "rifle"


## The gun bone's space into the camera's: +Y (the barrel) ahead (-Z), +Z (its top) up.
static func _frame() -> Basis:
	return Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))


## The copy made: the weapon's meshes, in the gun bone's space, under `holder`.
static func _build(holder: Node3D, kind: String, w: Node3D) -> void:
	for c in holder.get_children():
		c.queue_free()
	holder.set_meta("kind", kind)
	if kind == "":
		return
	if kind == "rifle":
		for g in Stage3D.info("player").get("gear", []):
			var gid := str(g)
			if str(Stage3D.info(gid).get("socket", "")) != "gun":
				continue
			var ps := Stage3D.gear_scene(gid)
			if ps == null:
				continue
			var r := ps.instantiate()
			for n in r.find_children("*", "MeshInstance3D", true, false):
				var p := n as MeshInstance3D
				if p.mesh == null:
					continue
				var mi := _piece(holder, p.mesh)
				var mats := Stage3D.materials(gid, p.mesh)
				for i in mats.size():
					mi.set_surface_override_material(i, mats[i])
			r.free()
			_sight(holder)
			return
		return
	var rig: GDScript = load("res://scripts/world/models/equip_rig.gd")
	var look: Dictionary = rig.look_of(rig.wearer_of("player"), kind)
	var mesh := ArrayMesh.new()
	for part: Dictionary in look.get("parts", []):
		if str(part["bone"]) == "gun" and not bool(part.get("field", false)):
			var arr: Array = part["arrays"]
			var fmt := 0   # (an ECurve look's per-face material data rides CUSTOM0 - its format must be named, or the surface is refused)
			if arr.size() > Mesh.ARRAY_CUSTOM0 and arr[Mesh.ARRAY_CUSTOM0] != null:
				fmt |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			if arr.size() > Mesh.ARRAY_CUSTOM1 and arr[Mesh.ARRAY_CUSTOM1] != null:
				fmt |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	if mesh.get_surface_count() == 0:
		return
	var mi := _piece(holder, mesh)
	var body := w.find_child("Body", true, false) as MeshInstance3D
	mi.material_override = body.get_surface_override_material(0) if body and body.get_surface_override_material(0) else rig.material()
	_sight(holder)


## Its sight line (gun space - x across, y along the barrel, z up): over the middle of its top, at its back third - meta
## "sight" (aiming down it: this on the view's centre).
static func _sight(holder: Node3D) -> void:
	var box := AABB()
	var first := true
	for c in holder.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh:
			var bb: AABB = (c as MeshInstance3D).transform * (c as MeshInstance3D).mesh.get_aabb()
			box = bb if first else box.merge(bb)
			first = false
	if first:
		return
	holder.set_meta("sight", Vector3(box.get_center().x, box.position.y + box.size.y * 0.3, box.end.z + 0.03))


static func _piece(holder: Node3D, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	holder.add_child(mi)
	return mi
