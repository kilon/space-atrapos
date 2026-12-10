extends SceneTree
## Pictures of the ship designs, to look them over (a development tool): each design of each empire
## (EmpireHulls) and your ship (MinoanShip) built as the game builds them, lit by a sun, seen from three
## sides - a PNG a view into --out. In a window (its pictures are drawn):
##   godot --path . -s tools/ship_sheet.gd -- --bot --mute --out=DIR [athens sparta ... | yours] [--small|--big] [--gear]
## (--gear: legs out, the ramp down, as landed; no names: every empire. --bridge: the empires' designs with their rooms
## inside too, two more views - "seat", the pilot's first-person view from the bridge's seat, and "door", the cockpit
## seen from its room's way in. --thrust: the manoeuvring thrusters firing, lifting it and sliding it to starboard.
## --ec: built as spline cages - every ship is one now, the flags only label the pictures; --pair: two builds side by side, one picture a
## view; --wire (with --ec / --pair): one more panel - the cage's quads drawn over it.)

const VIEWS := [["front", Vector3(-0.9, 0.55, -1.25)], ["rear", Vector3(1.0, 0.4, 1.3)], ["under", Vector3(-0.8, -0.75, 1.1)], ["top", Vector3(0.001, 1.0, 0.02)]]

var _out := "user://ship_sheet"
var _want: Array = []
var _sizes := [false, true]
var _gear := false
var _bridge := false
var _thrust := false
var _modes := [false]   # (built the old way / as ECurve cages - one panel each)
var _wire := false


func _initialize() -> void:
	_run()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a == "--small":
			_sizes = [false]
		elif a == "--big":
			_sizes = [true]
		elif a == "--gear":
			_gear = true
		elif a == "--bridge":
			_bridge = true
		elif a == "--thrust":
			_thrust = true
		elif a == "--ec":
			_modes = [true]
		elif a == "--pair":
			_modes = [false, true]
		elif a == "--wire":
			_wire = true
		elif not a.begins_with("--"):
			_want.append(a)
	DirAccess.make_dir_recursive_absolute(_out)
	for i in 3:
		await process_frame
	var cosmos: GDScript = load("res://scripts/world/space/cosmos.gd")
	cosmos.call("start_noise")   # (the materials' wear is drawn from it: made before they are)
	while cosmos.call("noise_ready") == null:
		await process_frame
	var kit: GDScript = load("res://scripts/world/models/empire_kit.gd")
	var hulls: GDScript = load("res://scripts/world/models/empire_hulls.gd")
	var looks: Dictionary = kit.get_script_constant_map()["LOOKS"]
	var emps: Array = looks.keys() if _want.is_empty() else _want
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR   # (as the game's space: Cosmos)
	env.ambient_light_color = Color(0.11, 0.12, 0.15)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.tonemap_white = 8.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, -2.3, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()   # (a planet's light from below: its underside seen)
	fill.rotation = Vector3(0.9, 0.8, 0)
	fill.light_energy = 0.25
	fill.light_color = Color(0.6, 0.75, 1.0)
	vp.add_child(fill)
	var cam := Camera3D.new()
	cam.fov = 35.0
	cam.far = 4000.0
	vp.add_child(cam)
	for emp in emps:
		for big in _sizes:
			if str(emp) == "yours" and big:
				continue
			for v in (1 if str(emp) == "yours" else int(hulls.get_script_constant_map()["VARIANTS"])):
				var base := "%s_%s_%d" % [str(emp) if str(emp) != "" else "plain", "big" if big else "small", v + 1]
				var panels := {}   # view -> [Image...] (a panel a mode, then the wire)
				for ec: bool in _modes:
					hulls.call("remake")
					var holder := Node3D.new()
					vp.add_child(holder)
					var reach := _make(holder, hulls, kit, str(emp), big, v)
					var tag := "_ec" if ec and _modes.size() == 1 else ("_old" if _modes.size() > 1 and not ec else ("_ec" if ec else ""))
					var bviews: Array = []
					if _bridge and str(emp) != "yours":
						bviews = _rooms(holder, hulls, str(emp), big, v, reach)
					for view in bviews:
						cam.global_transform = view[1]
						cam.fov = 75.0
						cam.near = 0.05
						for i in 3:
							await process_frame
						await RenderingServer.frame_post_draw
						vp.get_texture().get_image().save_png(_out.path_join("%s%s_%s.png" % [base, tag, view[0]]))
					cam.fov = 35.0
					cam.near = 0.05
					var wires := [false, true] if ec and _wire else [false]
					for w: bool in wires:
						if w:
							_wire_over(holder, hulls, str(emp), big, v)
						for view in VIEWS:
							var dir: Vector3 = (view[1] as Vector3).normalized()
							cam.position = dir * reach * 2.9
							cam.look_at(Vector3.ZERO, Vector3.UP if absf(dir.y) < 0.95 else Vector3(0, 0, -1))
							for i in 3:
								await process_frame
							await RenderingServer.frame_post_draw
							var img := vp.get_texture().get_image()
							if not panels.has(view[0]):
								panels[view[0]] = []
							(panels[view[0]] as Array).append(img)
					holder.queue_free()
					await process_frame
				for view in VIEWS:
					var imgs: Array = panels.get(view[0], [])
					if imgs.size() == 1:
						var tag := "_ec" if _modes[0] else ""
						(imgs[0] as Image).save_png(_out.path_join("%s%s_%s.png" % [base, tag, view[0]]))
					elif imgs.size() > 1:
						_side_by_side(imgs).save_png(_out.path_join("%s_%s_%s.png" % [base, "pair" if _modes.size() > 1 else "ec", view[0]]))
	hulls.call("remake")
	hulls.call("finish")
	quit()


## A design (`emp` "yours": your ship) built into `holder` as the game places it (its rig posed with --gear,
## thrusters with --thrust): its half length.
func _make(holder: Node3D, hulls: GDScript, kit: GDScript, emp: String, big: bool, v: int) -> float:
	var reach := 0.0
	if emp == "yours":
		var ms: GDScript = load("res://scripts/world/models/minoan_ship.gd")
		var e: Dictionary = ms.call("meshes")
		var hold := Node3D.new()
		hold.name = "Hull"
		holder.add_child(hold)
		var body := MeshInstance3D.new()
		body.mesh = e["full"]
		body.material_override = kit.call("mat", "hull")
		hold.add_child(body)
		var gl := MeshInstance3D.new()
		gl.mesh = e["glass"]
		gl.material_override = kit.call("glass")
		hold.add_child(gl)
		var rig: GDScript = load("res://scripts/world/models/ship_rig.gd")
		rig.call("attach", hold, body, e)
		if _gear:
			rig.call("pose", hold, 1.0, 0.0)
		reach = 29.0
	else:
		reach = float(hulls.get_script_constant_map()["BIG" if big else "SMALL"])
		hulls.call("place", holder, emp, "trader" if big else "fighter", reach, v)
		if _gear:
			load("res://scripts/world/models/ship_rig.gd").call("pose", holder.get_node("Hull"), 1.0, 1.0)
	if _thrust:   # (its manoeuvring thrusters firing: lifting and sliding to starboard - ship_thrusters.gd)
		var th: GDScript = load("res://scripts/world/models/ship_thrusters.gd")
		for i in 20:
			th.call("drive", holder, 1.0 / 30.0, Vector3(0.8, 1.0, 0.0))
	return reach


## The design's cage (its ECM's quads, each layer at its rest frame) drawn as lines over the ship in `holder`: a
## shader pulls them a hair toward the eye so the faces under them don't hide them.
func _wire_over(holder: Node3D, hulls: GDScript, emp: String, big: bool, v: int) -> void:
	var ecm: Dictionary = {}
	if emp == "yours":
		ecm = load("res://scripts/world/player/cosmos_ship.gd").call("hull_arrays").get("ecm", {})
	else:
		var reach := float(hulls.get_script_constant_map()["BIG" if big else "SMALL"])
		ecm = hulls.call("design", hulls.call("_emp", emp), big, v, reach).get("ecm", {})
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var any := false
	for L: Dictionary in ecm.get("layers", []):
		var lx: Transform3D = L.get("xf", Transform3D())
		for o: Dictionary in L.get("objects", []):
			var xf: Transform3D = lx * (o.get("xf", Transform3D()) as Transform3D)
			var p: PackedVector3Array = o["p"]
			var f: PackedInt32Array = o["f"]
			for k in f.size() / 4:
				for j in 4:
					im.surface_add_vertex(xf * p[f[4 * k + j]])
					im.surface_add_vertex(xf * p[f[4 * k + (j + 1) % 4]])
					any = true
	if not any:
		im.surface_add_vertex(Vector3.ZERO)
		im.surface_add_vertex(Vector3.ZERO)
	im.surface_end()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled;\nvoid vertex() { POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0); POSITION.z += 0.002 * POSITION.w; }\nvoid fragment() { ALBEDO = vec3(0.1, 1.0, 0.75); }\n"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var mi := MeshInstance3D.new()
	mi.name = "Cage"
	mi.mesh = im
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hull: Node3D = holder.get_node_or_null("Hull")
	(hull if hull != null else holder).add_child(mi)


## Panels in a row, each halved: one picture.
func _side_by_side(imgs: Array) -> Image:
	var w := 0
	var h := 0
	var small: Array = []
	for im: Image in imgs:
		var c := im.duplicate() as Image
		c.convert(Image.FORMAT_RGB8)
		c.resize(c.get_width() * 3 / 4, c.get_height() * 3 / 4, Image.INTERPOLATE_LANCZOS)
		small.append(c)
		w += c.get_width()
		h = maxi(h, c.get_height())
	var out := Image.create(w + 4 * (small.size() - 1), h, false, Image.FORMAT_RGB8)
	out.fill(Color(0.3, 0.3, 0.3))
	var x := 0
	for c: Image in small:
		out.blit_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), Vector2i(x, 0))
		x += c.get_width() + 4
	return out


## The design's rooms inside it (TraderInteriorLook, as CosmosNpcInterior lays them) and a lamp in its cockpit; the
## bridge's two views ([name, camera's transform]).
func _rooms(holder: Node3D, hulls: GDScript, emp: String, big: bool, v: int, reach: float) -> Array:
	var dz: Dictionary = hulls.call("design", hulls.call("_emp", emp), big, v, reach)
	var lay: Dictionary = dz["lay"]
	var door: Dictionary = lay["door"]
	var til: GDScript = load("res://scripts/world/looks/trader_interior_look.gd")
	var out: Dictionary = til.call("make", [dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"]), lay.get("hatch", {}), lay.get("ports", []), lay.get("canopy", {})], {}, false)
	var hull: Node3D = holder.get_node("Hull")
	var mi := MeshInstance3D.new()
	mi.mesh = out["mesh"]
	mi.material_override = load("res://scripts/world/models/empire_kit.gd").call("mat", "inside", hulls.call("_emp", emp))
	hull.add_child(mi)
	var n: Dictionary = out.get("nose", {})
	if n.is_empty():
		return []
	var eye: Vector3 = n["eye"]
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, eye.y + 0.6, eye.z + 1.5)
	lamp.omni_range = 9.0
	lamp.light_energy = 1.2
	hull.add_child(lamp)
	var z1 := float(n["z1"])
	var at := Vector3(0, float(n["yb"]) + 1.6, z1 + 3.0)
	var seat := Transform3D(Basis(), eye).looking_at(eye + Vector3(0, -0.12, -1), Vector3.UP)
	var way := Transform3D(Basis(), at).looking_at(eye + Vector3(0, 0.2, 0), Vector3.UP)
	return [["seat", hull.global_transform * seat], ["door", hull.global_transform * way]]
