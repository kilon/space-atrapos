extends RefCounted
## What a world's weather does between its rains and storms (PlanetWeather.at's answer, added to): mist lying in low,
## damp, still places while the sun is low; the gust front that runs out ahead of a rain; hail in a storm's heart; the
## rainbow with rain before you and the sun behind. As the cells: a pure function of the world, the place and the clock.

const MIST_TOP := 45.0          # m over the sea (or the lowest ground): where mist no longer lies
const BOW_M := 900.0            # m away from the sun: where the rain that makes your rainbow falls


## `now` (PlanetWeather.at's) with "mist", "hail", "bow", "front", "gust" (each 0..1), its wind raised by the gusts.
static func add(w: PlanetWeather, d: Vector3, t: float, sun: Vector3, now: Dictionary) -> Dictionary:
	for k in ["mist", "hail", "bow", "front", "gust"]:
		now[k] = 0.0
	if not w.air:
		return now
	var e := d.dot(sun)
	var precip := float(now["precip"])
	var storm := float(now["storm"])
	# the front: strongest just outside a growing cell's rain
	var front := 0.0
	for i in w.cells.size():
		if i == w.cyc_i:
			continue
		var s := w.cell(i, t)
		var r := float(s[1])
		if r <= 0.0 or float(s[2]) < 0.3:
			continue
		var x := acos(clampf(d.dot(s[0]), -1.0, 1.0)) / r
		front = maxf(front, smoothstep(1.15, 0.95, x) * smoothstep(0.55, 0.75, x) * smoothstep(0.3, 0.7, float(s[2])) * (1.0 if w.cells[i]["storm"] else 0.55))
	now["front"] = front
	# gusts: quick swells on the wind there is
	var ph := float(w.seed % 613) * 0.61
	var g := 0.5 + 0.5 * sin(t * 0.55 + ph + 1.7 * sin(t * 0.21 + d.x * 9.0))
	g *= 0.5 + 0.5 * sin(t * 0.13 + ph * 2.0 + d.z * 5.0)
	var gust := g * clampf(front * 0.8 + storm * 0.7 + precip * 0.3 + float(now["air_wind"]) * 0.35, 0.0, 1.0)
	now["gust"] = gust
	now["air_wind"] = clampf(float(now["air_wind"]) + front * 0.22 + gust * 0.3, 0.0, 1.0)
	# mist: still, damp, low, the sun low
	if w.kind != "ash":
		var h := maxf(w.shape.height(d), 0.0) if w.shape else 0.0
		var low_sun := smoothstep(-0.45, -0.1, e) * smoothstep(0.38, 0.12, e)
		var damp := maxf(float(now["wet"]), 0.55 + 0.45 * sin(t * 0.00053 + ph + d.y * 3.0))   # (some mornings, not all)
		var still := smoothstep(0.42, 0.12, float(now["air_wind"]))
		now["mist"] = clampf(low_sun * smoothstep(0.35, 0.8, damp) * still * smoothstep(MIST_TOP, 6.0, h) * (1.0 - smoothstep(0.05, 0.3, precip)), 0.0, 1.0)
	# hail: a minute at a time in a storm's heart
	if str(now["falls"]) == "rain" and storm > 0.6:
		now["hail"] = smoothstep(0.6, 0.85, storm) * smoothstep(0.35, 0.7, sin(t * 0.045 + ph * 3.0))
	# the rainbow: the sun up but under 42 degrees, not hidden, rain away from it
	if w.kind == "rain" and e > 0.03 and e < 0.66 and float(now["cover"]) < 0.9:
		var away := (d * e - sun)
		if away.length() > 0.05:
			var there := (d * w.radius + away.normalized() * BOW_M).normalized()
			var rain := 0.0
			for i in w.cells.size():
				if i != w.cyc_i:
					var s := w.cell(i, t)
					if float(s[1]) > 0.0:
						rain = maxf(rain, PlanetWeather._reach(there, s[0], s[1]) * smoothstep(0.25, 0.6, float(s[2])))
			now["bow"] = smoothstep(0.08, 0.35, rain) * smoothstep(0.9, 0.55, float(now["cover"])) * smoothstep(0.03, 0.12, e) * smoothstep(0.66, 0.5, e)
	return now
