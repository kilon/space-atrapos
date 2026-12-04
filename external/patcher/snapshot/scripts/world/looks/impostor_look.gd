class_name ImpostorLook
extends RefCounted
## The far trees' pictures (FloraLods.bake: each stand from FloraLods.VIEWS sides and above -
## its colours and its normals), then this file's properties (PROPS) worked on them: the
## crowns' and the wood's colours, the light, the normals, the coverage, the detail. Edited
## live in Morpheas (Talos): this file is the "Tree impostors" entry's source - bake() calls
## the game's FloraLods.bake. At their defaults (the game sets none) the atlases are the game's.

## What the atlases are like (AssetProps).
const PROPS := [
	["Crown colour", [
		["crown_hue", 0.0, -0.5, 0.5, "The crowns' leaves turned round the colour wheel."],
		["crown_saturation", 1.0, 0.0, 2.0, "How strong the leaves' colours are (x their own)."],
		["crown_brightness", 1.0, 0.2, 2.0, "How bright the leaves are (x their own)."],
		["crown_red", 1.0, 0.0, 2.0, "The leaves' red (x its own): autumn's reds and golds."],
		["crown_green", 1.0, 0.0, 2.0, "The leaves' green (x its own)."],
		["crown_blue", 1.0, 0.0, 2.0, "The leaves' blue (x its own)."],
	]],
	["Wood colour", [
		["wood_hue", 0.0, -0.5, 0.5, "The trunks, limbs and twigs turned round the colour wheel."],
		["wood_saturation", 1.0, 0.0, 2.0, "How strong the wood's colours are (x their own)."],
		["wood_brightness", 1.0, 0.2, 2.0, "How bright the wood is (x its own)."],
		["wood_red", 1.0, 0.0, 2.0, "The wood's red (x its own)."],
		["wood_green", 1.0, 0.0, 2.0, "The wood's green (x its own)."],
		["wood_blue", 1.0, 0.0, 2.0, "The wood's blue (x its own)."],
	]],
	["Light", [
		["contrast", 1.0, 0.3, 2.5, "Darks darker and lights lighter (over 1), or all towards the middle."],
		["gamma", 1.0, 0.4, 2.5, "The middle tones lifted (over 1) or sunk."],
		["ground_shade", 0.0, 0.0, 1.0, "Each tree darker towards its foot: the shade under its crown."],
		["top_light", 0.0, 0.0, 1.0, "Each tree lighter towards its top: the sky's light on it."],
		["sun_side", 0.0, -1.0, 1.0, "One side of each view lighter, the other darker: a low sun."],
		["rim_light", 0.0, 0.0, 1.0, "Each tree's outline lit brighter: light caught at its edges."],
	]],
	["Normals", [
		["normal_strength", 1.0, 0.0, 2.0, "How strongly the normals turn the light (0: flat to the view)."],
		["normal_up", 0.0, -1.0, 1.0, "The normals tipped up (lit from above) or down."],
		["normal_noise", 0.0, 0.0, 0.6, "The normals roughened: a leafier, more broken light."],
		["normal_flip", 0, ["no", "across"], "The normals mirrored across: the light from the other side."],
		["normal_round", 0.0, 0.0, 1.0, "The normals rounded like a ball's: a softer, fuller crown."],
		["normal_smooth", 0, 0, 3, "The normals blurred this many times: a smoother light."],
	]],
	["Coverage", [
		["grow", 0, 0, 3, "Each tree's outline grown out by this many pixels: fuller trees."],
		["shrink", 0, 0, 3, "Each tree's outline worn in by this many pixels: sparser trees."],
		["holes", 0.0, 0.0, 0.5, "Pixels left out of the crowns at random: gaps the sky shows through."],
		["edge_bleed", 0, ["bled (its own)", "hard"], "Its colours bled past the outlines (no dark fringe far off) - or hard edges."],
		["soften", 0, 0, 3, "The colours blurred this many times."],
		["outline", 0.0, 0.0, 1.0, "Each tree's outline darkened."],
	]],
	["Detail", [
		["grain", 0.0, 0.0, 0.3, "Fine grain over the colours."],
		["speckle", 0.0, 0.0, 1.0, "Bright flecks among the leaves: light through the crown."],
		["posterize", 0, 0, 16, "Flat steps of colour instead of smooth ones (how many; 0 smooth)."],
		["sharpen", 0.0, 0.0, 2.0, "The colours' detail sharpened."],
		["dither", 0.0, 0.0, 1.0, "Tones broken into a fine checker."],
		["mipmaps", 0, ["made (its own)", "none"], "The smaller copies for far off made - or left out (sharper, shimmering)."],
	]],
]


## `v`'s properties that aren't at their defaults ({} - none: the atlases as baked).
static func moved(v: Dictionary) -> Dictionary:
	var out := {}
	for c: Array in PROPS:
		for d: Array in c[1]:
			if v.has(d[0]) and v[d[0]] != d[1]:
				out[d[0]] = v[d[0]]
	return out


static func val(m: Dictionary, k: String) -> Variant:
	if m.has(k):
		return m[k]
	for c: Array in PROPS:
		for d: Array in c[1]:
			if d[0] == k:
				return d[1]
	return null


## (Worker) `flora`'s atlases (FloraLods.bake), worked on by the properties (`params`).
static func bake(flora: Array, params := {}) -> Dictionary:
	var atlas: Dictionary = FloraLods.bake(flora)
	var m := moved(params)
	if m.is_empty() or not atlas.get("image") is Image:
		return atlas
	var img: Image = (atlas["image"] as Image).duplicate()
	var nimg: Image = (atlas["normals"] as Image).duplicate()
	img.clear_mipmaps()
	nimg.clear_mipmaps()
	_work(img, nimg, m)
	if int(val(m, "edge_bleed")) == 0:
		img.fix_alpha_edges()
		nimg.fix_alpha_edges()
	if int(val(m, "mipmaps")) == 0:
		img.generate_mipmaps()
		nimg.generate_mipmaps()
	atlas["image"] = img
	atlas["normals"] = nimg
	return atlas


static func _work(img: Image, nimg: Image, m: Dictionary) -> void:
	var f := {}   # (every property's value as a number: looked up per pixel)
	for c: Array in PROPS:
		for d: Array in c[1]:
			f[d[0]] = float(val(m, str(d[0])))
	var W := img.get_width()
	var H := img.get_height()
	var cell := FloraLods.CELL
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	# (the outline grown or worn: coverage by its neighbours')
	for i in int(val(m, "grow")):
		_spread(img, nimg, true)
	for i in int(val(m, "shrink")):
		_spread(img, nimg, false)
	for i in int(val(m, "soften")):
		_blur(img)
	for i in int(val(m, "normal_smooth")):
		_blur(nimg)
	var src := img.duplicate() as Image
	var k_sharp: float = f["sharpen"]
	for y in H:
		var cy := float(y % cell) / cell   # (0 the cell's top, 1 its foot)
		for x in W:
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var n := nimg.get_pixel(x, y)
			var crown := n.a > 0.75
			if f["holes"] > 0.0 and crown and rng.randf() < f["holes"]:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
				continue
			var pre := "crown_" if crown else "wood_"
			c = Color.from_hsv(fposmod(c.h + f[pre + "hue"], 1.0), clampf(c.s * f[pre + "saturation"], 0.0, 1.0), clampf(c.v * f[pre + "brightness"], 0.0, 1.0), c.a)
			c = Color(c.r * f[pre + "red"], c.g * f[pre + "green"], c.b * f[pre + "blue"], c.a)
			var lit: float = 1.0 - f["ground_shade"] * cy + f["top_light"] * (1.0 - cy) * 0.6
			lit += f["sun_side"] * (float(x % cell) / cell - 0.5)
			var edge := false
			if f["rim_light"] > 0.0 or f["outline"] > 0.0:
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q := Vector2i(x, y) + o
					if q.x < 0 or q.y < 0 or q.x >= W or q.y >= H or src.get_pixel(q.x, q.y).a < 0.5:
						edge = true
			if edge:
				lit += f["rim_light"] * 0.5 - f["outline"] * 0.6
			if crown and f["speckle"] > 0.0 and rng.randf() < f["speckle"] * 0.15:
				lit += 0.5
			c = Color(c.r * lit, c.g * lit, c.b * lit, c.a)
			if k_sharp > 0.0 and x > 0 and y > 0 and x < W - 1 and y < H - 1:
				var avg := (src.get_pixel(x - 1, y) + src.get_pixel(x + 1, y) + src.get_pixel(x, y - 1) + src.get_pixel(x, y + 1)) * 0.25
				c = Color(c.r + (src.get_pixel(x, y).r - avg.r) * k_sharp, c.g + (src.get_pixel(x, y).g - avg.g) * k_sharp, c.b + (src.get_pixel(x, y).b - avg.b) * k_sharp, c.a)
			var rgb := Vector3(c.r, c.g, c.b)
			rgb = (rgb - Vector3.ONE * 0.5) * f["contrast"] + Vector3.ONE * 0.5
			rgb = Vector3(pow(clampf(rgb.x, 0, 1), 1.0 / f["gamma"]), pow(clampf(rgb.y, 0, 1), 1.0 / f["gamma"]), pow(clampf(rgb.z, 0, 1), 1.0 / f["gamma"]))
			if f["grain"] > 0.0:
				rgb += Vector3.ONE * rng.randf_range(-1.0, 1.0) * f["grain"]
			if f["dither"] > 0.0:
				rgb *= 1.0 + f["dither"] * 0.15 * (1.0 if (x + y) % 2 == 0 else -1.0)
			if int(val(m, "posterize")) > 1:
				var L := float(int(val(m, "posterize")) - 1)
				rgb = (rgb * L).round() / L
			img.set_pixel(x, y, Color(clampf(rgb.x, 0, 1), clampf(rgb.y, 0, 1), clampf(rgb.z, 0, 1), c.a))
			# (its normal: flattened towards the view or not, tipped, roughened, mirrored, rounded)
			var nv := Vector3(n.r, n.g, n.b) * 2.0 - Vector3.ONE
			var view := (x / cell) % FloraLods.COLS
			var ang := view * TAU / FloraLods.VIEWS
			var toward := Vector3.UP if view >= FloraLods.VIEWS else Vector3(sin(ang), 0.0, cos(ang))
			nv = toward.lerp(nv, f["normal_strength"])
			nv.y += f["normal_up"]
			if f["normal_noise"] > 0.0:
				nv += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * f["normal_noise"]
			if int(val(m, "normal_flip")) == 1:
				var across := Vector3(cos(ang), 0.0, -sin(ang))
				nv -= across * 2.0 * nv.dot(across)
			if f["normal_round"] > 0.0 and view < FloraLods.VIEWS:
				var across := Vector3(cos(ang), 0.0, -sin(ang))
				var ball := (toward + across * (float(x % cell) / cell - 0.5) * 2.0 + Vector3.UP * (0.5 - cy) * 2.0).normalized()
				nv = nv.lerp(ball, f["normal_round"])
			nv = nv.normalized()
			nimg.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5, n.a))


## Coverage grown (`out`) or worn by a pixel: an empty pixel by a covered one takes its colour and normal - or a
## covered one by an empty one is cleared.
static func _spread(img: Image, nimg: Image, out: bool) -> void:
	var src := img.duplicate() as Image
	var nsrc := nimg.duplicate() as Image
	var W := img.get_width()
	var H := img.get_height()
	for y in H:
		for x in W:
			var a := src.get_pixel(x, y).a >= 0.5
			if a == out:
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x < 0 or q.y < 0 or q.x >= W or q.y >= H:
					continue
				var b := src.get_pixel(q.x, q.y)
				if (b.a >= 0.5) == out:
					if out:
						img.set_pixel(x, y, b)
						nimg.set_pixel(x, y, nsrc.get_pixel(q.x, q.y))
					else:
						var c := src.get_pixel(x, y)
						img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
					break


## A picture blurred once (its covered pixels by their covered neighbours: the outline kept).
static func _blur(img: Image) -> void:
	var src := img.duplicate() as Image
	var W := img.get_width()
	var H := img.get_height()
	for y in H:
		for x in W:
			var c := src.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var sum := Color(c.r, c.g, c.b, 1.0)
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < W and q.y < H:
					var b := src.get_pixel(q.x, q.y)
					if b.a >= 0.5:
						sum += Color(b.r, b.g, b.b, 1.0)
			img.set_pixel(x, y, Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a, c.a))
