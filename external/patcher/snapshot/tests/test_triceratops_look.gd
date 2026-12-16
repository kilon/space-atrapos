extends TestCase
## The triceratops (triceratops_look.gd): a valid ECurve model, every object closed and neutral, nothing detached.

const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const K := preload("res://scripts/world/ecurve/ec_kit.gd")


func test_triceratops() -> void:
	var look: Script = load("res://scripts/world/looks/triceratops_look.gd")
	var out: Dictionary = look.build(1, {})
	var m: Dictionary = out["model"]
	check_eq(ECM.validate(m), "", "the model valid")
	check_eq(K.check_layers(m, look.LAYERS), "", "every layer declared")
	var boxes := []
	for L: Dictionary in m["layers"]:
		for o: Dictionary in L["objects"]:
			check_eq(int(o["state"]), ECO.NEUTRAL, "%s neutral" % o["id"])
			var xf: Transform3D = o.get("xf", Transform3D.IDENTITY)
			var box := AABB()
			var first := true
			for q: Vector3 in o["p"]:
				box = AABB(xf * q, Vector3.ZERO) if first else box.expand(xf * q)
				first = false
			boxes.append(box)
	# nothing detached: every object's box touches the rest (one group)
	var group := []
	for i in boxes.size():
		group.append(i)
	var changed := true
	while changed:
		changed = false
		for i in boxes.size():
			for j in range(i + 1, boxes.size()):
				if group[i] != group[j] and (boxes[i] as AABB).grow(0.01).intersects(boxes[j]):
					var g: int = mini(group[i], group[j])
					group[i] = g
					group[j] = g
					changed = true
	for i in boxes.size():
		check_eq(group[i], 0, "object %d joined to the body" % i)
	var size: Vector3 = out["size"]
	check(size.z > 7.5 and size.y > 4.0, "its size: 8 m long, over 4 m high")
