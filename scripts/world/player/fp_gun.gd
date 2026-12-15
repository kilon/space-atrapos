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
const KICK := 0.035                         # m it jumps back a shot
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
	if str(holder.get_meta("kind", "")) != kind:
		_build(holder, kind, w)
	var k := float(w.get_meta("gun_k", 0.0)) if w.get("arms") != null and not (w.has_method("melee") and w.melee()) else 1.0
	var show := kind != "" and k > 0.02 and pitch > DOWN and not bool(w.get("swimming")) and not bool(w.get("diving"))
	holder.visible = show
	_body_gun(w, not show)   # (the body's own shrunk away while the copy shows: one weapon in view, never two)
	if not show:
		return
	var arms: Object = w.get("arms")
	var aim := float(arms.get("aim_k")) if arms != null else 0.0
	var shot := float(w.get("_shot_t")) if w.get("_shot_t") != null else 9.0
	var kick := maxf(0.0, 1.0 - shot / 0.12)
	var at := LOW.lerp(RAISED, aim) + Vector3(0, 0, KICK * kick)
	var b := _frame() * Basis(Vector3.RIGHT, -0.12 * kick)   # (the barrel ahead, its top up; a shot tips it)
	var s := smoothstep(0.0, 1.0, k)
	var was: Transform3D = holder.get_meta("at", Transform3D(b, at))
	var t := Transform3D(b, was.origin.lerp(at, 1.0 - exp(-delta * 18.0)))
	holder.set_meta("at", t)
	holder.transform = Transform3D(t.basis.scaled(Vector3.ONE * maxf(s, 0.001)), t.origin)


## Hidden (out of your eyes, in the ship).
static func off(cam: Camera3D) -> void:
	var holder := cam.get_node_or_null("FPGun") as Node3D
	if holder:
		holder.visible = false
	var w = cam.get("walker")
	if w != null and is_instance_valid(w):
		_body_gun(w, true)


## The body's own weapon (its "gun" bone - the rifle's bones and the other weapons' pieces ride it) shown, or shrunk
## to nothing (like the head through your eyes); a pose scale - the clips never key it.
static func _body_gun(w: Node3D, on: bool) -> void:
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
			return
		return
	var rig: GDScript = load("res://scripts/world/models/equip_rig.gd")
	var look: Dictionary = rig.look_of(rig.wearer_of("player"), kind)
	var mesh := ArrayMesh.new()
	for part: Dictionary in look.get("parts", []):
		if str(part["bone"]) == "gun" and not bool(part.get("field", false)):
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part["arrays"])
	if mesh.get_surface_count() == 0:
		return
	var mi := _piece(holder, mesh)
	var body := w.find_child("Body", true, false) as MeshInstance3D
	mi.material_override = body.get_surface_override_material(0) if body and body.get_surface_override_material(0) else rig.material()


static func _piece(holder: Node3D, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	holder.add_child(mi)
	return mi
