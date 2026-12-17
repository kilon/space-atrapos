extends TestCase
## Enemies' awareness (npc_awareness.gd): neutral -> alert (heard / lost you) -> attack (sees you) -> alert -> neutral,
## each change shown as an overlay that is taken off after its flash.

const AW := "res://scripts/world/life/npc_awareness.gd"


func _npc() -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	n.add_child(mi)
	tree.root.add_child(n)
	return n


func test_states_and_their_overlays() -> void:
	var A: GDScript = load(AW)
	var n := _npc()
	var foe := Node3D.new()
	tree.root.add_child(foe)
	foe.global_position = Vector3(20, 0, 0)
	var st := {}
	var gs := {}
	check_eq(A.state(st), "neutral", "neutral at first")
	A.think(n, st, foe, true, gs, 10.0, null, true)
	check_eq(A.state(st), "attack", "sees you: attack")
	var mi: MeshInstance3D = n.get_child(0)
	check(mi.material_overlay != null and is_equal_approx((mi.material_overlay as ShaderMaterial).get_shader_parameter("tint").r, 1.0), "shown: the red overlay on its body")
	gs["lk"] = Vector3(18, 0, 0)
	A.think(n, st, null, false, gs, 12.0, null, true)
	check_eq(A.state(st), "alert", "lost sight of you: alert")
	check((st["aw_spot"] as Vector3).is_equal_approx(Vector3(18, 0, 0)), "searching where you were last seen")
	var g: Vector3 = A.search_goal(n, st, Vector3.UP, 12.0)
	check(g.is_equal_approx(Vector3(18, 0, 0)), "to the spot itself first")
	A.think(n, st, null, false, gs, 12.0 + A.ALERT_HOLD * 0.5, null, true)
	check_eq(A.state(st), "alert", "still alert a minute on")
	A.think(n, st, null, false, gs, 12.0 + A.ALERT_HOLD + 1.0, null, true)
	check_eq(A.state(st), "neutral", "back to neutral a couple of minutes on")
	var t0 := Time.get_ticks_msec()
	while mi.material_overlay != null and Time.get_ticks_msec() - t0 < patience(6000):
		await tree.process_frame
	check(mi.material_overlay == null, "the overlay taken off after its flash: nothing drawn while it holds a state")
	var st2 := {}
	A.think(n, st2, foe, false, {}, 1.0, null, true)
	check_eq(A.state(st2), "alert", "shot at by one it can't see: alert, not attack")
	n.free()
	foe.free()
