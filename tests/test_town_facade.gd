extends TestCase
## A rich house's outside (town_facade.gd): its corner stones stand proud of the posts where its walls meet - never level
## with them (two faces in one plane flicker: the user, 2026-12-22).

func test_corner_stones_proud_of_the_posts() -> void:
	var b := CosmosTown.Builder.new()
	b.rng.seed = 5
	b.emp = "minoa"
	b.begin("houses", Vector3.ZERO)
	b.block(Vector2(-6, -6), Vector2(6, 6), 2, 0.0, 0)
	# the faces looking out along +x at the house's corners: a stone's short, a post's tall
	var stones := {}
	var posts := {}
	for f in range(0, b.verts.size() - 3, 4):
		if b.norms[f].x < 0.99 or b.verts[f].x < 5.9:
			continue
		var lo := b.verts[f]
		var hi := lo
		for v in range(f + 1, f + 4):
			lo = lo.min(b.verts[v])
			hi = hi.max(b.verts[v])
		if maxf(absf(lo.z), absf(hi.z)) < 5.9 or hi.y < 1.0:
			continue
		if hi.y - lo.y > 1.5:
			posts[snappedf(hi.x, 0.001)] = true
		elif hi.y - lo.y > 0.2 and hi.y - lo.y < 0.8 and lo.y > 0.75:
			stones[snappedf(hi.x, 0.001)] = true
	check(not stones.is_empty() and not posts.is_empty(), "both found (stones %s, posts %s)" % [stones.keys(), posts.keys()])
	for x in stones:
		for q in posts:
			check(absf(x - q) > 0.02, "a stone's face 2 cm and more off a post's (%.3f, %.3f)" % [x, q])
