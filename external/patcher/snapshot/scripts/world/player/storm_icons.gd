class_name StormIcons
extends RefCounted
## The great storms in the HUD's weather readout (CosmosHud._draw_weather): their
## names and their icons - a twister's funnel (each kind's own name), a cyclone's
## spiral, its eye, a solar flare's warning and the solar storm.

const NAMES := {"twister": "Twister", "waterspout": "Waterspout", "fire whirl": "Fire whirl", "snow devil": "Snow devil", "dust devil": "Dust devil"}
const STATES := ["twister", "cyclone", "cyclone eye", "flare warning", "solar storm", "solar shadow"]


## The readout's words for the weather `w` (PlanetWeather.at) - "": not a great storm's.
static func label(w: Dictionary) -> String:
	match str(w.get("state", "")):
		"twister":
			var tw: Dictionary = w.get("twister", {})
			return "%s %s" % [NAMES.get(str(tw.get("kind", "twister")), "Twister"), CosmosHud._dist(float(tw.get("dist", 0.0)))]
		"cyclone":
			return "Cyclone - wind %d km/h" % roundi(float(w.get("wind", 0.0)) * WeatherStorms.CYCLONE_WIND * 3.6)
		"cyclone eye":
			return "Eye of the cyclone"
		"flare warning":
			return "Solar flare - storm in %d s" % roundi(float((w.get("flare", {}) as Dictionary).get("eta", 0.0)))
		"solar storm":
			return "Solar storm"
		"solar shadow":
			return "Solar storm - in the world's shadow"
	return ""


## The radioactivity's words: µSv/h, mSv/h from a thousand.
static func rad_text(rad: float) -> String:
	if rad >= 1000.0:
		return "%.1f mSv/h" % (rad / 1000.0)
	return ("%.2f µSv/h" if rad < 10.0 else "%.0f µSv/h") % rad


## Its icon at `c`, `s` across, drawn on `ci` - false: not a great storm's state (the weather's own icon then).
static func draw(ci: CanvasItem, c: Vector2, s: float, st: String) -> bool:
	if not st in STATES:
		return false
	var grey := Color(0.66, 0.7, 0.76)
	var warn := Color(1.0, 0.72, 0.3)
	match st:
		"twister":   # (a funnel: bars narrowing down, off the straight)
			for i in 5:
				var w := s * lerpf(0.42, 0.07, i / 4.0)
				var y := c.y - s * 0.36 + i * s * 0.18
				var x := c.x + sin(i * 1.1) * s * 0.06
				ci.draw_line(Vector2(x - w, y), Vector2(x + w, y), grey, maxf(2.0, s * 0.09))
		"cyclone", "cyclone eye":   # (two arms winding in to an eye)
			for arm in 2:
				var pts := PackedVector2Array()
				for i in 15:
					var a := arm * PI + i * 0.3
					pts.append(c + Vector2.from_angle(a) * s * (0.1 + 0.027 * i))
				ci.draw_polyline(pts, grey if st == "cyclone" else Color(0.86, 0.9, 0.95), 2.5)
			ci.draw_circle(c, s * 0.07, warn if st == "cyclone" else Color(1.0, 0.82, 0.35))
		_:   # (the star flaring: its disc, rays of unequal length, a tongue thrown off it)
			var col := warn if st == "flare warning" else (Color(1.0, 0.4, 0.28) if st == "solar storm" else grey)
			ci.draw_circle(c + Vector2(-s * 0.1, s * 0.08), s * 0.2, col)
			for i in 7:
				var d := Vector2.from_angle(-PI * 0.95 + i * PI * 0.22)
				var len := s * (0.16 if i % 2 == 0 else 0.26)
				ci.draw_line(c + Vector2(-s * 0.1, s * 0.08) + d * s * 0.26, c + Vector2(-s * 0.1, s * 0.08) + d * (s * 0.26 + len), col, 2.0)
			ci.draw_arc(c + Vector2(s * 0.2, -s * 0.16), s * 0.2, -PI * 0.1, PI * 0.9, 10, col, 2.0)
	return true
