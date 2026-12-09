extends Node3D
## One of a city's farm folk on foot (farm_site.gd makes them near you and places them each frame; no class name -
## loaded by path): a farmer walking between his farmhouse and his parked hover vehicle and standing at his door, a
## field hand going along a row of vines or olive trees and stooping to them, the market's keeper behind his counter.
## Its model its people's (CosmosNpc.people_id - made by the game's code: Characters), in the farm's working clothes
## (CosmosModels' recolouring: linen, the empire's accent), unarmed; its clip as it goes (walk, idle, pick_up).
## Talked to (E): town_farms.gd's prompt / talk. Its record in metas: who (role), name, title, lines' seed, site.
##   folk.place(at, fwd, clip)   # its farm's frame (town-local): where it stands, which way it faces, what it does

## The farm's working dress: unbleached linen, the earth's brown, a little of its empire's colour (main, accent, glow).
const WORK_DRESS := [Color(0.78, 0.72, 0.58, 0.9), Color(0.42, 0.3, 0.18, 1.0), Color(0.7, 0.62, 0.4, 0.5)]
const CLIPS := ["idle", "walk", "pick_up", "sit", "console"]


## Who it is: `who` (farmer, hand, keeper), its name and title (the HUD's and the talk's), `emp` its people.
func setup(who: String, nm: String, title: String, emp: String, seed: int) -> void:
	name = "Folk_%s_%d" % [who, absi(seed) % 100000]
	set_meta("who", who)
	set_meta("name", nm)
	set_meta("title", title)
	set_meta("emp", emp)
	set_meta("seed", seed)
	add_to_group("farm_folk")


## Placed (its farm's frame - the parent's): standing at `at`, facing `fwd` (along the ground), doing `clip`.
func place(at: Vector3, fwd: Vector3, clip: String, up := Vector3.UP) -> void:
	var f := fwd - up * fwd.dot(up)
	if f.length_squared() < 1e-6:
		f = Vector3(0, 0, -1) - up * (-up.z)
	transform = Transform3D(Basis.looking_at(f.normalized(), up), at)
	if get_meta("clip", "") != clip:
		set_meta("clip", clip)
		_play(clip)


## Its model made (when it's in - else the next call): its people's, dressed for the fields.
func ensure_model() -> bool:
	if get_node_or_null("Model"):
		return true
	var emp := str(get_meta("emp", "minoa"))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(get_meta("seed", 0))
	var id := CosmosNpc.people_id(emp, rng)
	if not Stage3D.has_model(id):
		return false
	var model: Node3D = Stage3D._scene(id).instantiate()
	model.name = "Model"
	model.rotation.y = PI
	add_child(model)
	var dress: Array = WORK_DRESS.duplicate()
	if emp != "" and Galaxy.EMPIRES.has(emp):
		dress[2] = Color(Galaxy.empire_color(emp), 0.6)
	if str(get_meta("who", "")) == "keeper":
		dress = load("res://scripts/world/life/town_civic.gd").own_dress(id, emp)
	if dress.is_empty():
		CosmosModels.apply(model, id, [], CosmosNpc.WEAPONS)
	else:
		CosmosModels.apply(model, id, dress, CosmosNpc.WEAPONS)
	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		Stage3D.loop_clips(anim, id, CLIPS)
		set_meta("anim", anim)
	_play(str(get_meta("clip", "idle")))
	return true


func _play(clip: String) -> void:
	if not has_meta("anim"):   # (no model yet: get_meta's null default is no default - it would complain)
		return
	var a: Variant = get_meta("anim")
	if not is_instance_valid(a):
		return
	var anim := a as AnimationPlayer
	if anim == null:
		return
	var c := clip if anim.has_animation(clip) else ("idle" if anim.has_animation("idle") else "")
	if c != "" and anim.current_animation != c:
		anim.play(c, 0.25)
		if c != "walk":
			anim.seek(randf() * 1.5, true)
