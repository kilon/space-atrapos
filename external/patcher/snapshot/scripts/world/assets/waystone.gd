extends RefCounted
## Waystone: a carved boundary stele - a stepped plinth, a tapering shaft in banded
## courses, a capital and a lamp on top - in an empire's look (EmpireKit: its stone,
## its paint, its lamps). A procedural asset of Morpheas (CustomAssets): build() runs
## on a worker and returns plain mesh arrays, no nodes.

const PARAMS := {
	"height": [7.0, 2.0, 24.0],
	"courses": [5, 1, 14],
	"sides": [8, 3, 24],
	"lean": [0.04, 0.0, 0.3],
	"empire": ["minoa", ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "pirates"]],
}


static func build(seed: int, params: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m := EmpireKit.Mesher.new()
	var h: float = params["height"] * rng.randf_range(0.85, 1.15)
	var r := 0.55 + h * 0.05
	var sides: int = params["sides"]
	# The plinth: two steps.
	m.box(Vector3(r * 4.2, 0.35, r * 4.2), Transform3D(Basis.IDENTITY, Vector3(0, 0.175, 0)), EmpireKit.IRON)
	m.box(Vector3(r * 3.2, 0.4, r * 3.2), Transform3D(Basis.IDENTITY, Vector3(0, 0.55, 0)), EmpireKit.MAIN)
	# The shaft: courses that taper and lean a little, a painted band between each.
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * float(params["lean"])
	var n: int = params["courses"]
	var y := 0.75
	var step := (h - 1.6) / n
	for i in n:
		var r0 := lerpf(r, r * 0.7, float(i) / n)
		var r1 := lerpf(r, r * 0.7, float(i + 1) / n)
		var a := Vector3(0, y, 0) + lean * y
		var b := Vector3(0, y + step * 0.86, 0) + lean * (y + step)
		m.cyl(a, b, r0, r1, EmpireKit.MAIN, sides)
		var c := Vector3(0, y + step, 0) + lean * (y + step)
		m.cyl(b, c, r1 * 1.04, r1 * 1.04, EmpireKit.ACCENT, sides)
		y += step
	# The capital and its lamp.
	var top := Vector3(0, y, 0) + lean * y
	m.box(Vector3(r * 2.0, 0.35, r * 2.0), Transform3D(Basis.IDENTITY, top + Vector3(0, 0.18, 0)), EmpireKit.GOLD)
	m.cyl(top + Vector3(0, 0.35, 0), top + Vector3(0, 0.85, 0), r * 0.35, r * 0.25, EmpireKit.LAMP, sides)
	return {"surfaces": [{"arrays": m.arrays(), "material": "hull:" + str(params["empire"])}], "size": h}
