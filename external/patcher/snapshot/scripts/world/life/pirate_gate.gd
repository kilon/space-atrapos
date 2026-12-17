extends Node3D
## A pirate camp's gates (the palisade's gaps): two plated leaves a gap, sliding along the inside of the wall - shut, they close
## the gap; someone near (you, or anyone on foot - the camp's own) and they run open. Made by pirate_director._dress_palisade
## (a child "Gates" of the camp's "Props"); meta "gates": [{"c": Vector3 (camp-local), "leaves": [[MeshInstance3D, closed:
## Transform3D, open: Transform3D], ...], "k": 0..1 open}]. pirate_director.push_walker reads the leaves where they stand.
## No class_name: loaded by path (live code).

const NEAR := 6.5          # m: this close to a gate's middle (camp-local, flat) and it opens
const SPEED := 1.0 / 0.9   # its leaves run open (or shut) in ~0.9 s
const LOOK_EVERY := 0.2    # s between looks for who's near


func _process(delta: float) -> void:
	var gates: Array = get_meta("gates", [])
	if gates.is_empty():
		return
	var t := float(get_meta("look_t", 0.0)) - delta
	if t <= 0.0:
		t = LOOK_EVERY
		_who_near(gates)
	set_meta("look_t", t)
	for g: Dictionary in gates:
		var want := 1.0 if bool(g.get("want", false)) else 0.0
		var k := float(g.get("k", 0.0))
		if k == want:
			continue
		k = move_toward(k, want, delta * SPEED)
		g["k"] = k
		var s := smoothstep(0.0, 1.0, k)
		for lf: Array in g["leaves"]:
			var m = lf[0]
			if is_instance_valid(m):
				(m as Node3D).transform = (lf[1] as Transform3D).interpolate_with(lf[2], s)


## Each gate's "want": someone on foot within NEAR of it.
func _who_near(gates: Array) -> void:
	var camp := get_parent().get_parent() as Node3D   # (Props > the camp node)
	if camp == null:
		return
	var c := get_tree().current_scene
	var who: Array = []
	var w = c.get("walker") if c else null
	if w != null and is_instance_valid(w) and w.get("deck") == null:
		who.append(camp.to_local(w.global_position))
	var npcs = c.get("npcs") if c else null
	if npcs is Array:
		var cp := camp.global_position
		var lay: Dictionary = camp.get_meta("layout", {})
		var reach := float(lay.get("radius", 50.0)) + NEAR + 4.0   # (out to the gates of a big camp too - its wall 80 m and more out)
		for p in npcs:
			if p != null and is_instance_valid(p) and (p as Node3D).global_position.distance_squared_to(cp) < reach * reach:
				who.append(camp.to_local((p as Node3D).global_position))
	for g: Dictionary in gates:
		var gc: Vector3 = g["c"]
		var near := false
		for lp: Vector3 in who:
			if Vector2(lp.x - gc.x, lp.z - gc.z).length() < NEAR and absf(lp.y - gc.y) < 4.0:
				near = true
				break
		g["want"] = near
