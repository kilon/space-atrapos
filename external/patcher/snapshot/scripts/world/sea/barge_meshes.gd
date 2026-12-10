extends RefCounted
## The hover barges' meshes (hover_barge_look.gd's, made on a worker once an empire, shared by all its barges) and their
## stops' signs; the glow's material (additive light: the pads' cones, the ripples, the thrusters' plumes). No class
## name (the live-code rule): load("res://scripts/world/sea/barge_meshes.gd").
##   BM.barge(empire)   # {hull, glow, deck} - {} while it's being made (ask again)
##   BM.stop(empire)    # {post, glow, lamp_at} - {} while it's being made

const LOOK := "res://scripts/world/looks/hover_barge_look.gd"

static var _made := {}          # "barge|emp" / "stop|emp" -> its meshes
static var _jobs := {}          # ... -> [job, out]
static var _glow_mat: StandardMaterial3D


static func barge(empire: String) -> Dictionary:
	return _part("barge", empire)


static func stop(empire: String) -> Dictionary:
	return _part("stop", empire)


## (Tests, the warm-up) made now.
static func barge_now(empire: String) -> Dictionary:
	var m := barge(empire)
	while m.is_empty():
		var key := "barge|" + empire + _tag()
		if _jobs.has(key):
			Jobs.wait(int(_jobs[key][0]))
			_jobs[key][0] = -999
		m = barge(empire)
	return m


static func _tag() -> String:
	return (load("res://scripts/world/models/props_ec.gd") as GDScript).call("tag")


static func _part(part: String, empire: String) -> Dictionary:
	var key := part + "|" + empire + _tag()   # (props_ec's cages kept apart: "|ec")
	if _made.has(key):
		return _made[key]
	if not _jobs.has(key):
		var out := {}
		var look: GDScript = load(LOOK)
		var sd := absi(hash(part + "|" + empire))
		_jobs[key] = [Jobs.add(func(): out["d"] = look.call("build", sd, {"empire": empire, "part": part}), false, "hover barge"), out]
		return {}
	var j: Array = _jobs[key]
	if int(j[0]) != -999 and not Jobs.done(int(j[0])):
		return {}
	if int(j[0]) != -999:
		Jobs.wait(int(j[0]))
	_jobs.erase(key)
	var d: Dictionary = j[1].get("d", {})
	if d.is_empty():
		return {}
	var out := {}
	for k in d:
		if d[k] is Array and (d[k] as Array).size() == Mesh.ARRAY_MAX:
			var am := ArrayMesh.new()
			if d[k][Mesh.ARRAY_VERTEX] != null and not (d[k][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d[k])
			out[k] = am
		else:
			out[k] = d[k]
	_made[key] = out
	return out


## The glow's material (shared): additive, unshaded, its vertex colours the light - no shadows, no depth writes.
static func glow_mat() -> StandardMaterial3D:
	if _glow_mat == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.albedo_color = Color(1, 1, 1)
		_glow_mat = m
	return _glow_mat
