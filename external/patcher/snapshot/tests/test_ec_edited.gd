extends TestCase
## The game builds plain meshes; ECurve cages only in Morpheas and for edited assets (ec_edited.gd, the user 2026-12-17).

const E := preload("res://scripts/world/ecurve/ec_edited.gd")
const SEC := preload("res://scripts/world/models/station_ec.gd")
const CEC := preload("res://scripts/world/life/creature_ec.gd")


func setup() -> void:
	E.set_all(false)


func teardown() -> void:
	E.set_all(false)


func test_switch() -> void:
	check(not E.cages(), "off by default (the game)")
	check_eq(E.tag(), "", "no cache tag")
	var inside: Variant = E.with_cages(func(): return E.cages())
	check(inside, "with_cages: on inside")
	check(not E.cages(), "with_cages: off again after")
	E.set_all(true)
	check(E.cages(), "set_all(true): Morpheas")
	check_eq(E.tag(), "|ec", "cage tag")


func test_game_is_plain() -> void:
	check(not SEC.is_rec(SEC.mesher("body")), "a station's mesher: the plain Mesher")
	var d := ShipKit.Design.new()
	check(not d.has_meta("ec"), "a ship design: plain meshers")
	var out := EmpireHulls.design("athens", false, 0, 20.0)
	check(not out.has("ecm") and not (out["full"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty(), "a ship: plain arrays, no cage model")
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	var r := CEC.to_cages(arr, {})
	check((r["objects"] as Array).is_empty() and (r["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() == 3, "a creature kit: its own arrays, no cages")


func test_edited_is_cages() -> void:
	var made: Variant = E.with_cages(func(): return SEC.is_rec(SEC.mesher("body")))
	check(made, "an edited asset (with_cages): the cage recorder")
	var d: Variant = E.with_cages(func(): return ShipKit.Design.new())
	check((d as Object).has_meta("ec"), "an edited ship: cage recorders")
