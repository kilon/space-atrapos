extends Control
## The pictures of the displays' sheet (tools/screen_sheet.gd): each drawn in its own place, W x H px, in the shader's order.

const A := Color(1, 0, 0)            # the lines (orange)
const DIM := Color(0.38, 0, 0)
const FAINT := Color(0.14, 0, 0)
const FILL := Color(0.07, 0, 0)
const P := Color(0, 1, 0)            # names and marks (pale)
const PD := Color(0, 0.5, 0)
const W := 1024.0
const H := 664.0

var bold: Font
var body: Font
var rng := RandomNumberGenerator.new()


func _draw() -> void:
	bold = NeonTheme.heavy_font()
	body = NeonTheme.body_font()
	var all := [_systems, _market, _outfitting, _shipyard, _designer, _reputation, _missions, _workshop]
	for i in all.size():
		_at(Vector2((i % 4) * W, (i / 4) * H), all[i], i)
	_at(Vector2(0, H * 2), _salvage, 8)
	_at(Vector2(W, H * 2), _flows, 9)
	_at(Vector2(W * 2, H * 2), _log, 10)
	_at(Vector2(W * 3, H * 2), _star_map, 11)
	_at(Vector2(0, H * 3), _keys, 12)
	_at(Vector2(2048, H * 3), _board, 13)
	_at(Vector2(3528, H * 3), _radar, 14)


func _at(o: Vector2, f: Callable, seed: int) -> void:
	rng.seed = 40 + seed
	draw_set_transform(o)
	f.call()
	draw_set_transform(Vector2.ZERO)


# --- The strokes ------------------------------------------------------------------------------------

func t(s: String, at: Vector2, size := 24, c := P, f: Font = null) -> float:
	f = f if f else body
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func tr_(s: String, right: Vector2, size := 24, c := P, f: Font = null) -> void:
	f = f if f else body
	draw_string(f, right - Vector2(f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func line(a: Vector2, b: Vector2, c := A, w := 3.0) -> void:
	draw_line(a, b, c, w, true)


func path(pts: Array, c := A, w := 3.0, closed := false) -> void:
	var p := PackedVector2Array(pts)
	if closed:
		p.append(p[0])
	draw_polyline(p, c, w, true)


func smooth(pts: Array, closed := false) -> Array:   # (a curve through its points)
	var out: Array = []
	var n := pts.size()
	for i in (n if closed else n - 1):
		var p := func(k: int) -> Vector2: return pts[posmod(k, n)] if closed else pts[clampi(k, 0, n - 1)]
		for k in 10:
			out.append((p.call(i) as Vector2).cubic_interpolate(p.call(i + 1), p.call(i - 1), p.call(i + 2), k / 10.0))
	if not closed:
		out.append(pts[n - 1])
	return out


## A panel: cut corners, its upper left and lower right marked.
func pane(r: Rect2, c := DIM, fill := FILL) -> void:
	var k := 16.0
	var a := r.position
	var b := r.end
	var pts := [Vector2(a.x + k, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y - k), Vector2(b.x - k, b.y), Vector2(a.x, b.y), Vector2(a.x, a.y + k)]
	draw_colored_polygon(PackedVector2Array(pts), fill)
	path(pts, c, 2.5, true)
	path([a + Vector2(0, 46), a + Vector2(0, k), a + Vector2(k, 0), a + Vector2(70, 0)], A, 5.0)
	path([b - Vector2(0, 46), b - Vector2(0, k), b - Vector2(k, 0), b - Vector2(70, 0)], A, 5.0)


func head(title: String, note: String, w := W) -> void:
	draw_rect(Rect2(28, 26, w - 56, 62), Color(0.16, 0, 0))
	draw_rect(Rect2(28, 26, 12, 62), A)
	t(title.to_upper(), Vector2(60, 73), 46, P, bold)
	tr_(note, Vector2(w - 80, 68), 25, Color(0.9, 0, 0))
	for i in 3:
		draw_rect(Rect2(w - 66 + i * 11, 40, 6, 34), A if i < 2 else DIM)
	line(Vector2(28, 98), Vector2(w - 28, 98), A, 3.0)


## Moving bars: `n` in the box, each a column whose blue says how high it is (the shader lights it up to its level).
func bars(r: Rect2, n: int, gap := 0.3) -> void:
	var bw := r.size.x / n
	for i in n:
		var x := r.position.x + bw * i
		var steps := 24
		for k in steps:
			var y := r.end.y - r.size.y * (k + 1) / steps
			draw_rect(Rect2(x, y, bw * (1.0 - gap), r.size.y / steps * 0.7), Color(1, 0, (k + 1.0) / (steps + 1.0)))
	line(Vector2(r.position.x, r.end.y + 5), Vector2(r.end.x, r.end.y + 5), DIM, 2.0)


func meter(at: Vector2, w: float, k: float, c := A, h := 12.0) -> void:
	draw_rect(Rect2(at, Vector2(w, h)), Color(0.18, 0, 0))
	draw_rect(Rect2(at, Vector2(w * k, h)), c)


func grid(r: Rect2, step: float, c := FAINT) -> void:
	var x := r.position.x
	while x <= r.end.x + 0.1:
		line(Vector2(x, r.position.y), Vector2(x, r.end.y), c, 1.6)
		x += step
	var y := r.position.y
	while y <= r.end.y + 0.1:
		line(Vector2(r.position.x, y), Vector2(r.end.x, y), c, 1.6)
		y += step


func ring(c: Vector2, r: float, col := A, w := 3.0, a0 := 0.0, a1 := TAU) -> void:
	draw_arc(c, r, a0, a1, 72, col, w, true)


func dot(c: Vector2, r: float, col := P) -> void:
	draw_circle(c, r, col, true, -1.0, true)


func wave(r: Rect2, k: float, col := A, w := 4.0) -> Array:
	var pts: Array = []
	var v := 0.5
	for i in 25:
		v = clampf(v + rng.randf_range(-k, k), 0.08, 0.92)
		pts.append(Vector2(r.position.x + r.size.x * i / 24.0, r.end.y - r.size.y * v))
	pts = smooth(pts)
	path(pts, col, w)
	return pts


## The ship from above: a curved hull, swept wings, two nacelles.
func ship(c: Vector2, s: float, col := A, w := 4.0) -> void:
	var half := [Vector2(0, -1.0), Vector2(0.09, -0.8), Vector2(0.15, -0.45), Vector2(0.17, -0.1), Vector2(0.2, 0.3), Vector2(0.17, 0.66), Vector2(0.09, 0.82)]
	var hull: Array = []
	for p in half:
		hull.append(c + p * s)
	for i in range(half.size() - 1, 0, -1):
		hull.append(c + Vector2(-half[i].x, half[i].y) * s)
	path(smooth(hull, true), col, w, true)
	for sx in [-1.0, 1.0]:
		var wing: Array = []
		for p in [Vector2(0.17, -0.15), Vector2(0.42, 0.12), Vector2(0.74, 0.44), Vector2(0.76, 0.6), Vector2(0.5, 0.5), Vector2(0.2, 0.46)]:
			wing.append(c + Vector2(p.x * sx, p.y) * s)
		path(smooth(wing), col, w)
		var pod: Array = []
		for p in [Vector2(0.34, 0.24), Vector2(0.4, 0.36), Vector2(0.4, 0.74), Vector2(0.34, 0.84), Vector2(0.28, 0.74), Vector2(0.28, 0.36)]:
			pod.append(c + Vector2(p.x * sx, p.y) * s)
		path(smooth(pod, true), col, w * 0.8, true)
	path(smooth([c + Vector2(-0.07, -0.5) * s, c + Vector2(0, -0.74) * s, c + Vector2(0.07, -0.5) * s, c + Vector2(0, -0.4) * s], true), P, w * 0.8, true)
	line(c + Vector2(0, -0.3) * s, c + Vector2(0, 0.7) * s, DIM, w * 0.6)


## The ship from its side.
func ship_side(c: Vector2, s: float, col := A, w := 4.0) -> void:
	var pts: Array = []
	for p in [Vector2(-1.0, 0.04), Vector2(-0.7, -0.1), Vector2(-0.4, -0.22), Vector2(0.0, -0.24), Vector2(0.5, -0.2), Vector2(0.86, -0.12), Vector2(0.9, 0.08), Vector2(0.5, 0.17), Vector2(-0.2, 0.18), Vector2(-0.7, 0.13)]:
		pts.append(c + p * s)
	path(smooth(pts, true), col, w, true)
	path(smooth([c + Vector2(0.45, -0.19) * s, c + Vector2(0.72, -0.5) * s, c + Vector2(0.88, -0.5) * s, c + Vector2(0.8, -0.13) * s]), col, w)
	path(smooth([c + Vector2(-0.62, -0.13) * s, c + Vector2(-0.45, -0.17) * s, c + Vector2(-0.3, -0.1) * s, c + Vector2(-0.5, -0.05) * s], true), P, w * 0.8, true)
	path(smooth([c + Vector2(0.2, 0.04) * s, c + Vector2(0.5, -0.03) * s, c + Vector2(0.98, 0.0) * s, c + Vector2(0.98, 0.1) * s, c + Vector2(0.5, 0.12) * s], true), col, w * 0.8, true)


func cog(c: Vector2, r: float, teeth: int, col := A, w := 4.0) -> void:
	var pts: Array = []
	for i in teeth * 4:
		var rr := r if (i % 4) < 2 else r * 0.8
		pts.append(c + Vector2.from_angle(TAU * i / (teeth * 4.0)) * rr)
	path(pts, col, w, true)
	ring(c, r * 0.5, col, w)
	ring(c, r * 0.16, P, w)


# --- The displays -----------------------------------------------------------------------------------

func _systems() -> void:
	head("Systems", "ALL NOMINAL")
	pane(Rect2(36, 122, 440, 500))
	var c := Vector2(256, 340)
	for i in 3:
		ring(c, 160 - i * 40, DIM, 3.0)
	ring(c, 160, A, 12.0, -PI * 0.75, PI * 0.35)
	ring(c, 120, P, 8.0, -PI * 0.75, PI * 0.05)
	ring(c, 80, A, 8.0, -PI * 0.75, -PI * 0.1)
	t("87", c + Vector2(-34, 20), 58, P, bold)
	t("REACTOR %", Vector2(60, 594), 26, A)
	pane(Rect2(500, 122, 488, 230))
	bars(Rect2(524, 150, 440, 160), 16)
	t("POWER", Vector2(526, 342), 22, A)
	pane(Rect2(500, 376, 488, 246))
	var k := 0
	for s: Array in [["HULL", 0.96], ["SHIELD", 0.82], ["COOLANT", 0.61], ["FUEL", 0.74]]:
		t(s[0], Vector2(524, 426 + k * 52), 26)
		meter(Vector2(690, 408 + k * 52), 270, s[1], A if k % 2 == 0 else PD, 16)
		k += 1


func _market() -> void:
	head("Market", "TRADE GOODS")
	pane(Rect2(36, 118, 556, 510))
	t("GOODS", Vector2(66, 156), 20, A)
	tr_("STOCK", Vector2(390, 156), 20, A)
	tr_("DRACHMAS", Vector2(564, 156), 20, A)
	var k := 0
	for g: Array in [["Food", 1240, 14, 1], ["Water", 980, 8, -1], ["Medicine", 215, 92, 1], ["Machinery", 340, 118, 1], ["Electronics", 164, 176, -1],
			["Fuel", 1810, 21, 1], ["Iron ore", 2260, 17, -1], ["Titanium ore", 720, 46, 1], ["Energy cell", 388, 64, 1]]:
		var y := 202.0 + k * 48
		if k == 3:
			draw_rect(Rect2(50, y - 34, 528, 46), Color(0.24, 0, 0))
		t(g[0], Vector2(66, y), 28)
		tr_(str(g[1]), Vector2(390, y), 26, Color(0.8, 0, 0))
		tr_(str(g[2]), Vector2(530, y), 28)
		var d: float = g[3]
		draw_colored_polygon(PackedVector2Array([Vector2(546, y - 9 + d * 7), Vector2(564, y - 9 + d * 7), Vector2(555, y - 9 - d * 9)]), P if d > 0 else A)
		k += 1
	pane(Rect2(616, 118, 372, 290))
	t("MACHINERY", Vector2(642, 158), 24, A)
	var r := Rect2(642, 176, 320, 200)
	grid(r, 40)
	var pts := wave(r, 0.17, P, 5.0)
	var under := PackedVector2Array(pts)
	under.append(r.end)
	under.append(Vector2(r.position.x, r.end.y))
	draw_colored_polygon(under, Color(0.16, 0, 0))
	path(pts, P, 5.0)
	dot(pts[-1], 9)
	pane(Rect2(616, 430, 372, 198))
	bars(Rect2(642, 456, 320, 130), 12)
	t("VOLUME", Vector2(642, 618), 20, A)


func _outfitting() -> void:
	head("Outfitting", "HARDPOINTS 6 / 8")
	pane(Rect2(300, 118, 424, 510), DIM, Color(0.03, 0, 0))
	grid(Rect2(316, 140, 392, 470), 49)
	var c := Vector2(512, 380)
	ship(c, 236)
	var n := 0
	for s: Array in [[Vector2(-0.09, -0.62), -1, 0, "Pulse laser", "Mk II"], [Vector2(-0.45, 0.2), -1, 1, "Mass driver", "Mk I"], [Vector2(-0.34, 0.7), -1, 2, "Thruster", "Mk III"],
			[Vector2(0.09, -0.62), 1, 0, "Scanner", "Mk II"], [Vector2(0.45, 0.2), 1, 1, "Shield", "Mk II"], [Vector2(0.34, 0.7), 1, 2, "Empty", "- -"]]:
		var from: Vector2 = c + (s[0] as Vector2) * 236.0
		var y := 124.0 + int(s[2]) * 172
		var bx := 32.0 if int(s[1]) < 0 else 742.0
		pane(Rect2(bx, y, 250, 148), DIM if n != 4 else P, FILL if n != 4 else Color(0.2, 0, 0))
		t(s[3], Vector2(bx + 22, y + 48), 28)
		t(s[4], Vector2(bx + 22, y + 82), 22, A)
		meter(Vector2(bx + 22, y + 106), 206, [0.7, 0.4, 0.9, 0.55, 0.8, 0.0][n])
		var to := Vector2(bx + (250 if int(s[1]) < 0 else 0), y + 74)
		path([from, Vector2(to.x + int(s[1]) * -26, to.y), to], A, 3.0)
		ring(from, 13, P, 4.0)
		dot(from, 5)
		n += 1


func _shipyard() -> void:
	head("Shipyard", "3 HULLS IN DOCK")
	pane(Rect2(36, 118, 660, 356), DIM, Color(0.03, 0, 0))
	grid(Rect2(56, 138, 620, 316), 62)
	ship_side(Vector2(366, 306), 268, A, 5.0)
	path([Vector2(98, 402), Vector2(98, 420), Vector2(634, 420), Vector2(634, 402)], PD, 3.0)
	draw_rect(Rect2(318, 404, 96, 32), Color.BLACK)
	t("48 m", Vector2(328, 430), 28)
	pane(Rect2(720, 118, 268, 356))
	t("ATRAPOS", Vector2(744, 166), 34, P, bold)
	t("Minoan courier", Vector2(744, 198), 22, A)
	var k := 0
	for s: Array in [["Hull", 0.55], ["Shield", 0.45], ["Speed", 0.85], ["Cargo", 0.35]]:
		t(s[0], Vector2(744, 246 + k * 58), 24)
		meter(Vector2(744, 256 + k * 58), 220, s[1], A, 14)
		k += 1
	for i in 3:
		var x := 36.0 + i * 320
		pane(Rect2(x, 496, 312, 132), P if i == 0 else DIM, Color(0.2, 0, 0) if i == 0 else FILL)
		ship_side(Vector2(x + 82, 570), [48.0, 55.0, 62.0][i], A, 3.0)
		tr_(["13,800", "46,500", "128,000"][i], Vector2(x + 292, 562), 30, P, bold)
		tr_("drachmas", Vector2(x + 292, 598), 20, A)


func _designer() -> void:
	head("Designer", "SHEET 04")
	pane(Rect2(36, 118, 700, 510), DIM, Color(0.02, 0, 0))
	grid(Rect2(56, 138, 660, 470), 30, Color(0.09, 0, 0))
	grid(Rect2(56, 138, 660, 470), 120, Color(0.24, 0, 0))
	ship(Vector2(300, 392), 226, A, 4.0)
	ship_side(Vector2(568, 250), 140, A, 3.5)
	for p in [Vector2(0, -1.0), Vector2(0.17, -0.1), Vector2(0.76, 0.6), Vector2(0.5, 0.5), Vector2(-0.76, 0.6), Vector2(-0.17, -0.1)]:
		draw_rect(Rect2(Vector2(300, 392) + p * 226 - Vector2(8, 8), Vector2(16, 16)), P, false, 4.0)
	path([Vector2(472, 527), Vector2(560, 440), Vector2(660, 440)], P, 3.0)
	t("R 4.2", Vector2(574, 430), 26)
	path([Vector2(128, 582), Vector2(472, 582)], PD, 3.0)
	for x in [128, 472]:
		line(Vector2(x, 570), Vector2(x, 594), PD, 3.0)
	pane(Rect2(760, 118, 228, 510))
	var k := 0
	for s in ["Fuselage", "Wings", "Nacelles", "Legs", "Ramp", "Paint"]:
		var y := 134.0 + k * 80
		if k == 1:
			draw_rect(Rect2(774, y, 200, 66), Color(0.26, 0, 0))
			draw_rect(Rect2(774, y, 8, 66), P)
		t(s, Vector2(796, y + 32), 26, P if k == 1 else Color(0.9, 0, 0))
		meter(Vector2(796, y + 44), 160, [0.8, 0.6, 0.45, 0.3, 0.5, 0.7][k], A if k == 1 else DIM, 8)
		k += 1


func _reputation() -> void:
	head("Reputation", "THE SEVEN POWERS")
	pane(Rect2(36, 118, 560, 510))
	line(Vector2(410, 150), Vector2(410, 606), DIM, 2.5)
	var k := 0
	for s: Array in [["Minoa", 0.62], ["Athens", 0.24], ["Sparta", -0.31], ["Mycenae", -0.12], ["Ionia", 0.4], ["Cyclades", 0.78], ["Pirates", -0.9]]:
		var y := 180.0 + k * 66
		t(s[0], Vector2(64, y + 8), 28)
		draw_rect(Rect2(250, y - 9, 320, 18), Color(0.12, 0, 0))
		var v: float = s[1]
		draw_rect(Rect2(410 + minf(v, 0.0) * 160, y - 9, absf(v) * 160, 18), PD if v > 0.0 else A)
		draw_rect(Rect2(407 + v * 160, y - 17, 7, 34), P)
		k += 1
	pane(Rect2(620, 118, 368, 510), DIM, Color(0.03, 0, 0))
	var c := Vector2(804, 366)
	for i in range(1, 5):
		var pts: Array = []
		for j in 7:
			pts.append(c + Vector2.from_angle(TAU * j / 7.0 - PI * 0.5) * 38.0 * i)
		path(pts, FAINT if i < 4 else DIM, 2.5, true)
	var got: Array = []
	for j in 7:
		var d := Vector2.from_angle(TAU * j / 7.0 - PI * 0.5)
		line(c, c + d * 152, FAINT, 2.0)
		got.append(c + d * [140, 104, 64, 80, 118, 146, 24][j])
	draw_colored_polygon(PackedVector2Array(got), Color(0.26, 0, 0))
	path(got, A, 5.0, true)
	for p in got:
		dot(p, 8)
	t("STANDING", Vector2(646, 158), 22, A)
	t("Friend of Minoa", Vector2(700, 596), 26)


func _missions() -> void:
	head("Missions", "4 POSTED")
	var k := 0
	for s: Array in [["Courier run", "Knossos to Zakros", "420"], ["Escort", "Grain convoy, two ships", "1,150"], ["Bounty", "The raider Kakos", "2,600"], ["Survey", "The caves of Ida", "780"]]:
		var y := 118.0 + k * 130
		pane(Rect2(36, y, 520, 116), P if k == 1 else DIM, Color(0.2, 0, 0) if k == 1 else FILL)
		t(s[0], Vector2(64, y + 50), 34, P, bold)
		t(s[1], Vector2(64, y + 88), 24, Color(0.9, 0, 0))
		tr_(s[2], Vector2(532, y + 62), 36, P, bold)
		tr_("dr", Vector2(532, y + 92), 20, A)
		k += 1
	pane(Rect2(580, 118, 408, 506), DIM, Color(0.03, 0, 0))
	grid(Rect2(596, 134, 376, 474), 47)
	var at := [Vector2(646, 552), Vector2(716, 440), Vector2(822, 420), Vector2(858, 300), Vector2(930, 200), Vector2(680, 260), Vector2(900, 520)]
	for e in [[0, 5], [5, 3], [2, 6]]:
		line(at[e[0]], at[e[1]], DIM, 2.5)
	var way := smooth([at[0], at[1], at[2], at[3], at[4]])
	for i in range(0, way.size() - 1, 2):
		line(way[i], way[i + 1], P, 6.0)
	for i in at.size():
		dot(at[i], 9, A)
		ring(at[i], 18, A if i < 5 else DIM, 3.0)
	ring(at[4], 32, P, 5.0)
	t("Zakros", at[4] + Vector2(-124, 10), 26)
	t("Knossos", at[0] + Vector2(28, 12), 26)


func _workshop() -> void:
	head("Workshop", "BENCH READY")
	pane(Rect2(36, 118, 600, 356), DIM, Color(0.03, 0, 0))
	grid(Rect2(56, 138, 560, 316), 40)
	# (a rifle taken apart on the bench)
	var o := Vector2(90, 270)
	path(smooth([o + Vector2(0, 28), o + Vector2(50, 0), o + Vector2(110, 6), o + Vector2(104, 44), o + Vector2(46, 62), o + Vector2(6, 78)], true), A, 5.0, true)
	path(smooth([o + Vector2(140, 0), o + Vector2(200, -14), o + Vector2(300, -10), o + Vector2(304, 34), o + Vector2(210, 44), o + Vector2(142, 42)], true), A, 5.0, true)
	path(smooth([o + Vector2(176, 62), o + Vector2(214, 64), o + Vector2(196, 128), o + Vector2(164, 122)], true), A, 5.0, true)
	path(smooth([o + Vector2(250, 66), o + Vector2(284, 66), o + Vector2(302, 134), o + Vector2(266, 140)], true), P, 5.0, true)
	path([o + Vector2(330, 4), o + Vector2(490, 4), o + Vector2(490, 20), o + Vector2(330, 20)], A, 5.0, true)
	path(smooth([o + Vector2(180, -66), o + Vector2(230, -76), o + Vector2(300, -70), o + Vector2(300, -44), o + Vector2(230, -40), o + Vector2(180, -46)], true), P, 5.0, true)
	for e in [[Vector2(112, 24), Vector2(138, 24)], [Vector2(306, 12), Vector2(328, 12)], [Vector2(240, -36), Vector2(240, -16)], [Vector2(268, 48), Vector2(268, 62)]]:
		line(o + e[0], o + e[1], PD, 3.0)
	t("Rifle  Mk II", Vector2(66, 444), 26)
	tr_("6 parts", Vector2(606, 444), 24, A)
	pane(Rect2(660, 118, 328, 356), DIM, Color(0.03, 0, 0))
	cog(Vector2(782, 260), 96, 14)
	cog(Vector2(898, 376), 64, 10)
	t("REPAIR", Vector2(686, 160), 22, A)
	pane(Rect2(36, 496, 952, 132))
	var k := 0
	for s: Array in [["Titanium", 0.8], ["Alloy", 0.45], ["Circuits", 0.62], ["Power cell", 0.3]]:
		var x := 64.0 + k * 232
		t(s[0], Vector2(x, 548), 26)
		meter(Vector2(x, 570), 190, s[1], A if k % 2 == 0 else PD, 18)
		k += 1


func _salvage() -> void:
	head("Salvage", "SCRAP BOUGHT")
	pane(Rect2(36, 118, 560, 510), DIM, Color(0.03, 0, 0))
	grid(Rect2(56, 138, 520, 470), 52)
	var c := Vector2(312, 372)
	# (a wreck in pieces: its hull broken in three, plates adrift)
	path(smooth([c + Vector2(-220, 30), c + Vector2(-150, -34), c + Vector2(-70, -60)]) + [c + Vector2(-86, -20), c + Vector2(-58, 6), c + Vector2(-90, 40)] + smooth([c + Vector2(-76, 66), c + Vector2(-150, 60), c + Vector2(-220, 30)]), A, 5.0)
	path(smooth([c + Vector2(-30, -92), c + Vector2(40, -100), c + Vector2(100, -86)]) + [c + Vector2(84, -40), c + Vector2(112, -4), c + Vector2(90, 40)] + smooth([c + Vector2(40, 46), c + Vector2(-26, 34)]) + [c + Vector2(-8, -6), c + Vector2(-36, -40), c + Vector2(-30, -92)], P, 5.0)
	path([c + Vector2(142, -20), c + Vector2(130, 24), c + Vector2(152, 60)] + smooth([c + Vector2(152, 60), c + Vector2(210, 50), c + Vector2(232, 10), c + Vector2(200, -34), c + Vector2(142, -20)]), A, 5.0)
	for p in [Vector2(-130, -140), Vector2(150, -150), Vector2(-160, 150), Vector2(40, 140), Vector2(190, 140)]:
		path([c + p, c + p + Vector2(40, -12), c + p + Vector2(54, 18), c + p + Vector2(14, 28)], DIM, 4.0, true)
	path([c + Vector2(-60, -124), c + Vector2(-60, -146), c + Vector2(-38, -146)], P, 4.0)
	path([c + Vector2(134, 66), c + Vector2(134, 88), c + Vector2(112, 88)], P, 4.0)
	pane(Rect2(620, 118, 368, 510))
	var k := 0
	for s: Array in [["Hull plate", "340"], ["Reactor", "1,900"], ["Wiring", "120"], ["Scrap", "65"], ["Alien alloy", "4,200"]]:
		var y := 176.0 + k * 72
		t(s[0], Vector2(646, y), 28)
		tr_(s[1], Vector2(962, y), 28)
		line(Vector2(646, y + 22), Vector2(962, y + 22), DIM, 2.0)
		k += 1
	t("TOTAL", Vector2(646, 592), 26, A)
	tr_("6,625", Vector2(962, 596), 44, P, bold)


func _flows() -> void:
	head("Flow", "LIVE")
	pane(Rect2(36, 122, 952, 240))
	bars(Rect2(64, 148, 896, 180), 28)
	pane(Rect2(36, 388, 610, 236))
	grid(Rect2(60, 408, 562, 196), 49)
	wave(Rect2(60, 408, 562, 196), 0.2, A, 5.0)
	wave(Rect2(60, 408, 562, 196), 0.14, P, 4.0)
	pane(Rect2(670, 388, 318, 236))
	var c := Vector2(766, 506)
	ring(c, 70, DIM, 16.0)
	ring(c, 70, A, 16.0, -PI * 0.5, PI * 0.8)
	t("68", c + Vector2(-26, 16), 42, P, bold)
	t("Output", Vector2(858, 488), 24)
	t("24", Vector2(858, 536), 40, P, bold)


func _log() -> void:
	head("Harbour log", "TODAY")
	pane(Rect2(36, 122, 952, 502))
	var k := 0
	for s: Array in [["06:12", "Aigli", "Grain, 40 t"], ["06:40", "Thalia", "Passengers"], ["07:05", "Dorieus", "Iron ore, 85 t"], ["07:31", "Okeanis", "Refuelling"], ["08:02", "Phaidra", "Electronics"],
			["08:26", "Nereus", "Customs"], ["08:55", "Kallisto", "Medicine, 6 t"], ["09:10", "Argyros", "Awaiting a pad"]]:
		var y := 176.0 + k * 58
		if k == 7:
			draw_rect(Rect2(52, y - 38, 920, 52), Color(0.24, 0, 0))
		t(s[0], Vector2(68, y), 28, A)
		t(s[1], Vector2(210, y), 30)
		t(s[2], Vector2(480, y), 28, Color(0.85, 0, 0))
		dot(Vector2(940, y - 10), 9, P if k % 3 else A)
		k += 1


func _star_map() -> void:
	head("Star map", "THIS SYSTEM")
	pane(Rect2(36, 122, 952, 502), DIM, Color(0.02, 0, 0))
	var c := Vector2(512, 374)
	for i in 5:
		var r := 70.0 + i * 82
		var pts: Array = []
		for j in 64:
			var a := TAU * j / 64.0
			pts.append(c + Vector2(cos(a) * r, sin(a) * r * 0.52))
		path(pts, DIM, 2.5, true)
		var b := c + Vector2(cos(i * 2.1 + 0.6) * r, sin(i * 2.1 + 0.6) * r * 0.52)
		dot(b, 12.0 + (i % 3) * 5, P if i == 2 else A)
		if i == 2:
			ring(b, 34, P, 4.0)
			t("You", b + Vector2(-104, 10), 28)
	dot(c, 26, P)
	ring(c, 38, A, 4.0)
	for i in 70:
		dot(Vector2(rng.randf_range(56, 968), rng.randf_range(142, 604)), rng.randf_range(1.2, 3.0), DIM)
	t("WORLDS AND STATIONS", Vector2(64, 600), 24, A)


## (2048 x 568) The key deck under a terminal's display.
func _keys() -> void:
	for row in 4:
		for i in 14:
			var r := Rect2(40 + i * 104, 36 + row * 128, 88, 108)
			var on := rng.randf() < 0.16
			var col := P if on else (A if rng.randf() < 0.5 else DIM)
			draw_rect(r, Color(0.2, 0, 0) if on else Color(0.08, 0, 0))
			draw_rect(r, col, false, 5.0)
			t("ΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩ0123456789"[(row * 14 + i) % 34], r.position + Vector2(24, 74), 56, col, bold)
	var c := Vector2(1770, 284)
	ring(c, 190, DIM, 6.0)
	ring(c, 190, A, 14.0, -2.3, 0.4)
	ring(c, 120, A, 5.0)
	dot(c, 46, P)
	for i in 12:
		var d := Vector2.from_angle(TAU * i / 12.0)
		line(c + d * 136, c + d * 166, A, 6.0)


## (1480 x 568) A wall's board.
func _board() -> void:
	head("Arrivals", "PORT TRAFFIC", 1480)
	var k := 0
	for s: Array in [["09:20", "Thalassa", "Athens", "Pad 2", "Landing"], ["09:35", "Hydra", "Sparta", "Pad 1", "Held"], ["09:50", "Melissa", "Cyclades", "Pad 3", "On approach"], ["10:15", "Argo", "Ionia", "Pad 2", "On approach"],
			["10:40", "Kyma", "Mycenae", "- -", "Expected"], ["11:05", "Selene", "Minoa", "- -", "Expected"]]:
		var y := 158.0 + k * 70
		draw_rect(Rect2(28, y - 44, 1424, 62), Color(0.1, 0, 0) if k % 2 == 0 else Color(0.04, 0, 0))
		t(s[0], Vector2(56, y), 38, A, bold)
		t(s[1], Vector2(230, y), 40)
		t(s[2], Vector2(560, y), 36, Color(0.9, 0, 0))
		t(s[3], Vector2(860, y), 36)
		t(s[4], Vector2(1080, y), 36, P if k == 0 else A)
		k += 1


## (568 x 568) A round chart: a table's top, a radar.
func _radar() -> void:
	var c := Vector2(284, 284)
	for i in 5:
		ring(c, 50.0 * (i + 1), DIM if i < 4 else A, 3.0 if i < 4 else 6.0)
	for i in 36:
		var d := Vector2.from_angle(TAU * i / 36.0)
		line(c + d * (232 if i % 3 else 220), c + d * 248, A if i % 3 == 0 else DIM, 3.0)
	line(c - Vector2(250, 0), c + Vector2(250, 0), FAINT, 2.5)
	line(c - Vector2(0, 250), c + Vector2(0, 250), FAINT, 2.5)
	for i in 9:
		var p := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50, 215)
		dot(p, rng.randf_range(4, 9), P if i % 3 else A)
		if i % 4 == 0:
			ring(p, 18, P, 3.0)
	dot(c, 10)
