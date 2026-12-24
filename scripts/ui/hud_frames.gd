extends RefCounted
## The armoured frames of the HUD's compass, health and weather panels, traced from the user's three reference pictures
## (external/refs/hud/compass.png, health.png, weather.png - 2026-12-24) in the pictures' own pixels: plates of dark metal, lit orange
## pieces with their glow, black glass. Each is painted once into a SubViewport (`texture`), twice as large as it shows;
## what moves (ticks, marks, bars, numbers) the HUD and HealthGauge draw over it. Draw it with `material()` (its colours
## are premultiplied). No class_name: loaded by path.

const COMPASS := Rect2(0, 150, 2176, 400)    # (what of the picture its texture holds: the frame and its glow)
const HEALTH := Rect2(0, 110, 2172, 490)
const WEATHER := Rect2(-20, -40, 1482, 530)   # (its own coordinates: the picture's pieces re-laid round four low cells, as wide as the health panel)
const RECTS := {"compass": COMPASS, "health": HEALTH, "weather": WEATHER}
const MID := 1088.0                          # (the compass's middle: its right half is its left one mirrored)
const BAKE := 0.62                           # texture pixels a picture pixel

const ORANGE := Color(1.0, 0.63, 0.07)
const AMBER := Color(1.0, 0.71, 0.05)         # (the weather panel's: yellower, as its picture's)
const DEEP := Color(0.92, 0.38, 0.03)
const GLOW := Color(1.0, 0.36, 0.02)
const RIM := Color(0.62, 0.32, 0.12)
const PALE := Color(0.72, 0.64, 0.57)
const GLASS := Color(0.022, 0.013, 0.007, 0.86)
const METAL_HI := Color(0.27, 0.24, 0.225)
const METAL_LO := Color(0.105, 0.09, 0.082)

## The compass's left half.
const C_GLASS := [80,272, 327,235, 345,243, 662,209, 706,238, 862,232, 893,198, 1018,198, 1043,226, 1088,226, 1088,411, 857,412, 832,391, 684,399, 655,422, 98,505, 8,380]
const C_METAL := [
	[80,272, 158,259, 170,268, 92,283, 30,380, 112,484, 172,472, 187,449, 215,453, 192,485, 98,505, 8,380],
	[340,243, 662,209, 705,240, 864,233, 893,198, 1018,198, 1043,229, 925,227, 901,254, 691,263, 655,230, 357,261],
	[187,449, 560,394, 545,406, 215,456],
	[545,420, 568,394, 664,382, 840,373, 872,397, 948,400, 1088,400, 1088,411, 857,412, 832,391, 684,399, 655,422, 540,434, 418,452, 432,436],
	[842,373, 1088,372, 1088,380, 858,381],
]
const C_BLOCK := [560,403, 572,394, 657,384, 633,410, 548,419]    # (the paler plate low on each side)
const C_LIT := [
	[160,262, 327,235, 345,248, 181,271],
	[695,228, 872,220, 862,232, 706,240],
	[957,203, 1010,201, 1022,213, 968,214],
	[56,340, 74,336, 43,380, 85,431, 71,433, 24,381],
	[222,452, 430,420, 416,438, 203,473],
	[695,388, 823,381, 832,390, 682,399],
	[932,384, 1088,384, 1088,399, 948,399],
]
const C_LINES := [   # [width, brightness, points]
	[8.0, 0.75, 348,269, 650,241],
	[5.0, 0.8, 706,251, 876,245, 907,207, 958,204],
	[6.5, 0.7, 65,337, 102,292, 328,255],
	[8.0, 0.85, 80,432, 112,474, 176,462],
	[2.5, 0.35, 655,254, 347,287, 325,274, 119,313, 65,378, 125,446, 204,431],
	[2.5, 0.35, 925,229, 1088,229],
]
const C_NEEDLE := [1037,190, 1139,190, 1088,258]

const H_GLASS := [
	[128,160, 312,158, 393,250, 397,292, 430,350, 398,405, 385,445, 305,552, 133,552, 28,420, 27,288],
	[335,172, 455,172, 492,199, 915,205, 955,167, 1443,167, 1487,205, 1900,204, 2065,211, 2131,285, 2131,420, 2050,513, 1945,513, 1592,526, 825,526, 345,520, 385,445, 398,405, 430,350, 397,292, 393,250],
]
## The portrait's window.
const H_HOLE := [150,190, 302,190, 365,263, 378,310, 407,352, 372,410, 352,450, 308,498, 142,498, 57,398, 54,318]
const H_METAL := [
	[785,190, 872,184, 884,178, 925,178, 910,197, 785,197],
	[1473,178, 1518,178, 1527,184, 1605,190, 1635,199, 1490,197],
	[335,172, 378,172, 392,186, 448,186, 478,222, 388,222],
	[495,199, 915,206, 955,167, 1443,167, 1487,205, 1900,204, 1900,232, 1480,231, 1430,190, 1330,190, 1292,222, 1103,222, 1068,190, 970,190, 928,231, 470,228],
	[1800,213, 1915,223, 2055,223, 2112,287, 2099,310, 2097,290, 2048,237, 1800,232],
	[2099,310, 2102,330, 2098,345, 2098,380, 2090,397, 2072,355, 2072,343],
	[2110,343, 2132,325, 2135,365, 2128,395, 2115,372],
	[2100,368, 2131,408, 2114,420, 2096,385],
	[1912,472, 2038,472, 2095,408, 2112,420, 2042,489, 1935,489],
	[388,470, 850,470, 900,502, 995,502, 1022,485, 1380,485, 1412,502, 1505,502, 1553,470, 1900,470, 1948,513, 1915,515, 1890,488, 1628,488, 1592,526, 1398,522, 1360,491, 1058,491, 1012,522, 825,526, 788,488, 502,488, 470,522, 345,520],
]
const H_LIT := [
	[128,160, 287,160, 299,172, 138,172, 108,198, 99,193],
	[28,402, 41,400, 42,415, 135,538, 172,538, 160,552, 133,552, 28,420],
	[378,173, 455,173, 492,211, 603,213, 612,222, 478,222, 447,186, 390,186],
	[1080,174, 1313,174, 1280,207, 1115,207],
	[1900,212, 2065,211, 2131,285, 2131,296, 2102,330, 2101,312, 2115,290, 2055,223, 1915,223],
	[2112,395, 2130,408, 2130,420, 2050,513, 1945,513, 1935,500, 2042,500, 2113,420],
	[550,471, 800,471, 782,483, 560,483],
	[1635,471, 1900,471, 1912,483, 1648,483],
	[213,520, 238,520, 224,537, 199,537], [244,520, 269,520, 255,537, 230,537], [275,520, 294,520, 280,537, 261,537],
]
const H_LINES := [
	[7.0, 0.95, 357,222, 385,255, 390,300, 420,350, 392,398, 373,434],
	[5.0, 0.6, 36,335, 36,400],
	[3.0, 0.7, 180,545, 304,545],
	[7.0, 0.95, 640,229, 750,226, 920,226, 962,175, 1015,175],
	[7.0, 0.95, 1435,176, 1482,226, 1655,226],
	[4.0, 0.9, 602,240, 762,240],
	[4.0, 0.9, 1842,451, 1912,451],
	[2.5, 0.4, 418,241, 1850,246, 2030,253, 2065,290, 2027,337, 450,335, 410,285, 410,250, 418,241],
	[2.5, 0.4, 448,360, 2028,364, 2063,402, 2025,452, 425,452, 409,440, 409,410, 448,360],
	[3.0, 0.4, 748,334, 815,249],
	[3.0, 0.4, 742,450, 812,362],
	[3.0, 0.5, 900,465, 1505,466],
]
## (dim slanted slats: [left x, y above, y below, lean, step, how many])
const H_SLATS := [[552, 500, 523, 26, 32, 6], [1700, 500, 523, -26, 32, 6], [985, 203, 230, -26, 26, 4], [1330, 203, 230, 26, 26, 4]]

## The health panel's third bar: the lit plate low in its middle.
const H_THIRD := [1057,498, 1352,498, 1378,518, 1030,518]


const W_GLASS := [97,33, 300,33, 450,46, 492,0, 950,0, 992,46, 1160,33, 1345,33, 1418,107, 1418,352, 1331,441, 1053,449, 398,449, 111,441, 24,352, 24,107]
const W_METAL := [
	[1160,32, 1347,32, 1418,107, 1418,140, 1412,138, 1410,112, 1345,42, 1170,42],
	[272,42, 97,42, 32,112, 30,138, 24,140, 24,107, 95,32, 282,32],
	[1317,50, 1349,50, 1408,112, 1408,140, 1400,140, 1400,118, 1345,60, 1307,60],
	[135,60, 97,60, 42,118, 42,140, 34,140, 34,112, 93,50, 125,50],
	[1409,190, 1419,180, 1419,290, 1409,282],
	[33,282, 23,290, 23,180, 33,190],
	[443,46, 490,0, 533,2, 473,54],
	[969,54, 909,2, 952,0, 999,46],
	[616,17, 636,17, 664,48, 779,48, 809,17, 826,17, 789,57, 654,57],
	[330,33, 415,33, 445,66, 365,66],
	[300,436, 320,408, 390,408, 420,436],
	[398,409, 473,409, 505,434, 553,434, 575,416, 858,416, 883,434, 933,434, 963,409, 1053,409, 1005,449, 888,449, 853,421, 583,421, 548,449, 433,449],
]
const W_LIT := [
	[100,40, 300,40, 318,58, 140,58, 133,50, 92,50],
	[453,50, 478,50, 530,4, 910,4, 960,50, 1000,50, 990,62, 956,62, 903,13, 538,13, 486,62, 465,62],
	[641,12, 801,12, 773,39, 671,39],
	[599,423, 844,423, 869,445, 574,445],
	[1040,40, 1140,40, 1150,58, 1030,58],
	[1409,300, 1418,307, 1418,352, 1331,441, 1175,441, 1163,429, 1322,429, 1409,343],
	[33,343, 120,429, 279,429, 267,441, 111,441, 24,352, 24,307, 33,300],
]
const W_LINES := [
	[5.0, 0.9, 1357,42, 1415,104, 1415,170],
	[5.0, 0.9, 85,42, 27,104, 27,170],
	[2.5, 0.4, 512,58, 540,32, 592,32, 622,58],
	[2.5, 0.4, 820,58, 850,32, 902,32, 930,58],
	[3.0, 0.8, 92,60, 692,60, 716,84, 716,202, 692,226, 78,226, 54,202, 54,98, 92,60],
	[3.0, 0.8, 755,60, 1350,60, 1388,98, 1388,202, 1364,226, 755,226, 731,202, 731,84, 755,60],
	[3.0, 0.8, 78,239, 598,239, 622,263, 622,381, 598,405, 92,405, 54,367, 54,263, 78,239],
	[3.0, 0.8, 662,239, 1364,239, 1388,263, 1388,367, 1350,405, 662,405, 638,381, 638,263, 662,239],
]


## The frame `which` ("compass" / "health" / "weather") as a texture, made once under `owner` (again when `look` changes).
static func texture(owner: Node, which: String, look := 1) -> Texture2D:
	var name := "Frame_" + which
	var vp := owner.get_node_or_null(name) as SubViewport
	if vp != null and int(vp.get_meta("look", 0)) == look:
		return vp.get_texture()
	if vp != null:
		owner.remove_child(vp)
		vp.queue_free()
	var r: Rect2 = RECTS[which]
	vp = SubViewport.new()
	vp.name = name
	vp.set_meta("look", look)
	vp.size = Vector2i(r.size * BAKE)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := Control.new()
	c.size = r.size
	c.scale = Vector2(BAKE, BAKE)
	c.draw.connect(_paint.bind(c, which, r.position))
	vp.add_child(c)
	owner.add_child(vp)
	return vp.get_texture()


## A text on a panel, its baseline's left end at `at` (`side` 1: its right end, 0: its middle), its letters `narrow` times
## as wide as they're made (the pictures' lettering is narrower than Atrapos Sans; never lower: 14 px stays 14). Gives how
## wide it came out.
static func text(ci: CanvasItem, at: Vector2, s: String, fs: int, col: Color, side := -1, heavy := true, narrow := 0.8) -> float:
	var f := NeonTheme.heavy_font() if heavy else NeonTheme.body_font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * narrow
	ci.draw_set_transform(at - Vector2(w * (side + 1) * 0.5, 0), 0.0, Vector2(narrow, 1.0))
	ci.draw_string(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	ci.draw_set_transform(Vector2.ZERO)
	return w


static func _paint(c: Control, which: String, from: Vector2) -> void:
	c.draw_set_transform(-from)
	match which:
		"compass": paint_compass(c)
		"health": paint_health(c)
		"weather": paint_weather(c)


static func material() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	return m


## [x, y, x, y...] as points (`mirror`: about the compass's middle).
static func points(a: Array, from := 0, mirror := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(from, a.size(), 2):
		out.append(Vector2(MID * 2.0 - a[i] if mirror else a[i], a[i + 1]))
	return out


## A plate of metal: paler at its top, a warm rim round it, light along its upper edges.
static func _metal(ci: CanvasItem, p: PackedVector2Array, k := 1.0) -> void:
	var y0 := INF
	var y1 := -INF
	for v in p:
		y0 = minf(y0, v.y)
		y1 = maxf(y1, v.y)
	var cols := PackedColorArray()
	for v in p:
		var c := METAL_HI.lerp(METAL_LO, clampf((v.y - y0) / maxf(y1 - y0, 1.0), 0.0, 1.0)) * k
		cols.append(Color(c, 1.0))
	ci.draw_polygon(p, cols)
	var n := p.size()
	var way := 1.0 if Geometry2D.is_polygon_clockwise(p) else -1.0
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		var up := (b - a).normalized().x * way   # (1: an edge on its top side)
		ci.draw_line(a, b, PALE if up > 0.55 or up < -9.0 else RIM, 2.4 if up > 0.55 else 2.0, true)


## A lit piece: its glow round it, its body bright, its edge brighter.
static func _lit(ci: CanvasItem, p: PackedVector2Array, col := ORANGE) -> void:
	for d in [40.0, 30.0, 22.0, 15.0, 9.0, 4.0]:
		for q in Geometry2D.offset_polygon(p, d, Geometry2D.JOIN_ROUND):
			if not Geometry2D.is_polygon_clockwise(q):
				ci.draw_colored_polygon(q, Color(GLOW, 0.045 + 0.09 * (1.0 - d / 40.0)))
	ci.draw_colored_polygon(p, col)
	var edge := p.duplicate()
	edge.append(p[0])
	ci.draw_polyline(edge, DEEP, 3.0, true)


static func _line(ci: CanvasItem, l: Array, mirror := false) -> void:
	var p := points(l, 2, mirror)
	var k: float = l[1]
	if k > 0.5:
		for w in [34.0, 22.0, 12.0]:
			ci.draw_polyline(p, Color(GLOW, 0.05 * k), l[0] + w, true)
	ci.draw_polyline(p, Color(DEEP.lerp(ORANGE, k), 1.0) if k > 0.5 else Color(RIM, 0.95), l[0], true)


static func paint_compass(ci: CanvasItem) -> void:
	for m in [false, true]:
		ci.draw_colored_polygon(points(C_GLASS, 0, m), GLASS)
	# (the hexagons in the glass of its ends)
	for i in 9:
		for j in 6:
			var h := Vector2(112.0 + i * 27.0, 306.0 + j * 31.0 + (15.5 if i % 2 else 0.0) - i * 4.0)
			var a := 0.2 * (1.0 - i / 9.0)
			if not Geometry2D.is_point_in_polygon(h, points([125,322, 325,284, 325,398, 128,436, 82,380])):
				continue
			for m in [false, true]:
				var hex := PackedVector2Array()
				for s in 7:
					var q := h + Vector2.from_angle(s * TAU / 6.0) * 17.0
					hex.append(Vector2(MID * 2.0 - q.x, q.y) if m else q)
				ci.draw_polyline(hex, Color(DEEP, a), 1.8, true)
	for m in [false, true]:
		for p in C_METAL:
			_metal(ci, points(p, 0, m))
		_metal(ci, points(C_BLOCK, 0, m), 1.5)
	for m in [false, true]:
		for l in C_LINES:
			_line(ci, l, m)
		for p in C_LIT:
			_lit(ci, points(p, 0, m))
	_lit(ci, points(C_NEEDLE))


static func paint_health(ci: CanvasItem) -> void:
	for p in H_GLASS:
		ci.draw_colored_polygon(points(p), GLASS)
	for s in H_SLATS:
		for i in int(s[5]):
			var x: float = s[0] + i * s[4]
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x + s[3], s[1]), Vector2(x + s[3] + 11, s[1]), Vector2(x + 11, s[2]), Vector2(x, s[2])]), Color(0.2, 0.13, 0.09))
	# (the portrait's ring: the plate with its window cut out, a side at a time)
	var o := points(H_GLASS[0])
	var h := points(H_HOLE)
	for i in o.size():
		var j := (i + 1) % o.size()
		_ring_side(ci, o[i], o[j], h[i], h[j])
	for p in H_METAL:
		_metal(ci, points(p))
	for l in H_LINES:
		_line(ci, l)
	var win := h.duplicate()
	win.append(h[0])
	for w in [30.0, 18.0, 9.0]:
		ci.draw_polyline(win, Color(GLOW, 0.07), w, true)
	ci.draw_polyline(win, ORANGE, 5.0, true)
	for p in H_LIT:
		_lit(ci, points(p))
	ci.draw_colored_polygon(points(H_THIRD), Color(0.16, 0.07, 0.02))


static func _ring_side(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	var up := clampf(0.5 - ((a + b) * 0.5 - Vector2(228, 355)).normalized().dot(Vector2(0.35, 0.94)) * 0.5, 0.0, 1.0)
	ci.draw_colored_polygon(PackedVector2Array([a, b, d, c]), METAL_LO.lerp(METAL_HI, up))
	ci.draw_line(a, b, RIM, 2.5, true)
	ci.draw_line(a.lerp(c, 0.55), b.lerp(d, 0.55), Color(0.03, 0.02, 0.015, 0.8), 4.0, true)


static func paint_weather(ci: CanvasItem) -> void:
	ci.draw_colored_polygon(points(W_GLASS), GLASS)
	for p in W_METAL:
		_metal(ci, points(p))
	for l in W_LINES:
		_line(ci, l)
	for p in W_LIT:
		_lit(ci, points(p), AMBER)
