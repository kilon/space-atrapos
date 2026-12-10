extends SceneTree
## Pictures of the ship designs, to look them over (a development tool): each design of each empire
## (EmpireHulls) and your ship (MinoanShip) built as the game builds them, lit by a sun, seen from three
## sides - a PNG a view into --out. In a window (its pictures are drawn):
##   godot --path . -s tools/ship_sheet.gd -- --bot --mute --out=DIR [athens sparta ... | yours] [--small|--big] [--gear]
## (--gear: legs out, the ramp down, as landed; no names: every empire. --bridge: the empires' designs with their rooms
## inside too, two more views - "seat", the pilot's first-person view from the bridge's seat, and "door", the cockpit
## seen from its room's way in. --thrust: the manoeuvring thrusters firing, lifting it and sliding it to starboard.)

const VIEWS := [["front", Vector3(-0.9, 0.55, -1.25)], ["rear", Vector3(1.0, 0.4, 1.3)], ["under", Vector3(-0.8, -0.75, 1.1)], ["top", Vector3(0.001, 1.0, 0.02)]]

var _out := "user://ship_sheet"
var _want: Array = []
var _sizes := [false, true]
var _gear := false
var _bridge := false
var _thrust := false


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
			for v in (1 if str(emp) == "yours" else int(hulls.get_script_constant_map()["VARIANTS"])):
				var holder := Node3D.new()
				vp.add_child(holder)
				var reach := 0.0
				if str(emp) == "yours":
					if big:
						holder.queue_free()
						continue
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
					hulls.call("place", holder, str(emp), "trader" if big else "fighter", reach, v)
					if _gear:
						load("res://scripts/world/models/ship_rig.gd").call("pose", holder.get_node("Hull"), 1.0, 1.0)
				if _thrust:   # (its manoeuvring thrusters firing: lifting and sliding to starboard - ship_thrusters.gd)
					var th: GDScript = load("res://scripts/world/models/ship_thrusters.gd")
					for i in 20:
						th.call("drive", holder, 1.0 / 30.0, Vector3(0.8, 1.0, 0.0))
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
					vp.get_texture().get_image().save_png(_out.path_join("%s_%s_%d_%s.png" % [str(emp) if str(emp) != "" else "plain", "big" if big else "small", v + 1, view[0]]))
				cam.fov = 35.0
				cam.near = 0.05
				for view in VIEWS:
					var dir: Vector3 = (view[1] as Vector3).normalized()
					cam.position = dir * reach * 2.9
					cam.look_at(Vector3.ZERO, Vector3.UP if absf(dir.y) < 0.95 else Vector3(0, 0, -1))
					for i in 3:
						await process_frame
					await RenderingServer.frame_post_draw
					var name := "%s_%s_%d_%s.png" % [str(emp) if str(emp) != "" else "plain", "big" if big else "small", v + 1, view[0]]
					vp.get_texture().get_image().save_png(_out.path_join(name))
				holder.queue_free()
				await process_frame
	hulls.call("finish")
	quit()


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
