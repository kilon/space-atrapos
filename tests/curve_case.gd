extends TestCase
## Shared by the ECurves editor's tests (test_curve_*.gd, test_ec_input.gd, test_ec_snap.gd): the editor (Morpheas's
## modelling) opened and closed, ECurve objects added, Edit mode, the mouse and the keys sent to the view - since
## 2026-12-10 (the quad-only rebuild: ECurve objects of quads; the sketched curves and solids are gone).

const ECurvesAt := preload("res://tests/ecurves_at.gd")   # (ECurves: Morpheas's modelling)
const CT := preload("res://scripts/editor/mesh/curve_tools.gd")
const Shapes := preload("res://scripts/editor/mesh/shapes.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const MECM := preload("res://scripts/editor/morpheas/morpheas_ecm.gd")


func _editor() -> Control:
	var ed: Control = ECurvesAt.open(tree)
	ed.view.size = Vector2(1000, 700)
	await tree.process_frame
	await tree.process_frame
	return ed


func _done(ed: Control) -> void:
	if ed and is_instance_valid(ed):
		for i in 600:   # (its meshing jobs done first - waited for frame by frame: a worker may need the main thread)
			if not MECM.busy(ed):
				break
			MECM.poll(ed)
			await tree.process_frame
		ed.queue_free()
	await tree.process_frame


static func _rect(w: float, d: float, ccw := true) -> Dictionary:
	var k := PackedVector3Array([Vector3(0, 0, 0), Vector3(w, 0, 0), Vector3(w, 0, d), Vector3(0, 0, d)])
	if not ccw:
		k.reverse()
	return {"kind": "line", "ctrl": k, "closed": true, "n": Vector3.UP}


func _vol(p: MeshInstance3D) -> float:
	return Shapes.volume(p.mesh)


## A primitive ECurve object (`kind`: box, sphere, tube, torus, plane) added at the middle, the camera looking at it.
func _add(ed: Control, kind := "box", at := Vector3.INF) -> MeshInstance3D:
	var n: MeshInstance3D = ed.curve_tools.add_primitive(kind, at)
	ed.view.frame(AABB(n.global_position - Vector3.ONE * 1.5, Vector3.ONE * 3.0))
	await tree.process_frame
	return n


## Edit mode on `n`, select mode `kind` (0 vertices, 1 edges, 2 faces, 3 auto).
func _edit(ed: Control, n: MeshInstance3D, kind := 0) -> void:
	ed.select_part(n)
	ed.curve_tools.set_edit_mode(true, [n])
	ed.curve_tools.set_edit_kind(kind)


## Where object `n`'s point `i` is on the view.
func _pt(ed: Control, n: MeshInstance3D, i: int) -> Vector2:
	var p: PackedVector3Array = ECO_of(n)["p"]
	return ed.view.project(n.global_transform * p[i])


## Where face `fi` of `n`'s middle is on the view.
func _face_at(ed: Control, n: MeshInstance3D, fi: int) -> Vector2:
	var o := ECO_of(n)
	var f: PackedInt32Array = o["f"]
	var p: PackedVector3Array = o["p"]
	var c := Vector3.ZERO
	for j in 4:
		c += p[f[fi * 4 + j]] * 0.25
	return ed.view.project(n.global_transform * c)


static func ECO_of(n: Node) -> Dictionary:
	return n.get_meta("eco", {})


## The face of `n` most turned to the camera.
func _front_face(ed: Control, n: MeshInstance3D) -> int:
	var o := ECO_of(n)
	var best := -1
	var bd := -INF
	var eye: Vector3 = ed.view.cam.global_position
	var U: GDScript = load("res://scripts/editor/ecurve/ops/op_util.gd")
	for fi in ECO.face_count(o):
		var c: Vector3 = n.global_transform * U.centre(o, fi)
		var nn: Vector3 = (n.global_transform.basis * U.normal(o, fi)).normalized()
		var d := nn.dot((eye - c).normalized())
		if d > bd:
			bd = d
			best = fi
	return best


func _mouse_btn(pos: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT, double := false) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = pos
	e.double_click = double
	e.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if pressed else 0
	return e


func _motion(pos: Vector2, rel := Vector2.ZERO, mask := MOUSE_BUTTON_MASK_LEFT) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.relative = rel
	e.button_mask = mask
	return e


## The view given `e` (as a click or move in it would).
func _in(ed: Control, e: InputEvent) -> void:
	ed._view_input(e)


## A left drag in the view from `a` to `b` (in `steps` moves) - let go at the end.
func _drag(ed: Control, a: Vector2, b: Vector2, steps := 6, button := MOUSE_BUTTON_LEFT) -> void:
	_in(ed, _mouse_btn(a, true, button))
	var was := a
	for i in steps:
		var p := a.lerp(b, float(i + 1) / steps)
		_in(ed, _motion(p, p - was, MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT))
		was = p
	_in(ed, _mouse_btn(b, false, button))


func _key(ct, code: int, uni := 0) -> bool:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	e.unicode = uni
	return ct.key(e)


func _type(ct, text: String) -> void:
	for ch in text:
		_key(ct, KEY_NONE, ch.unicode_at(0))


## The undo steps' count.
static func _steps(ed: Control) -> int:
	return (ed._undo as Array).size()
