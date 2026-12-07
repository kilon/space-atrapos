extends SceneTree
## Pictures of the equipment worn (a development tool): characters dressed as the game dresses them (CosmosModels
## merged, EquipRig's pieces on their bones), each kit in three poses - the gun clips' stance (gun_idle), a blow at
## its height (the weapon in the hand) and walking (the weapon slung) - from the front-left and the back-right.
## One picture a kit ("equip_<name>.png") into --out. In a window (its pictures are drawn):
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/equip_sheet.gd -- --bot --mute --out=DIR [names]
## Class names loaded at run time (a -s script).

const VIEW := Vector2i(420, 520)
## name: [model id, gear kinds, recolour empire ("" none)]
const KITS := {
	"automaton_hoplite": ["player", ["dory_spear", "bronze_helmet", "bronze_vambraces", "buckler_field"], ""],
	"automaton_myrmidon": ["player", ["labrys", "crested_helmet", "plated_vambraces", "aegis_field"], ""],
	"automaton_argonaut": ["player", ["marksman_rifle", "visor_helmet", "plated_vambraces", "buckler_field"], ""],
	"automaton_pistols": ["player", ["bolt_pistol", "visor_helmet"], ""],
	"automaton_plasma": ["player", ["plasma_pistol", "crested_helmet"], ""],
	"automaton_storm": ["player", ["storm_labrys", "bronze_helmet", "bronze_vambraces"], ""],
	"automaton_lightning": ["player", ["lightning_spear", "visor_helmet", "aegis_field"], ""],
	"spartan": ["spartan", ["dory_spear", "crested_helmet", "bronze_vambraces", "buckler_field"], "sparta"],
	"guard": ["guard", ["labrys", "bronze_helmet", "plated_vambraces"], "minoa"],
	"minoan": ["minoan", ["dory_spear", "bronze_helmet", "bronze_vambraces"], "minoa"],
	"athenian": ["athenian", ["marksman_rifle", "visor_helmet", "aegis_field"], "athens"],
	"mycenaean": ["mycenaean", ["labrys", "bronze_helmet", "plated_vambraces"], "mycenae"],
	"ionian": ["ionian", ["plasma_pistol", "visor_helmet", "buckler_field"], "ionia"],
	"cycladic": ["cycladic", ["dory_spear", "bronze_helmet", "bronze_vambraces"], "cyclades"],
	"pirate": ["pirate", ["bolt_pistol", "bronze_vambraces", "buckler_field"], ""],
}
const POSES := [["gun_idle", 0.3], ["cross", 0.5], ["hook", 0.5], ["walk", 0.3]]

var _out := "user://equip_sheet"
var _want: Array = []


func _initialize() -> void:
	_run()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif not a.begins_with("--") and KITS.has(a):
			_want.append(a)
	if _want.is_empty():
		_want = KITS.keys()
	DirAccess.make_dir_recursive_absolute(_out)
	for i in 3:
		await process_frame
	var cosmos: GDScript = load("res://scripts/world/space/cosmos.gd")
	cosmos.call("start_noise")
	while cosmos.call("noise_ready") == null:
		await process_frame
	var stage: GDScript = load("res://scripts/world/models/stage3d.gd")
	var models: GDScript = load("res://scripts/world/models/cosmos_models.gd")
	var npc: GDScript = load("res://scripts/world/life/cosmos_npc.gd")
	var rig: GDScript = load("res://scripts/world/models/equip_rig.gd")
	var vp := SubViewport.new()
	vp.size = VIEW
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.32, 0.38, 0.46)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.66, 0.75)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	vp.add_child(sun)
	sun.look_at_from_position(Vector3(-3, 4, 3), Vector3.ZERO, Vector3.UP)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.4, 0.36)
	ground.material_override = gm
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 32.0
	vp.add_child(cam)
	for name in _want:
		var kit: Array = KITS[name]
		var id: String = kit[0]
		if not stage.call("has_model", id):
			print("no model ", id)
			continue
		var shots: Array = []
		for side in [1.0, -1.0]:
			for pose in POSES:
				var model: Node3D = stage.call("_scene", id).instantiate()
				vp.add_child(model)
				if kit[2] != "":
					npc.call("dress", model, id, kit[2], "")
				else:
					models.call("apply", model, id, [], ["gear:rifle"] if id == "player" else (["bone:gun"] if id == "pirate" else []))
				var body: MeshInstance3D = model.find_child("Body", true, false)
				rig.call("dress", model, id, kit[1], body.get_surface_override_material(0) if body else null, null)
				var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
				var clip: String = pose[0]
				if ap and not ap.has_animation(clip):
					clip = "idle" if ap.has_animation("idle") else "guard"
				if ap:
					ap.play(clip, 0.0)
					ap.seek(ap.get_animation(clip).length * float(pose[1]), true)
					ap.pause()
				var at := Vector3(0, 1.0, 0)
				cam.look_at_from_position(at + Vector3(2.2 * side, 0.6, 4.2 if side > 0.0 else -4.2), at, Vector3.UP)
				for i in 4:
					await process_frame
				await RenderingServer.frame_post_draw
				shots.append(vp.get_texture().get_image())
				model.queue_free()
				await process_frame
		var sheet := Image.create(VIEW.x * POSES.size(), VIEW.y * 2, false, Image.FORMAT_RGBA8)
		for i in shots.size():
			var im: Image = shots[i]
			im.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, VIEW), Vector2i((i % POSES.size()) * VIEW.x, (i / POSES.size()) * VIEW.y))
		sheet.save_png(_out.path_join("equip_%s.png" % name))
		print("saved ", name)
	rig.call("finish", true)   # (its looks' workers waited for: no hang at the exit)
	quit()
