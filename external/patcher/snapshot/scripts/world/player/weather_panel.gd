extends Control
## The weather panel (top right, over the tutorial's, on a world in its air), after the user's reference picture
## (external/refs/hud/weather.png, 2026-12-24; its planet window taken out, the user): four low
## cells, two by two - its atmosphere (pressure, gases, whether it can be breathed: planet_air.gd), the weather (its picture and
## words, the wind and where it's from, the temperature), the radioactivity (its bar, how safe), the day's cycle
## (sunrise and sunset by the place's own 24 h clock, the time now on its ring). The frame: hud_frames.gd. Looked at a few
## times a second, drawn again only when something in it changed. A child "WeatherPanel" of the HUD, made when missing
## (CosmosHud._draw_weather -> ensure). No class_name: loaded by path (live code).

const FRAMES := preload("res://scripts/ui/hud_frames.gd")
const AIR := preload("res://scripts/sim/planet_air.gd")
const PIC := Rect2(20, 0, 1402, 449)       # (the panel's place in the frame's coordinates - hud_frames.gd's)
const W := 540.0                            # (as wide as the health panel over it)
const H := 173.0
const LOOK := 4
const HZ := 4.0
const NARROW := 0.78           # (how wide its letters are drawn: as the picture's)
const GREEN := Color(0.42, 0.95, 0.2)
const RED := Color(1.0, 0.35, 0.25)
const AMBER := Color(1.0, 0.78, 0.3)
const VALUE := Color(1.0, 0.87, 0.66)


## How far down the top right is taken by it (0: not shown): what stands there goes under it (the tutorial's panel, the
## frame counter, the docking pad's scope).
static func low(n: Node) -> float:
	var q := n.get_tree().get_first_node_in_group("weather_panel") as Control if n.is_inside_tree() else null
	return q.get_global_rect().end.y if q and q.is_visible_in_tree() else 0.0


static func ensure(hud: Control) -> Control:
	var p := hud.get_node_or_null("WeatherPanel") as Control
	if p == null:
		p = Control.new()
		p.set_script(load("res://scripts/world/player/weather_panel.gd"))
		p.name = "WeatherPanel"
		p.add_to_group("weather_panel")
		p.visible = false
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child.call_deferred(p)
	return p


func _process(delta: float) -> void:
	if not is_in_group("weather_panel"):
		add_to_group("weather_panel")
	var t := float(get_meta("t", 0.0)) - delta
	if t > 0.0:
		set_meta("t", t)
		return
	set_meta("t", 1.0 / HZ)
	refresh()


func refresh() -> void:
	var hud: Control = get_parent()
	var cosmos: Node = hud.get("cosmos")
	var fx = cosmos.get("weather_fx") if cosmos else null
	var on: bool = fx != null and not (fx.now as Dictionary).is_empty() and not cosmos.docked and fx.planet != null and bool(hud.get_meta("want_weather", true))
	if visible != on:
		visible = on
	if not on:
		return
	if int(get_meta("look", 0)) != LOOK:
		_build()
	var g: Control = cosmos.hud2d.gauge if cosmos.get("hud2d") else null
	var k := clampf(g.size.x / 540.0, 0.5, 2.0) if g else 1.0
	size = Vector2(W, H) * k
	# (level with the health panel, as far from its own edge as that is from its)
	position = Vector2(hud.size.x - size.x - (g.global_position.x if g else 12.0), g.global_position.y if g else 16.0)
	var frame := get_node("Frame") as TextureRect
	var s := size.x / PIC.size.x
	frame.position = (FRAMES.WEATHER.position - PIC.position) * s
	frame.size = FRAMES.WEATHER.size * s
	var st := _read(hud, fx)
	if st != get_meta("st", {}):
		set_meta("st", st)
		queue_redraw()


func _build() -> void:
	set_meta("look", LOOK)
	var f := get_node_or_null("Frame") as TextureRect
	if f == null:
		f = TextureRect.new()
		f.name = "Frame"
		f.show_behind_parent = true
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(f)
	f.texture = FRAMES.texture(self, "weather", LOOK)
	f.material = FRAMES.material()
	queue_redraw()


## All that's shown, rounded as it's shown.
func _read(hud: Control, fx: Object) -> Dictionary:
	var w: Dictionary = fx.now
	var pl: CosmosPlanet = fx.planet
	var out := {}
	var alt := float(w.get("alt", 0.0))
	out["gases"] = [["O", 2], ["N", 2], ["CO", 2]]
	if pl.shape != null and pl.shape.kind == "gas":   # (a gas giant's: hydrogen, helium, methane, by the depth)
		var g: Dictionary = AIR.of_giant(pl.rec, -alt, pl.radius)
		out["atm"] = ("%.2f" if g["atm"] < 10.0 else "%.0f") % g["atm"]
		out["gases"] = [["H", 2], ["He", 0], ["CH", 4]]
		out["gas"] = ["%.1f%%" % g["h2"], "%.1f%%" % g["he"], "%.1f%%" % g["ch4"]]
		out["air"] = g["word"]
	elif pl.weather == null or not pl.weather.air:   # (a world without air)
		out["atm"] = "0.00"
		out["gas"] = ["-", "-", "-"]
		out["air"] = "NO AIR"
	else:
		var air: Dictionary = AIR.of(pl.rec, alt, pl.radius)
		out["atm"] = "%.2f" % air["atm"]
		out["gas"] = ["%.1f%%" % air["o2"], "%.1f%%" % air["n2"], "%.1f%%" % air["co2"]]
		out["air"] = air["word"]
	var st := str(w.get("state", "clear"))
	out["state"] = st
	out["words"] = words(w).to_upper()
	out["storm"] = StormIcons.label(w) != "" and st != "cyclone eye" and st != "solar shadow"
	out["temp"] = roundi(float(w.get("temp", 15.0)))
	var wk := float(w.get("air_wind", 0.0))
	out["wind"] = roundi(wk * PlanetWeather.AIR_GALE * 3.6)
	out["gale"] = wk > 0.7
	if st == "cyclone":
		out["wind"] = roundi(float(w.get("wind", 0.0)) * WeatherStorms.CYCLONE_WIND * 3.6)
		out["gale"] = true
	out["from"] = ""
	var cam: Camera3D = hud.get("cam")
	if int(out["wind"]) >= 2 and cam:
		var brg: float = CosmosHud.bearing(hud.compass_frame(cam.global_position), pl.dir_world(w.get("air_dir", Vector3.ZERO) as Vector3))
		if brg >= 0.0:
			out["from"] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][int(round(fposmod(brg + 180.0, 360.0) / 45.0)) % 8]
	out["more"] = more(w, str(out["from"]))
	var rad := float(w.get("rad", 0.1))
	out["rad"] = StormIcons.rad_text(rad).split(" ")
	out["rad_n"] = rad_bars(rad)
	out["rad_w"] = "DANGER" if rad > 50.0 else ("ELEVATED" if rad > 5.0 else "SAFE")
	out.merge(_cycle(hud, pl))
	return out


## The weather in words.
static func words(w: Dictionary) -> String:
	var st := str(w.get("state", "clear"))
	match st:
		"twister":
			return str(StormIcons.NAMES.get(str((w.get("twister", {}) as Dictionary).get("kind", "twister")), "Twister"))
		"cyclone":
			return "Cyclone"
		"cyclone eye":
			return "Cyclone eye"
		"flare warning":
			return "Solar flare"
		"solar storm", "solar shadow":
			return "Solar storm"
	if st == "storm" and float(w.get("hail", 0.0)) > 0.4:
		return "Hail"
	if float(w.get("mist", 0.0)) > 0.35 and (st == "clear" or st == "cloudy"):
		return "Mist"
	if st == "rain" and float(w.get("precip", 0.5)) < 0.35:
		return "Light rain"
	return {"clear": "Clear", "cloudy": "Cloudy", "rain": "Rain", "storm": "Storm", "snow": "Snow",
		"blizzard": "Blizzard", "ash": "Ash fall", "ash storm": "Ash storm"}.get(st, st.capitalize())


## The small line under them: how far a twister is, how soon a flare's storm comes; else where the wind's from.
static func more(w: Dictionary, from: String) -> String:
	match str(w.get("state", "clear")):
		"twister":
			return CosmosHud._dist(float((w.get("twister", {}) as Dictionary).get("dist", 0.0))) + " away"
		"flare warning":
			return "storm in %d s" % roundi(float((w.get("flare", {}) as Dictionary).get("eta", 0.0)))
		"solar shadow":
			return "in the shadow"
	return "wind " + from if from != "" else ""


## How many of the bar's nine are lit at `rad` µSv/h (each a bit over three times the one before: 5 at "elevated",
## 7 at "danger", all of them at a mSv/h and more).
static func rad_bars(rad: float) -> int:
	return clampi(ceili((log(maxf(rad, 0.001)) / log(10.0) + 2.0) * 1.8), 1, 9)


## The place's own clock: 24 h a turn of its world, 12:00 when the sun stands highest.
func _cycle(hud: Control, pl: CosmosPlanet) -> Dictionary:
	var out := {"hour": -1.0, "now": "--:--", "rise": "--:--", "set": "--:--", "day": true, "arc": []}
	var cosmos: Node = hud.get("cosmos")
	var at: Node3D = cosmos.focus() if cosmos.has_method("focus") else hud.get("cam")
	var place: Dictionary = Cosmos.planet_places(cosmos.system_id, Galaxy.time)
	var id := str(pl.rec.get("id", pl.name))
	if at == null or not place.has(id):
		return out
	var u := pl.to_local(at.global_position).normalized()
	var turn: float = pl.day_len * Settings.day_length
	var sun := pl.sun_local_at(Galaxy.time, place[id])
	out["day"] = u.dot(sun) > 0.0
	var way := 1.0
	if turn > 0.0:   # (the way the sun goes round it)
		var later := pl.sun_local_at(Galaxy.time + turn * 0.01, place[id])
		way = -signf(wrapf(atan2(later.x, later.z) - atan2(sun.x, sun.z), -PI, PI))
	var h := fposmod(12.0 + way * wrapf(atan2(u.x, u.z) - atan2(sun.x, sun.z), -PI, PI) / TAU * 24.0, 24.0)
	out["hour"] = snappedf(h, 0.05)
	out["now"] = clock(h)
	if turn > 0.0:
		var t: Array = hud.sun_times(pl)
		var r := fposmod(h + float(t[0]) / turn * 24.0, 24.0) if is_finite(t[0]) else -1.0
		var s := fposmod(h + float(t[1]) / turn * 24.0, 24.0) if is_finite(t[1]) else -1.0
		out["rise"] = clock(r)
		out["set"] = clock(s)
		if r >= 0.0 and s >= 0.0:
			out["arc"] = [snappedf(r, 0.05), snappedf(s, 0.05)]
	return out


static func clock(h: float) -> String:
	if h < 0.0:
		return "--:--"
	var m := int(h * 60.0) % 1440
	return "%02d:%02d" % [m / 60, m % 60]


# --- Drawing (in the panel's own points, W x H: `p` scales them) ------------------------------------

func p(x: float, y: float) -> Vector2:
	return Vector2(x, y) * size.x / W


## A text with its baseline's left end at `at` (`side` 1: its right end, 0: its middle); how wide it came out.
func _t(at: Vector2, s: String, fs: int, col: Color, side := -1, heavy := false, narrow := NARROW) -> float:
	return FRAMES.text(self, at, s, fs, col, side, heavy, narrow)


## A cell's icon's place and its title (`x`, `y`: the cell's corner) - gives the icon's middle.
func _title(x: float, y: float, s: String) -> Vector2:
	var w := _t(p(x + 34, y + 17), s, 16, FRAMES.AMBER, -1, true)
	draw_line(p(x + 34, y + 21), p(x + 34, y + 21) + Vector2(w, 0), Color(FRAMES.DEEP, 0.9), 1.0)
	return p(x + 20, y + 14)


func _draw() -> void:
	var st: Dictionary = get_meta("st", {})
	if st.is_empty():
		return
	var k := size.x / W
	# The atmosphere.
	_wind(_title(13, 23, "ATMOSPHERE"), 19.0 * k, FRAMES.AMBER)
	var aw := _t(p(25, 65), str(st["atm"]), 20, VALUE, -1, true)
	_t(p(25, 65) + Vector2(aw + 3, 0), "atm", 14, VALUE)
	var ac := {"BREATHABLE": GREEN, "TOXIC": RED, "NO AIR": RED}.get(st["air"], AMBER) as Color
	_leaf(p(34, 76), 11.0 * k, ac)
	_t(p(46, 82), st["air"], 15, ac, -1, true)
	draw_line(p(166, 32), p(166, 78), Color(VALUE, 0.45), 1.0)
	for i in 3:
		var y := 42.0 + i * 18.0
		var g: Array = st["gases"][i]
		var gw := _t(p(178, y), g[0], 14, FRAMES.AMBER)
		_small(int(g[1]), p(178, y) + Vector2(gw + 1.0, 2.0), FRAMES.AMBER)
		_t(p(258, y), st["gas"][i], 14, VALUE, 1)
	# The weather.
	_cloud(_title(274, 23, "WEATHER"), 19.0 * k, FRAMES.AMBER)
	_sky(p(412, 52), 1.0 * k, str(st["state"]), st["day"], st["words"] == "MIST")
	var wcol := AMBER if st["storm"] else Color(0.96, 0.95, 0.92)
	var room := 80.0 * k
	var lines := _wrap(str(st["words"]), room, 15)
	var sub := str(st["more"])
	var y0 := p(0, 60).y - (lines.size() - 1 + (1 if sub != "" else 0)) * 8.0
	for i in lines.size():
		var full := NeonTheme.heavy_font().get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_t(Vector2(p(438, 0).x, y0 + i * 16.0), lines[i], 15, wcol, -1, true, minf(NARROW, room / maxf(full, 1.0)))
	if sub != "":
		_t(Vector2(p(438, 0).x, y0 + lines.size() * 16.0), sub, 14, NeonTheme.TEXT_DIM, -1, false, 0.7)
	_wind(p(292, 57), 14.0 * k, FRAMES.AMBER)
	_t(p(305, 62), "%d km/h" % st["wind"] if int(st["wind"]) >= 2 else "calm", 14, AMBER if st["gale"] else VALUE)
	var temp := int(st["temp"])
	var tc := Color(0.55, 0.8, 1.0) if temp < 0 else (AMBER if temp > 38 else VALUE)
	HudIcons.thermo(self, p(291, 75), 16.0 * k, FRAMES.AMBER, clampf((temp + 40.0) / 100.0, 0.05, 1.0))
	_t(p(305, 80), "%d °C" % temp, 14, tc)
	# The radioactivity.
	var rc := {"SAFE": GREEN, "DANGER": RED}.get(st["rad_w"], AMBER) as Color
	var ri := _title(13, 92, "RADIATION")
	draw_arc(ri, 9.0 * k, 0, TAU, 32, FRAMES.AMBER, 1.5, true)
	HudIcons.trefoil(self, ri, 7.4 * k, FRAMES.AMBER)
	var uw := _t(p(222, 110), st["rad"][1], 14, VALUE, 1)
	_t(p(222, 110) - Vector2(uw + 4.0, 0), st["rad"][0], 18, VALUE, 1, true)
	_pill(Rect2(p(24, 119), p(198, 12)), Color(VALUE, 0.9))
	for i in 9:
		var c := GREEN.lerp(Color(1.0, 0.85, 0.05), i / 3.5) if i < 4 else Color(1.0, 0.85, 0.05).lerp(Color(1.0, 0.2, 0.1), (i - 3) / 5.0)
		draw_rect(Rect2(p(29.0 + i * 21.0, 121.5), p(19.0, 7.0)), c if i < int(st["rad_n"]) else Color(0.3, 0.25, 0.22, 0.45))
	shield(self, p(38, 144), 13.0 * k, rc, true)
	_t(p(50, 150), st["rad_w"], 16, rc, -1, true)
	# The day.
	_clock(_title(238, 92, "CYCLE"), 7.0 * k, FRAMES.AMBER)
	for i in 2:
		var y := 131.0 + i * 19.0
		HudIcons.horizon(self, p(258, y - 5), 15.0 * k, i == 0, FRAMES.AMBER)
		_t(p(272, y), "SUNRISE" if i == 0 else "SUNSET", 14, Color(0.96, 0.93, 0.88), -1, false, 0.68)
		_t(p(366, y), st["rise"] if i == 0 else st["set"], 15, VALUE, 1, true)
	draw_line(p(384, 102), p(384, 147), Color(VALUE, 0.45), 1.0)
	_t(p(422, 118), "DAY" if st["day"] else "NIGHT", 15, VALUE, 0)
	_t(p(422, 139), st["now"], 20, VALUE, 0, true)
	_day_ring(st, p(488, 124), 21.0 * k)


## The day's ring: noon at its top, midnight at its foot; what's daylight lit, a bead at the time now.
func _day_ring(st: Dictionary, c: Vector2, r: float) -> void:
	var arc: Array = st["arc"]
	var ang := func(h: float) -> float: return (h - 18.0) / 24.0 * TAU
	var n := 48
	for i in n:
		var h0 := i * 24.0 / n
		var h1 := (i + 1) * 24.0 / n
		var hm := (h0 + h1) * 0.5
		if absf(wrapf(hm, -12.0, 12.0)) < 2.0 or absf(hm - 12.0) < 2.0:   # (room for the sun and the moon)
			continue
		var lit: bool = fposmod(hm - float(arc[0]), 24.0) < fposmod(float(arc[1]) - float(arc[0]), 24.0) if arc.size() == 2 else (hm > 6.0 and hm < 18.0)
		var col := FRAMES.AMBER.lerp(Color(1.0, 0.42, 0.05), clampf((hm - 6.0) / 12.0, 0.0, 1.0)) if lit else Color(0.42, 0.24, 0.12)
		draw_arc(c, r, ang.call(h0), ang.call(h1) + 0.01, 4, col, 3.5, true)
	var top := c - Vector2(0, r)
	draw_circle(top, 3.6, Color(1.0, 0.75, 0.2), true, -1.0, true)
	for i in 8:
		var d := Vector2.from_angle(i * TAU / 8.0)
		draw_line(top + d * 5.2, top + d * 7.4, Color(1.0, 0.75, 0.2), 1.3, true)
	var moon := PackedVector2Array()
	var foot := c + Vector2(0, r)
	for i in 13:
		moon.append(foot + Vector2.from_angle(PI * lerpf(0.12, 1.5, i / 12.0)) * 5.5)
	var bite := foot + Vector2.from_angle(-PI * 0.19) * 2.2   # (a smaller circle through both its horns)
	for i in range(1, 10):
		moon.append(bite + Vector2.from_angle(-PI * 0.19 - lerpf(1.378, TAU - 1.378, i / 10.0)) * 4.64)
	draw_colored_polygon(moon, VALUE)
	if float(st["hour"]) >= 0.0:
		var b := c + Vector2.from_angle(ang.call(float(st["hour"]))) * r
		draw_circle(b, 4.2, Color(0.02, 0.01, 0.0), true, -1.0, true)
		draw_circle(b, 3.0, Color(1.0, 0.97, 0.9), true, -1.0, true)


## The weather's picture: a shaded cloud and what falls from it, the sun or the moon by the hour, bands of mist. A great
## storm: its own icon.
func _sky(c: Vector2, u: float, st: String, day: bool, mist: bool) -> void:
	if st in StormIcons.STATES:
		HudIcons.weather(self, c, 40.0 * u, st, day)
		return
	var open := st == "clear" or st == "cloudy"
	if open:
		var at := c if st == "clear" else c + Vector2(9, -8) * u
		var r := 9.0 if st == "clear" else 7.0
		var col := Color(1.0, 0.8, 0.32) if day else Color(0.86, 0.9, 1.0)
		for i in 5:
			draw_circle(at, (r + 2.0 + i * 2.2) * u, Color(col, 0.07), true, -1.0, true)
		draw_circle(at, r * u, col.darkened(0.12), true, -1.0, true)
		draw_circle(at - Vector2(1, 1) * u, r * 0.78 * u, col.lightened(0.18), true, -1.0, true)
		if not day:
			for q in [Vector2(-3, 2), Vector2(3, -2), Vector2(2, 4)]:
				draw_circle(at + q * u, 1.5 * u, Color(0.62, 0.67, 0.8, 0.8), true, -1.0, true)
	if st != "clear":
		var dark := st in ["storm", "blizzard", "ash storm"]
		var ash := st.begins_with("ash")
		var lo := Color(0.24, 0.3, 0.38) if dark else Color(0.42, 0.52, 0.63)
		var hi := Color(0.62, 0.69, 0.77) if dark else Color(0.86, 0.93, 0.98)
		if ash:
			lo = Color(0.24, 0.2, 0.18)
			hi = Color(0.62, 0.55, 0.5)
		var o := c + (Vector2(-2, 4) if open else Vector2(0, -6)) * u
		var puffs := [[-14, 3, 5], [-8, -1, 7], [1, -5, 9.5], [10, -1, 7], [15, 3, 5], [-3, 3, 5], [5, 3, 5]]
		for i in 6:   # (from its shaded edge to its lit crown)
			for q in puffs:
				draw_circle(o + (Vector2(q[0], q[1]) + Vector2(-0.35, -0.55) * i) * u, float(q[2]) * (1.0 - i * 0.15) * u, lo.lerp(hi, i / 5.0), true, -1.0, true)
		if not open:
			for i in 7:
				var at := o + Vector2(-14 + i * 4.6, 12 + (i * 5) % 4 * 2.0) * u
				if ash:
					draw_circle(at, 1.2 * u, Color(0.66, 0.6, 0.55), true, -1.0, true)
				elif st in ["snow", "blizzard"]:
					draw_circle(at, 1.5 * u, Color(0.95, 0.98, 1.0), true, -1.0, true)
				else:
					draw_line(at, at + Vector2(-2, 6) * u, Color(0.55, 0.87, 1.0), 1.5 * u, true)
		if dark:
			draw_colored_polygon(PackedVector2Array([o + Vector2(3, 6) * u, o + Vector2(-4, 15) * u, o + Vector2(0, 15) * u, o + Vector2(-3, 23) * u, o + Vector2(6, 12) * u, o + Vector2(2, 12) * u]), HudIcons.BOLT)
	if mist:
		for i in 4:
			var w: float = [30.0, 38.0, 34.0, 24.0][i] * u
			var at := c + Vector2([-3, 2, -2, 3][i], 1.0 + i * 5.0) * u
			draw_line(at - Vector2(w * 0.5, 0), at + Vector2(w * 0.5, 0), Color(0.82, 0.88, 0.92, 0.78 - i * 0.1), 2.6 * u, true)


static func _wrap(s: String, room: float, fs: int) -> PackedStringArray:
	var out := PackedStringArray()
	var f := NeonTheme.heavy_font()
	for w in s.replace(" - ", " ").split(" ", false):
		if not out.is_empty() and f.get_string_size(out[-1] + " " + w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * NARROW <= room:
			out[-1] += " " + w
		else:
			out.append(w)
	return out.slice(0, 2)


## A small 2 or 4 under the line (a molecule's: too small to be a letter - drawn; 0: none).
func _small(n: int, at: Vector2, col: Color) -> void:
	if n == 4:
		draw_polyline(PackedVector2Array([at + Vector2(3.4, 0.6), at + Vector2(3.4, -6), at + Vector2(0, -1.6), at + Vector2(4.8, -1.6)]), col, 1.2, true)
	if n != 2:
		return
	draw_polyline(PackedVector2Array([at + Vector2(0, -4.6), at + Vector2(1.2, -6), at + Vector2(3.2, -6), at + Vector2(4.2, -4.6), at + Vector2(3.8, -3), at + Vector2(0, 0.6), at + Vector2(4.6, 0.6)]), col, 1.2, true)


func _wind(c: Vector2, s: float, col: Color) -> void:
	var u := s / 24.0
	var w := maxf(1.5, 2.1 * u)
	var curl := func(y: float, x: float, r: float, dir: float) -> void:
		var pts := PackedVector2Array([c + Vector2(-12, y) * u])
		for i in 11:
			pts.append(c + Vector2(x, y - dir * r) * u + Vector2.from_angle(dir * lerpf(PI * 0.5, -PI * 0.75, i / 10.0)) * r * u)
		draw_polyline(pts, col, w, true)
	curl.call(-3.0, -1.0, 3.4, 1.0)
	curl.call(1.0, 7.0, 4.6, 1.0)
	curl.call(5.0, 4.0, 3.4, -1.0)


func _leaf(c: Vector2, s: float, col: Color) -> void:
	var u := s / 16.0
	var pts := PackedVector2Array()
	for q in [Vector2(-4, 5), Vector2(-4, -1), Vector2(0, -5), Vector2(8, -7), Vector2(7, 1), Vector2(3, 5), Vector2(-4, 5)]:
		pts.append(c + q * u)
	draw_polyline(pts, col, 1.6, true)
	draw_line(c + Vector2(-6, 8) * u, c + Vector2(4, -3) * u, col, 1.4, true)
	draw_polyline(PackedVector2Array([c + Vector2(-5, 6) * u, c + Vector2(-10, 4) * u, c + Vector2(-10, -1) * u, c + Vector2(-6, 1) * u, c + Vector2(-5, 6) * u]), col, 1.4, true)


func _cloud(c: Vector2, s: float, col: Color) -> void:
	var u := s / 24.0
	var pts := PackedVector2Array()
	for a in [[Vector2(-7, 1), 4.5, 0.5, 1.45], [Vector2(-1, -3), 6.0, 1.05, 1.9], [Vector2(7, 1), 4.5, 1.45, 2.5]]:
		for i in 9:
			pts.append(c + ((a[0] as Vector2) + Vector2.from_angle(lerpf(a[2], a[3], i / 8.0) * PI) * float(a[1])) * u)
	pts.append(pts[0])
	draw_polyline(pts, col, 1.7, true)
	for i in 3:
		draw_line(c + Vector2(-4 + i * 4.5, 8.0) * u, c + Vector2(-6 + i * 4.5, 12.0) * u, col, 1.7, true)


func _clock(c: Vector2, r: float, col: Color) -> void:
	draw_arc(c, r, 0, TAU, 32, col, 1.8, true)
	draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.55), c, c + Vector2(r * 0.45, 0)]), col, 1.6, true)
	for i in 4:
		var d := Vector2.from_angle(i * PI * 0.5)
		draw_line(c + d * (r + 1.5), c + d * (r + 4.0), col, 1.8, true)


func _pill(r: Rect2, col: Color) -> void:
	var pts := PackedVector2Array()
	var q := r.size.y * 0.5
	for i in 9:
		pts.append(Vector2(r.position.x + q, r.position.y + q) + Vector2.from_angle(PI * (0.5 + i / 8.0)) * q)
	for i in 9:
		pts.append(Vector2(r.end.x - q, r.position.y + q) + Vector2.from_angle(PI * (1.5 + i / 8.0)) * q)
	pts.append(pts[0])
	draw_polyline(pts, col, 1.4, true)


## A shield round `c`, `s` high (`half`: one side of it filled) - the health panel's too.
static func shield(ci: CanvasItem, c: Vector2, s: float, col: Color, half := false) -> void:
	var u := s / 64.0
	var pts := PackedVector2Array()
	for q in [Vector2(0, -34), Vector2(12, -27), Vector2(28, -25), Vector2(28, -2), Vector2(19, 16), Vector2(0, 30), Vector2(-19, 16), Vector2(-28, -2), Vector2(-28, -25), Vector2(-12, -27), Vector2(0, -34)]:
		pts.append(c + q * u)
	ci.draw_polyline(pts, col, maxf(1.5, 7.0 * u), true)
	if half:
		ci.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[5]]), Color(col, 0.75))
