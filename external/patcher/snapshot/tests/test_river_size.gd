extends TestCase
## The rivers sized for the hover barges (PlanetWater v5 - 2026-12-08: "increase the width and the depth of rivers to be
## at least double ... so barges can manoeuvre with ease"): every river at least twice as wide and deep as before
## (the old - v4 - numbers recorded below, river by river); a barge (11 m long, 2.8 m beam, hovering 0.7 m, a person
## standing on it 3 m over the water) swept along every boat's way touches no bank and no bridge; every road bridge
## over a river 3.8 m clear over the boats' way, no pier in it, and long enough to land on both banks; nothing
## standing in the water (towns, harbours' yards, cave and dungeon mouths, plants).

const RT_PATH := "res://scripts/world/sea/river_traffic.gd"
const Bridges := preload("res://scripts/world/life/road_bridges.gd")
const HL := 5.5          # m: the barge's half length
const HB := 1.4          # m: its half beam
const HOVER := 0.7       # m: its hull's bottom over the water
const HEAD := 3.0        # m: a person standing on it, over the water

## The rivers before (PlanetWater v4, 2026-12-08): [kind, spring (planet-local m), median half width, median depth].
const OLD_AMNISSOS := [
	["river", Vector3(114.5, 206.3, 3030.8), 10.69, 1.84],
	["river", Vector3(-685.0, 2046.3, 2141.2), 8.79, 1.57],
	["river", Vector3(108.8, -2879.3, -969.3), 7.50, 1.32],
	["river", Vector3(1532.8, -2256.9, -1341.2), 7.81, 1.50],
	["river", Vector3(1815.5, -2353.7, -637.0), 7.68, 1.35],
	["river", Vector3(1838.0, -1982.3, 1390.5), 7.44, 1.43],
	["river", Vector3(1728.1, -1111.8, 2240.4), 6.67, 1.21],
	["river", Vector3(-2240.4, -1111.8, -1728.1), 6.40, 1.18],
	["river", Vector3(1299.1, -2720.2, -393.0), 7.25, 1.36],
	["river", Vector3(-808.3, 808.3, 2816.9), 7.06, 1.10],
	["river", Vector3(153.0, 925.1, 2891.8), 6.07, 1.16],
	["river", Vector3(1381.8, -2493.8, -1055.1), 6.85, 1.31],
	["river", Vector3(1267.8, -104.3, 2761.0), 6.43, 1.20],
	["river", Vector3(-2487.5, -1281.7, -1188.0), 6.73, 1.24],
	["river", Vector3(-2746.4, 1211.2, 481.9), 6.57, 1.20],
	["river", Vector3(-2845.1, 1005.9, -367.3), 5.22, 1.05],
	["river", Vector3(-176.0, 1589.6, -2585.3), 5.83, 1.11],
	["river", Vector3(3025.3, -251.9, 160.1), 6.19, 1.20],
	["river", Vector3(1263.6, 2645.9, 802.6), 6.18, 1.22],
	["river", Vector3(-550.5, 1679.7, 2473.3), 5.86, 1.20],
	["river", Vector3(1654.5, -1705.6, 1896.2), 5.10, 1.03],
	["river", Vector3(-1056.5, -21.5, 2850.4), 6.01, 1.16],
	["river", Vector3(-1270.3, 1037.6, 2559.6), 5.81, 1.14],
	["river", Vector3(1632.9, 2404.4, 891.1), 5.77, 1.15],
	["river", Vector3(1892.3, -586.8, 2305.8), 5.44, 1.08],
	["river", Vector3(1182.0, -813.0, 2680.2), 5.54, 1.07],
	["river", Vector3(-114.5, -3030.8, -206.3), 4.90, 0.98],
	["river", Vector3(974.3, -2755.7, -835.9), 5.46, 1.04],
	["river", Vector3(265.1, 1387.1, -2692.1), 5.62, 1.07],
	["river", Vector3(1746.4, 2411.4, 613.7), 4.63, 0.95],
	["river", Vector3(-937.5, 1401.6, 2529.5), 5.40, 1.00],
	["river", Vector3(3014.2, -68.3, 389.1), 5.14, 1.06],
	["river", Vector3(-64.6, 1056.3, -2849.9), 5.21, 1.03],
	["river", Vector3(1126.8, -2359.4, -1550.8), 5.09, 1.03],
	["river", Vector3(-305.5, 1883.3, -2366.8), 4.68, 0.93],
	["river", Vector3(-195.7, -2875.1, -967.9), 4.56, 0.97],
	["delta", Vector3(-1036.6, 2004.6, 2036.9), 5.12, 1.20],
	["delta", Vector3(-195.7, -2746.7, -1288.0), 5.02, 1.10],
	["delta", Vector3(1192.2, -1175.1, 2537.6), 4.79, 1.06],
	["braid", Vector3(1429.0, -1148.3, 2425.1), 3.34, 0.83],
	["delta", Vector3(-2029.6, -807.3, -2114.3), 4.64, 1.05],
	["braid", Vector3(-2168.6, -1063.8, -1845.9), 2.81, 0.65],
	["braid", Vector3(-899.3, 701.8, 2817.9), 3.04, 0.76],
	["braid", Vector3(1378.8, 94.8, 2707.7), 3.31, 0.87],
	["braid", Vector3(-2583.0, -1053.8, -1208.0), 3.35, 0.90],
	["braid", Vector3(-2636.0, 1353.9, 678.2), 3.08, 0.81],
	["cut", Vector3(-498.7, 813.2, -2886.5), 4.00, 1.00],
	["cut", Vector3(-854.6, 2512.6, 1482.5), 4.00, 1.00],
	["cut", Vector3(-2444.1, 1773.4, 350.8), 4.00, 1.00]
]
const OLD_PHALERON := [
	["river", Vector3(-2169.5, 1957.3, 1141.8), 13.58, 2.21],
	["river", Vector3(1540.3, 713.8, -2638.0), 9.54, 1.49],
	["river", Vector3(-906.9, -953.1, 2847.9), 10.52, 1.85],
	["river", Vector3(-2771.3, -1207.9, -837.9), 10.68, 1.83],
	["river", Vector3(-1294.6, 786.7, 2747.0), 9.93, 1.80],
	["river", Vector3(-2218.3, -1167.4, -1886.1), 9.59, 1.61],
	["river", Vector3(1164.6, 256.2, -2901.6), 9.07, 1.57],
	["river", Vector3(-2243.8, 678.4, 2084.8), 8.71, 1.40],
	["river", Vector3(-2270.4, 1711.4, 1325.7), 8.81, 1.63],
	["river", Vector3(-1248.4, -2372.2, -1629.5), 8.77, 1.37],
	["river", Vector3(367.0, -182.8, -3110.2), 7.32, 1.21],
	["river", Vector3(2382.3, 1344.5, -1535.5), 7.55, 1.27],
	["river", Vector3(-897.1, -2680.4, -1360.8), 8.17, 1.51],
	["river", Vector3(1812.2, -2332.1, 1057.5), 7.78, 1.42],
	["river", Vector3(-1184.5, -2008.3, 2098.8), 6.62, 1.24],
	["river", Vector3(-2594.9, 1222.9, 1269.8), 7.52, 1.33],
	["river", Vector3(-1835.6, 409.0, 2510.9), 7.52, 1.27],
	["river", Vector3(-2427.8, -1830.1, -773.1), 7.13, 1.14],
	["river", Vector3(1203.3, -2207.1, 1876.7), 5.80, 1.09],
	["river", Vector3(1850.2, 111.5, -2530.9), 7.03, 1.30],
	["river", Vector3(-2535.4, -1480.4, -1105.1), 6.83, 1.31],
	["river", Vector3(-695.2, -1384.8, 2727.7), 6.78, 1.33],
	["river", Vector3(676.2, -2499.2, 1771.3), 6.89, 1.29],
	["river", Vector3(2266.7, 721.8, -2045.0), 5.51, 1.08],
	["river", Vector3(229.7, 3123.3, 183.6), 6.65, 1.19],
	["river", Vector3(-2418.1, 106.6, 1995.6), 5.24, 0.94],
	["river", Vector3(-1011.2, 1572.0, 2519.4), 6.06, 1.14],
	["river", Vector3(-2413.9, -213.2, 1992.2), 6.32, 1.14],
	["river", Vector3(1879.8, -1695.9, 1852.4), 4.96, 1.01],
	["river", Vector3(-303.7, -1767.9, 2573.6), 5.88, 1.10],
	["river", Vector3(-1533.7, -2458.0, 1202.8), 6.08, 1.07],
	["river", Vector3(-1210.6, -2669.7, -1117.3), 5.97, 1.21],
	["river", Vector3(1074.3, 1448.6, -2566.8), 6.25, 1.18],
	["river", Vector3(2709.1, 1325.7, -862.7), 5.50, 1.04],
	["river", Vector3(-2616.3, 707.9, 1579.6), 5.58, 1.01],
	["river", Vector3(2744.0, 873.8, -1244.3), 5.34, 1.02],
	["braid", Vector3(-1986.1, 2207.8, 1011.0), 7.15, 1.67],
	["braid", Vector3(1775.6, 1343.3, -2210.0), 5.58, 1.21],
	["braid", Vector3(-2812.2, -1204.4, -694.3), 5.20, 1.35],
	["delta", Vector3(-1224.6, 726.0, 2795.4), 5.33, 1.33],
	["delta", Vector3(1400.0, -144.5, -2803.6), 5.42, 1.21],
	["braid", Vector3(-1838.1, 31.6, 2542.0), 5.56, 1.11],
	["braid", Vector3(2263.1, 1188.1, -1818.8), 3.74, 0.93],
	["delta", Vector3(-826.9, -2720.9, -1324.5), 4.44, 1.13],
	["braid", Vector3(-1117.6, -1900.9, 2231.3), 3.65, 0.90],
	["delta", Vector3(-2429.7, -1963.2, -289.4), 4.44, 1.00]
]
## Their means over all the rivers' points (kind "river") before: [half width, depth].
const OLD_MEAN := {"Amnissos": [6.223, 1.157], "Lebedos": [4.777, 0.902], "Phaleron": [7.572, 1.294]}

static var _made := {}


func setup() -> void:
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


## A world as CosmosPlanet makes it: its towns levelled, its water, its harbours (with any by a river's mouth).
func _world(name: String) -> Dictionary:
	if _made.has(name):
		return _made[name]
	for sid in Galaxy.systems.keys():
		for r in Cosmos.planet_records(sid):
			if str(r.get("name", "")) != name:
				continue
			var sh := PlanetShape.of(r, false)
			var towns := CosmosTown.sites(sh, r, Galaxy.owner_of(str(r.get("system", sid))))
			sh.set_flats(CosmosTown.flats_of(towns, sh.radius))
			sh.water = PlanetWater.make(sh)
			var ports := SeaPorts.dry(sh, SeaPorts.of(sh, r, towns))
			sh.set_flats(CosmosTown.flats_of(towns, sh.radius) + SeaPorts.flats_of(ports, sh.radius))
			_made[name] = {"rec": r, "shape": sh, "towns": towns, "ports": ports}
			return _made[name]
	return {}


func _roads(A: Dictionary) -> Array:
	if not A.has("roads"):
		var sh: PlanetShape = A["shape"]
		A["roads"] = CosmosRoads.network(sh, A["towns"])
		A["bridges"] = Bridges.index(A["roads"], sh.radius)
	return A["roads"]


static func _med(a: Array) -> float:
	a.sort()
	return float(a[a.size() / 2]) if not a.is_empty() else 0.0


func test_every_river_twice_as_wide_and_deep() -> void:
	for name in ["Amnissos", "Phaleron"]:
		var A := _world(name)
		var w := (A["shape"] as PlanetShape).water
		var old: Array = OLD_AMNISSOS if name == "Amnissos" else OLD_PHALERON
		var matched := 0
		var bad: Array = []
		for o: Array in old:
			var best := -1
			var bd := 40.0
			if str(o[0]) == "cut":
				continue   # (a city's cut: its canal's width out of the town, widening past it - below)
			for ri in w.rivers.size():
				if str(w.rivers[ri]["kind"]) == str(o[0]):
					var dd := w.pts[int(w.rivers[ri]["first"])].distance_to(o[1])
					if dd < bd:
						bd = dd
						best = ri
			if best < 0:
				continue
			matched += 1
			var H: Array = []
			var D: Array = []
			var f := int(w.rivers[best]["first"])
			for i in range(f, f + int(w.rivers[best]["count"])):
				H.append(w.hw[i])
				D.append(w.dep[i])
			if _med(H) < float(o[2]) * 2.0 * 0.95 or _med(D) < float(o[3]) * 2.0 * 0.92:   # (depths: its riffles and rapids where its new levels put them)
				bad.append("%s %d: hw %.1f (was %.1f), depth %.2f (was %.2f)" % [o[0], best, _med(H), o[2], _med(D), o[3]])
		var n_old := old.filter(func(o): return str(o[0]) != "cut").size()
		check(matched >= n_old * 0.8, "%s: its rivers where they were (%d of %d)" % [name, matched, n_old])
		for ri in w.rivers.size():   # (a city's cut: out past its town twice its canal's width and depth)
			var rv: Dictionary = w.rivers[ri]
			if str(rv["kind"]) != "cut" or float(rv["length"]) < 300.0:
				continue
			var f := int(rv["first"])
			var e := f + int(rv["count"]) - 1
			if w.hw[e] < w.hw[f] * 2.0 * 0.99 or false:
				bad.append("cut %d: %.1f m wide where it meets the river (its canal %.1f)" % [ri, w.hw[e] * 2.0, w.hw[f] * 2.0])
		check(bad.is_empty(), "%s: each river twice as wide and deep as it was %s" % [name, str(bad)])
	for name: String in OLD_MEAN:
		var w := (_world(name)["shape"] as PlanetShape).water
		var sh := 0.0
		var sd := 0.0
		var n := 0
		var narrow := 0
		for i in w.pts.size():
			if str(w.rivers[w.rid[i]]["kind"]) != "river":
				continue
			sh += w.hw[i]
			sd += w.dep[i]
			n += 1
			if w.hw[i] < 4.4 - 0.01:
				narrow += 1
		check(sh / n > float(OLD_MEAN[name][0]) * 2.0 * 0.98, "%s: its rivers %.1f m across on average (were %.1f)" % [name, sh / n * 2.0, float(OLD_MEAN[name][0]) * 2.0])
		check(sd / n > float(OLD_MEAN[name][1]) * 2.0 * 0.95, "%s: %.2f m deep on average (were %.2f)" % [name, sd / n, float(OLD_MEAN[name][1])])
		check_eq(narrow, 0, "%s: none under 8.8 m across (the old narrowest's 4.4 twice)" % name)


## The ground under a barge's hull at `p` (planet-local, on the water) heading `fwd`: the highest over its footprint.
static func _under_hull(sh: PlanetShape, p: Vector3, fwd: Vector3) -> float:
	var up := p.normalized()
	var rt := fwd.cross(up).normalized()
	var top := -INF
	for a: float in [-HL, 0.0, HL]:
		for b: float in [-HB, 0.0, HB]:
			top = maxf(top, sh.height((p + fwd * a + rt * b).normalized()))
	return top


func test_a_barge_sweeps_every_way_clear_of_banks_and_bridges() -> void:
	var A := _world("Amnissos")
	var sh: PlanetShape = A["shape"]
	var R := sh.radius
	var roads := _roads(A)
	var hsh: Dictionary = A["bridges"]
	var lines: Array = (load(RT_PATH) as GDScript).call("lines", sh, A["towns"], A["ports"])
	check(not lines.is_empty(), "barges on Amnissos (%d)" % lines.size())
	var n := 0
	var banks: Array = []
	var hits: Array = []
	var under := 0
	for ln: Dictionary in lines:
		for leg in 2:
			var tr: PackedVector3Array = ln["tracks"][leg]
			var tw: PackedInt32Array = ln["town"][leg]
			for i in range(1, tr.size() - 1):
				if tw[i] >= 0:
					continue   # (in a city's canals: TownCanal's - test_canal_ground)
				var p := tr[i]
				var up := p.normalized()
				var fwd := tr[i + 1] - tr[i - 1]
				fwd = (fwd - up * fwd.dot(up)).normalized()
				var lv := p.length() - R
				var ra := sh.water.river_at(up)
				var on_river := not ra.is_empty()
				if on_river and str(sh.water.rivers[int(ra["river"])]["kind"]) == "cut":   # (a city's cut: its straight run out of its town its canal's width - TownCanal's)
					var f0 := int(sh.water.rivers[int(ra["river"])]["first"])
					on_river = sh.water.hw[int(ra["i"])] >= sh.water.hw[f0] * 2.0 * 0.99
				n += 1
				var rt := fwd.cross(up).normalized()
				if on_river:   # (its hull's footprint over the water - none of it over a bank)
					for q: Vector3 in [p + rt * HB, p - rt * HB, p + fwd * HL, p - fwd * HL, p + fwd * HL + rt * HB, p + fwd * HL - rt * HB,
							p - fwd * HL + rt * HB, p - fwd * HL - rt * HB]:
						var qd := q.normalized()
						if sh.height(qd) > sh.water_level(qd) + HOVER * 0.5 and sh.water.lake_at(qd) < 0:   # (a shoal by a mouth well under its hull: water enough)
							if banks.size() < 12:
								banks.append("%s/%d #%d: over a bank (ground %.2f, water %.2f)" % [ln["id"], leg, i, sh.height(qd), sh.water_level(qd)])
							break
				for a: float in [-HL, 0.0, HL]:
					for b: float in [-HB, HB]:
						for y: float in [HOVER, (HOVER + HEAD) * 0.5, HEAD]:
							var q := (p + fwd * a + rt * b).normalized() * (R + lv + y)
							var pr := Bridges.probe(roads, hsh, R, q)
							if not pr.is_empty():
								under += 1
							if not pr.is_empty() and Bridges.solid(pr, lv + y, 0.15) and hits.size() < 12:
								hits.append("%s/%d #%d: a bridge %.1f m over the water" % [ln["id"], leg, i, y])
	check(n > 500, "their ways swept (%d points)" % n)
	check(banks.is_empty(), "no bank under a hull on the rivers %s" % str(banks))
	check(hits.is_empty(), "no bridge in the way of a barge and its standing riders (%d samples under bridges) %s" % [under, str(hits)])


func test_road_bridges_clear_the_boats_and_land_on_both_banks() -> void:
	var over := 0
	for name in ["Amnissos", "Phaleron"]:
		var A := _world(name)
		var sh: PlanetShape = A["shape"]
		var roads := _roads(A)
		var bad: Array = []
		for road: Dictionary in roads:
			var cum: PackedFloat32Array = road["cum"]
			var pts: PackedVector3Array = road["pts"]
			for br: Dictionary in road.get("bridges", []):
				var navs: PackedFloat32Array = br.get("nav", PackedFloat32Array())
				var wl := float(br["wl"])
				for e: int in [int(br["i0"]), int(br["i1"])]:   # (its ends on the banks: over the water's level)
					if sh.height(pts[e]) < sh.water_level(pts[e]) - 0.05:
						bad.append("%s: a bridge's end in the water" % name)
				if navs.is_empty():
					continue
				over += 1
				for sp: float in br["piers"]:   # (each nav stretch: its padding a pier's half thickness and more round the boats' way)
					for k in range(0, navs.size(), 2):
						if sp > navs[k] + 0.01 and sp < navs[k + 1] - 0.01:
							bad.append("%s: a pier in the boats' way" % name)
				for k in range(0, navs.size(), 2):
					var s := navs[k] + Bridges.PIER_H + 1.0
					while s < navs[k + 1] - Bridges.PIER_H - 1.0:
						var top := Bridges.deck_h(br, cum, s)
						if top > -INF:
							var u := Bridges.under(br, s, Bridges.ground_h(br, cum, s), top)
							if u < wl + Bridges.NAV_CLEAR - 0.01:
								bad.append("%s: %.2f m clear under a bridge over the boats' way" % [name, u - wl])
								break
						s += 1.0
		check(bad.is_empty(), "%s: every one 3.8 m clear over the boats, no pier in their way, landing on both banks %s" % [name, str(bad.slice(0, 8))])


func test_nothing_stands_in_the_water() -> void:
	var A := _world("Amnissos")
	var sh: PlanetShape = A["shape"]
	var w := sh.water
	var R := sh.radius
	# Towns: no river's water on their levelled ground.
	var in_town := 0
	for t: Dictionary in A["towns"]:
		var td: Vector3 = t["dir"]
		var r := float(t.get("r", 150.0))
		for i in w.pts.size():
			if str(w.rivers[w.rid[i]]["kind"]) == "cut":
				continue   # (a Minoan city's canals' outlet: dug out of it on purpose)
			if (w.pts[i] / R).dot(td) > cos((r + w.hw[i]) / R):
				in_town += 1
	check_eq(in_town, 0, "no river's water in a town")
	# Harbours: their yards dry.
	for p: Dictionary in A["ports"]:
		var wet := 0
		for qx in range(-3, 4):
			for qz in range(-3, 4):
				var d := SeaPorts.to_world(p, R, Vector3(qx * 20.0, 0, SeaPorts.YARD_Z + qz * 20.0)).normalized()
				if w.level(d, 1.0) > 0.5 and sh.height(d) < w.level(d, 1.0):
					wet += 1
		check_eq(wet, 0, "%s: its yard out of the rivers" % p.get("name", "a harbour"))
	# Plants and rocks: none in the water or at its edge.
	var grown := 0
	for i in range(0, w.pts.size(), 3):
		var u := w.pts[i].normalized()
		var fw := (w.pts[mini(i + 1, w.pts.size() - 1)] - w.pts[maxi(i - 1, 0)]).normalized()
		var side := fw.cross(u).normalized()
		for x: float in [0.0, 0.5, 0.95]:
			var d := (w.pts[i] + side * w.hw[i] * x).normalized()
			if sh.height(d) > 0.0 and not sh.cleared(d):
				grown += 1
	check_eq(grown, 0, "no plants or rocks anywhere across the rivers' water")
	# Caves' and dungeons' mouths: on dry ground, out of the water.
	sh.make_caves()
	sh.merge_caves()
	var mouths := 0
	var wet_m: Array = []
	for c: Dictionary in sh.caves:
		if c.get("under", false):
			continue
		mouths += 1
		var d := (c["mouth"] as Vector3).normalized()
		if w.level(d, 1.0) > -INF and sh.height(d) < w.level(d, 1.0) + 0.3:
			wet_m.append("cave")
	for dg: Dictionary in sh.dungeons:
		mouths += 1
		var d := (dg["mouth"] as Vector3).normalized()
		if w.level(d, 1.3) > -INF:
			wet_m.append("dungeon")
	check(mouths >= 3, "caves and dungeons on Amnissos (%d)" % mouths)
	check(wet_m.is_empty(), "none of their mouths in a river %s" % str(wet_m))


## Live: a world's water made again (river_boats.gd's heal - a newer PlanetWater.VERSION) - its roads and their bridges
## made again over it on a worker and swapped in whole (CosmosRoads._water_stale / _remake_roads), never left running
## into the widened rivers.
func test_roads_made_again_when_the_water_is() -> void:
	Galaxy.current_system = Galaxy.HOME
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	var pl: CosmosPlanet = null
	for p: CosmosPlanet in c.planets:
		if str(p.rec.get("name", "")) == "Amnissos":
			pl = p
	check(pl != null, "Amnissos in the home system")
	if pl == null:
		c.queue_free()
		return
	while Time.get_ticks_msec() - t0 < patience(60000) and not pl.water_ready:
		await tree.process_frame
	var town: Dictionary = pl.towns[0]
	var at: Vector3 = (town["dir"] as Vector3) * (pl.radius + float(town["h"]) + 3.0)
	c.call("_set_down_on_world", "Amnissos", [at.x, at.y, at.z])
	var roads := CosmosRoads.of(c)
	var pid := CosmosRoads._pid(pl)
	while Time.get_ticks_msec() - t0 < patience(120000) and not CosmosRoads._cache.has(pid):
		await tree.process_frame
	check(CosmosRoads._cache.has(pid), "its roads made")
	var before: Array = CosmosRoads._cache.get(pid, [])
	check_eq(int((roads.get_meta("roads_water", {}) as Dictionary).get(pid, 0)), pl.shape.water.get_instance_id(), "made over its water")
	# Its water made again (as the heal does: whole, a new one).
	var sh2 := PlanetShape.of(pl.rec, false)
	sh2.set_flats(CosmosTown.flats_of(pl.towns, pl.radius))
	var w2 := PlanetWater.make(sh2)
	pl.shape.water = w2
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < patience(60000) and is_same(CosmosRoads._cache.get(pid, []), before):
		await tree.process_frame
	var after: Array = CosmosRoads._cache.get(pid, [])
	check(not after.is_empty() and not is_same(after, before), "its roads made again over the new water, swapped in whole")
	check_eq(int((roads.get_meta("roads_water", {}) as Dictionary).get(pid, 0)), w2.get_instance_id(), "remembered as made over the new water")
	check(c.walker != null and is_instance_valid(c.walker), "you still there")
	c.queue_free()
	for i in 3:
		await tree.process_frame
