extends RefCounted
## What the rain lands on round you, as a little map of heights for the splashes' shaders (rain_floor.gdshaderinc): SIZE x
## SIZE cells of a metre in the particles' own frame (`an`, standing on the world), each the top of what's there from above -
## the ground, a quay, a canal's or a river's water, a roof. A cell costs ~45 us to look at: BUDGET a frame, the nearest
## first, a few old ones looked at again (a boat gone by); moved on, the map wraps round and only the new edge is asked.
## (Not Godot's particle collision height field: it's drawn again whenever it moves - here every frame, the world turning.)
## No class_name: loaded by path; its state in the fx's metas "rain_floor_<kind>" (live code).

const SIZE := 32
const BUDGET := 12
const AGAIN := 2
const ABOVE := 25.0             # m over the ground it's looked down from
const NONE := -10000.0


## The map kept up round `la` (planet-local), in the frame `an` of the particles `key`; its texture.
static func tick(fx: Node3D, key: String, w: Node3D, pl: Node3D, an: Transform3D, la: Vector3) -> ImageTexture:
	var st: Dictionary = fx.get_meta("rain_floor_" + key, {})
	if st.is_empty() or st["an"] != an or st["pl"] != pl.get_instance_id():
		var hs := PackedFloat32Array()
		hs.resize(SIZE * SIZE)
		hs.fill(NONE)
		st = {"an": an, "pl": pl.get_instance_id(), "h": hs, "at": Vector2i(1 << 20, 0), "todo": [], "again": 0, "cell": [],
			"tex": st.get("tex", null)}
		st["cell"].resize(SIZE * SIZE)
		fx.set_meta("rain_floor_" + key, st)
	var inv := an.affine_inverse()
	var o := inv * la
	var at := Vector2i(floori(o.x), floori(o.z))
	var cells: Array = st["cell"]
	var hs: PackedFloat32Array = st["h"]
	var dirty := false
	if at != st["at"]:   # (moved on a cell: what's new to look at, the nearest last - taken from the end)
		st["at"] = at
		var news := []
		for x in range(at.x - SIZE / 2, at.x + SIZE / 2):
			for z in range(at.y - SIZE / 2, at.y + SIZE / 2):
				var i := posmod(z, SIZE) * SIZE + posmod(x, SIZE)
				var c := Vector2i(x, z)
				if cells[i] != c or hs[i] <= NONE:
					cells[i] = c
					hs[i] = NONE
					news.append(c)
					dirty = true
		news.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - at).length_squared() > (b - at).length_squared())
		st["todo"] = news
	var todo: Array = st["todo"]
	for n in BUDGET:
		var c: Vector2i
		if not todo.is_empty():
			c = todo.pop_back()
		elif n < AGAIN:
			st["again"] = (int(st["again"]) + 1) % (SIZE * SIZE)
			c = cells[st["again"]]
		else:
			break
		var i := posmod(c.y, SIZE) * SIZE + posmod(c.x, SIZE)
		var d := (an * Vector3(c.x + 0.5, o.y, c.y + 0.5)).normalized()
		var y: float = (inv * (d * (pl.radius + top(w, pl, d)))).y
		if absf(hs[i] - y) > 0.005:
			hs[i] = y
			dirty = true
	st["h"] = hs
	if dirty or st["tex"] == null:
		var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, hs.to_byte_array())
		if st["tex"] == null:
			st["tex"] = ImageTexture.create_from_image(img)
		else:
			(st["tex"] as ImageTexture).update(img)
	return st["tex"]


## The top of what's at `d` (planet-local, unit) seen from above: m over the world's radius.
static func top(w: Node3D, pl: Node3D, d: Vector3) -> float:
	var g: float = pl.shape.height(d)
	var q: Vector3 = d * (pl.radius + g + ABOVE)
	var h: float = maxf(g, w.floor_at(q)) if not pl.shape.carved_near(d * (pl.radius + g)) else w.floor_at(q)
	var wl: float = pl.shape.water_level(d)
	if wl > g:   # (the sea, a lake, a river: its surface - floor_at's is where you'd float in it)
		h = maxf(h, wl)
	for t in w.cosmos._towns.get(pl, []):   # (a town's canal: its water, over the bed)
		if t == null or not t.built or t.wet.is_empty():
			continue
		var l: Vector3 = t.to_local(pl.to_global(q))
		if absf(l.x) < t.site["r"] and absf(l.z) < t.site["r"] and t.in_canal(l):
			h = maxf(h, pl.to_local(t.to_global(Vector3(l.x, TownPlaces.WATER_Y, l.z))).length() - pl.radius)
	return h
