extends TestCase
## The camp's life (camp_life.gd): posts for everyone, none inside a building or a ship, and the way to any of them round
## what's built.

const CL := "res://scripts/world/life/camp_life.gd"


func test_posts_and_ways() -> void:
	var L: GDScript = load(CL)
	var PE: GDScript = load("res://scripts/sim/pirate_empire.gd")
	for sd in [11, 222, 3333, 44444]:
		var lay: Dictionary = PE.layout(sd, 14, [14.0, 12.0])
		var ps: Array = L.posts(lay)
		var bl: Array = L._blocks(lay)
		var kinds := {}
		for p: Array in ps:
			kinds[p[0]] = true
			var at := Vector2((p[1] as Vector3).x, (p[1] as Vector3).z)
			for b: Array in bl:
				var o: Vector2 = L._turn(at - (b[0] as Vector2), -float(b[1]))
				var h: Vector2 = b[2]
				check(absf(o.x) >= h.x or absf(o.y) >= h.y, "%d: a %s post stands in a building" % [sd, p[0]])
		for k in ["fire", "gate", "door", "work"]:
			check(kinds.has(k), "%d: no %s post" % [sd, k])
		# (walked: from each post to the next, a step at a time)
		var stuck := 0
		var through := 0
		for i in ps.size():
			var a: Vector3 = ps[i][1]
			var z: Vector3 = ps[(i * 7 + 3) % ps.size()][1]
			var q := Vector2(a.x, a.z)
			var g := Vector2(z.x, z.z)
			var pa: Array = L.path(bl, q, g)
			if pa.is_empty():
				stuck += 1
			for w: Vector2 in pa:
				for k in range(1, 40):
					var m := q.lerp(w, k / 40.0)
					for b: Array in bl:
						through += int(L._inside(b, m, -0.1))
				q = w
		check(stuck == 0, "%d: %d of %d never got there" % [sd, stuck, ps.size()])
		check(through == 0, "%d: %d steps inside a building" % [sd, through])
