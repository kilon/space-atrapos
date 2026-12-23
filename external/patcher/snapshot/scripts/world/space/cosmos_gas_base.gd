class_name CosmosGasBase
extends CosmosStation
## A gas giant's floating base (the 3D game): a platform city hanging in the giant's clear layer, under its cloud
## tops (GasGiants.BASE_DEPTH) - a station in every way (CosmosStation: its pads and their lifts, the ports under
## its platforms, its guns, its solids, one baked mesh in the owning empire's look), with a layout of its own:
## a round city deck with the refinery on it (a stack in the middle, its flare on top; distillation columns
## piped together; gas tanks; the quarters round the rim), a keel under it with the intake scoops trailing
## below, the four landing platforms out from the deck, and between them four lifter pods on bridges - gasbags
## on their cables (Athens, Ionia, the Cyclades, the Minoans, the independents) or ducted lifters (Sparta,
## Mycenae, the Sea Peoples) - each bridged on to the platforms beside it. Each empire its own shapes (STYLES).
## Cosmos places it in its giant's frame (place) and carries it round with the giant (Cosmos._orbit_tick).

## Each empire's shapes: `seg` sides round its drums, its `lift` (gasbags or ducts), its `roof` over the stack
## ("cone", "dome", "disc", "flat"), how many distillation `towers`, and its own marks.
const STYLES := {
	"athens": {"seg": 32, "lift": "bag", "roof": "cone", "towers": 4, "columns": true},
	"sparta": {"seg": 8, "lift": "duct", "roof": "flat", "towers": 4, "spears": true},
	"mycenae": {"seg": 12, "lift": "duct", "roof": "dome", "towers": 3, "studs": true},
	"ionia": {"seg": 32, "lift": "bag", "roof": "dome", "towers": 3, "rings": true},
	"cyclades": {"seg": 32, "lift": "bag", "roof": "dome", "towers": 2, "smooth": true},
	"pirates": {"seg": 7, "lift": "duct", "roof": "flat", "towers": 5, "spikes": true},
	"minoa": {"seg": 32, "lift": "bag", "roof": "disc", "towers": 4, "horns": true},
	"": {"seg": 24, "lift": "bag", "roof": "flat", "towers": 3},
}
const DECK_R := Vector2(205.0, 235.0)   # m: the city deck's radius (by its seed)
const POD_OUT := 185.0                  # m past the deck's rim: the lifter pods
const BAG_R := 82.0                     # m: a gasbag's radius
const SCOOP_DEPTH := 235.0              # m under the deck: the intake scoops' mouths
var planet_id := ""                     # the giant it hangs in
var local := Transform3D.IDENTITY       # its place in its giant's own frame


## Its place in its giant `pl`: where its record says (GasGiants.base_local), its up away from the giant's middle.
func place(pl: CosmosPlanet) -> void:
	planet_id = str(pl.rec.get("id", ""))
	var dir: Vector3 = record.get("dir", Vector3.RIGHT)
	local = Transform3D(GasGiants.base_basis(dir, float(record.get("yaw", 0.0))), GasGiants.base_local(pl.radius, dir, float(record.get("k", GasGiants.BASE_DEPTH))))
	follow(pl)


## Carried with its giant: its turn, its way round the star.
func follow(pl: CosmosPlanet) -> void:
	transform = pl.transform * local


func _layout(rng: RandomNumberGenerator, emp: String) -> Array:
	var S: Dictionary = STYLES.get(emp, STYLES[""])
	var seg := int(S["seg"])
	var R := rng.randf_range(DECK_R.x, DECK_R.y)
	_ring_id = "deck"
	# The city deck: a great drum (its top level with the platforms' decks), a band of windows, a cornice.
	_part("deck", "hub", Vector3.ZERO, Vector3.UP, Vector3.BACK)
	seg = maxi(seg, 28)   # (round, whoever's it is: since 2026-12-23 - its shapes the rest of the style's)
	_soft(_piece(_pc(R, R, 30.0, seg), "hull", Vector3(0, -3.0, 0)), {"drum": 0.0})
	_piece(_pc(R * 1.012, R * 1.012, 5.0, seg), "lights", Vector3(0, -4.0, 0))
	_piece(_pc(R * 1.02, R * 1.02, 3.0, seg), "trim", Vector3(0, 10.4, 0))
	_soft(_piece(_pc(R * 0.985, R * 0.9, 14.0, seg), "paint", Vector3(0, -25.0, 0)), {"drum": 0.0})
	for k in 4:   # (between the platforms: the frieze along the rim, a banner under it)
		var a := TAU * k / 4.0 + PI * 0.5
		_frieze(a, R * 1.022, 2.0, 40.0, 6.0, 6)
		_banner(_out(a) * (R * 0.99) - Vector3(0, 33.0, 0), _out(a), 13.0, 54.0)
	# (the necks out to the platforms: the deck carried on under their inner edges)
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var pw := (PAD_LARGE + 60.0) if k % 2 == 0 else (PAD_SMALL * 3.0 + 80.0)
		_radial(a, R * 0.55, R - 2.0, -1.5, pw * 0.985, 26.0, "dark")
	_keel(rng, R, seg, S)
	_refinery(rng, R, seg, S)
	_pods(rng, R, seg, S)
	return [R, 0.0]


## A cylinder from `a` to `b` (a strut, a pipe, a cable): a solid piece.
func _strut(a: Vector3, b: Vector3, ra: float, rb: float, look: String, sides := 8) -> Part:
	var d := b - a
	var p := _piece(_pc(rb, ra, d.length(), sides), look, (a + b) * 0.5)
	var dir := d.normalized()
	var x := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	p.basis = Basis(x, dir, x.cross(dir))
	return p


## A box from `a` to `b` (level: a bridge, a walkway), `w` wide, `h` high.
func _beam(a: Vector3, b: Vector3, w: float, h: float, look: String) -> Part:
	var d := b - a
	var p := _piece(_pb(Vector3(d.length(), h, w)), look, (a + b) * 0.5)
	p.rotation.y = -atan2(d.z, d.x)
	return p


## A ball of `bands` stacked frustums round `c` (a gas tank, a gasbag): `tall` x as high as wide.
func _ball_at(c: Vector3, r: float, look: String, sides: int, bands := 6, tall := 1.0, band_look := "") -> void:
	var id := "%s%d" % [_tag, _parts.size()]
	for k in bands:
		var a0 := PI * k / bands
		var a1 := PI * (k + 1) / bands
		var y0 := -cos(a0) * r * tall
		var y1 := -cos(a1) * r * tall
		var mid := k == bands / 2 or k == bands / 2 - 1
		_piece(_pc(maxf(sin(a1) * r, r * 0.04), maxf(sin(a0) * r, r * 0.04), y1 - y0, sides), band_look if mid and band_look != "" else look, c + Vector3(0, (y0 + y1) * 0.5, 0)).set_meta("soft", {"dome": id})


## A tower standing at `at` (its foot): a drum `r` round, `h` high, lit bands round it, a cap.
func _tower(at: Vector3, r: float, h: float, look: String, sides: int, S: Dictionary) -> void:
	sides = maxi(sides, 16)
	_soft(_piece(_pc(r, r * 1.08, h, sides), look, at + Vector3(0, h * 0.5, 0)), {"drum": -0.12})   # (drawn in a little at its waist)
	for f in [0.3, 0.62]:
		_piece(_pc(r * 1.07, r * 1.07, 1.6, sides), "lights", at + Vector3(0, h * f, 0))
	_piece(_pc(r * 1.12, r * 1.12, 2.4, sides), "trim", at + Vector3(0, h - 3.0, 0))
	match str(S["roof"]):
		"dome":
			_ball_at(at + Vector3(0, h, 0), r * 0.96, "paint", sides, 4, 0.8)
		"cone":
			_soft(_piece(_pc(0.6, r * 1.15, r * 1.1, sides), "paint", at + Vector3(0, h + r * 0.55, 0)), {"dome": "cone%d" % _parts.size()})
		"disc":
			_soft(_piece(_pc(r * 1.5, r * 1.3, 3.0, sides), "paint", at + Vector3(0, h + 1.5, 0)), {"drum": 0.0})
		_:
			_piece(_pc(r * 0.5, r * 0.8, 6.0, sides), "dark", at + Vector3(0, h + 3.0, 0))


## Under the deck: the keel - drums narrowing down to its lamp - and the intake scoops: long pipes trailing
## down and aft (the giant's wind), a funnel at the end of each, its mouth lit.
func _keel(rng: RandomNumberGenerator, R: float, seg: int, _S: Dictionary) -> void:
	_part("keel", "deck", Vector3(0, -32.0, 0), Vector3.DOWN, Vector3.BACK)
	_tiers([[-52.0, R * 0.82, 40.0, R * 0.6, "dark"], [-92.0, R * 0.52, 40.0, R * 0.34, "hull"], [-128.0, R * 0.3, 32.0, R * 0.16, "dark"]], seg)
	_piece(_pc(R * 0.12, R * 0.05, 26.0, 12), "steel", Vector3(0, -157.0, 0))
	_piece(_ps(7.0), "glow", Vector3(0, -174.0, 0)).name = "KeelLamp"
	var n := rng.randi_range(4, 5)
	for k in n:
		var side := (k - (n - 1) * 0.5) / maxf(n - 1, 1)   # (-0.5 .. 0.5 across the keel)
		var from := Vector3(-R * 0.18, -120.0, side * R * 0.7)
		var depth := SCOOP_DEPTH * rng.randf_range(0.72, 1.0)
		var to := Vector3(-R * rng.randf_range(0.75, 1.15), -depth, side * R * 1.25)
		_part("scoops#%d" % k, "keel", from, (to - from).normalized(), Vector3.UP)
		_strut(from, to, 3.4, 2.6, "steel", 8)
		var dir := (to - from).normalized()
		var mouth := to + dir * 24.0
		_strut(to - dir * 4.0, mouth, 5.0, 19.0, "paint", 12)   # (the funnel, widening to its mouth)
		var lamp := _piece(_pc(19.6, 19.6, 1.6, 12), "lights", mouth)
		var x := dir.cross(Vector3.UP).normalized()
		lamp.basis = Basis(x, dir, x.cross(dir))
		_strut(from.lerp(to, 0.45), Vector3(-R * 0.1, -70.0, side * R * 0.4), 1.2, 1.2, "dark", 6)   # (a stay back to the keel)
	_at("deck")


## On the deck: the stack in the middle (the flare on its top), the distillation columns round it, piped to it
## and to one another, the gas tanks, the quarters along the rim.
func _refinery(rng: RandomNumberGenerator, R: float, seg: int, S: Dictionary) -> void:
	var top := 12.0
	_part("stack", "deck", Vector3(0, top, 0), Vector3.UP, Vector3.BACK)
	var r0 := R * 0.3
	_tiers([[top + 22.0, r0, 44.0, r0 * 1.08, "paint"], [top + 80.0, r0 * 0.74, 72.0, r0 * 0.8, "hull"], [top + 136.0, r0 * 0.5, 40.0, r0 * 0.56, "hull"]], seg)
	var y := top + 156.0
	match str(S["roof"]):
		"cone":
			_piece(_pc(r0 * 0.82, r0 * 0.82, 5.0, seg), "trim", Vector3(0, y + 2.5, 0))
			_soft(_piece(_pc(2.0, r0 * 0.8, 46.0, seg), "paint", Vector3(0, y + 28.0, 0)), {"dome": "cone"})
			y += 50.0
		"dome":
			_ball_at(Vector3(0, y, 0), r0 * 0.52, "paint", seg, 6, 0.9, "trim")
			y += r0 * 0.46
		"disc":
			for q in 3:
				_piece(_pc(r0 * (0.95 - q * 0.2), r0 * (0.85 - q * 0.2), 5.0, seg), "paint" if q % 2 == 0 else "hull", Vector3(0, y + 4.0 + q * 16.0, 0)).set_meta("soft", {"drum": 0.0})
				_piece(_pc(r0 * (0.4 - q * 0.08), r0 * (0.4 - q * 0.08), 11.0, seg), "hull", Vector3(0, y + 12.0 + q * 16.0, 0))
			y += 50.0
		_:
			_piece(_pc(r0 * 0.6, r0 * 0.6, 8.0, seg), "dark", Vector3(0, y + 4.0, 0))
			y += 8.0
	if S.get("columns", false):   # (Athens: a colonnade round the stack's foot, under an entablature)
		for j in 16:
			_columns(_out(TAU * j / 16.0) * (r0 * 1.32) + Vector3(0, top, 0), Vector3.ZERO, 1, 3.2, 40.0)
		_piece(_pc(r0 * 1.42, r0 * 1.42, 5.0, seg), "trim", Vector3(0, top + 42.5, 0))
	if S.get("horns", false):   # (the Minoans: the horns of consecration on its crown)
		for sd in [-1.0, 1.0]:
			_spike(Vector3(sd * r0 * 0.3, y - 2.0, 0), Vector3(sd * 0.5, 1.0, 0).normalized(), 34.0, 5.0, "trim")
	# (the flare stack: a mast, its flame the beacon)
	_piece(_pc(2.0, 3.6, 56.0, 6), "dark", Vector3(0, y + 28.0, 0))
	_piece(_ps(8.0), "glow", Vector3(0, y + 60.0, 0)).name = "Beacon"
	_roundel(Vector3(0, top + 0.3, 0), r0 * 1.9)   # (the emblem on the deck, round the stack)
	# The distillation columns, on a circle round the stack - piped to it and on round the circle.
	var n := int(S["towers"])
	var a0 := rng.randf() * TAU
	var feet: Array = []
	for k in n:
		var a := a0 + TAU * k / n + rng.randf_range(-0.12, 0.12)
		var at := _out(a) * R * rng.randf_range(0.52, 0.62) + Vector3(0, top, 0)
		var h := rng.randf_range(70.0, 128.0)
		var r := rng.randf_range(11.0, 17.0)
		_part("towers#%d" % k, "deck", at, Vector3.UP, _out(a))
		_tower(at, r, h, "steel" if k % 2 == 0 else "hull", mini(seg, 16), S)
		if S.get("spikes", false) or S.get("spears", false):
			_spike(at + Vector3(0, h, 0), (Vector3.UP + _out(a) * (0.35 if S.get("spikes", false) else 0.0)).normalized(), 40.0, 3.0, "trim")
		_strut(at + Vector3(0, h * 0.55, 0), Vector3(0, top + 70.0, 0) + _out(a) * r0 * 0.7, 2.2, 2.2, "steel", 8)   # (to the stack)
		feet.append([at, h])
	for k in n:
		var p0: Array = feet[k]
		var p1: Array = feet[(k + 1) % n]
		var hh := minf(float(p0[1]), float(p1[1])) * 0.4
		_strut((p0[0] as Vector3) + Vector3(0, hh, 0), (p1[0] as Vector3) + Vector3(0, hh, 0), 1.8, 1.8, "steel", 6)
	_at("deck")
	# The gas tanks: balls on short legs, in pairs between the columns and the rim.
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.5 + rng.randf_range(-0.2, 0.2)
		for sd in [-1.0, 1.0]:
			var at := _out(a + sd * 0.17) * R * 0.8 + Vector3(0, top, 0)
			var r := rng.randf_range(15.0, 20.0)
			_part("tanks#%d" % (k * 2 + (0 if sd < 0.0 else 1)), "deck", at, Vector3.UP, _out(a))
			_piece(_pc(r * 0.5, r * 0.62, r * 0.5, 8), "dark", at + Vector3(0, r * 0.25, 0))
			_ball_at(at + Vector3(0, r * 1.25, 0), r, "paint2" if (k + int(sd)) % 2 == 0 else "hull", 16, 6, 1.0, "trim")
	_at("deck")
	# The quarters: blocks along the rim, lit in rows.
	var blocks := 20
	for i in blocks:
		var a := TAU * (i + 0.5) / blocks
		if absf(angle_difference(fmod(a, PI * 0.5), PI * 0.25)) > 0.42:
			continue   # (clear where the bridges to the pods leave the deck)
		var h := rng.randf_range(12.0, 34.0)
		var bl := R * 0.93 * TAU / blocks * rng.randf_range(0.7, 0.96)
		_soft(_arc(a, R * 0.93, top + h * 0.5, Vector3(bl, h, 16.0), "hull" if i % 3 else "paint"), {"pill": 5.0, "seg": 12})
		_arc(a, R * 0.93 - 8.3, top + h * 0.55, Vector3(bl * 0.6, 2.2, 0.6), "lights")
		_arc(a, R * 0.93 + 8.3, top + h * 0.55, Vector3(bl * 0.6, 2.2, 0.6), "lights")


## The lifter pods: four, between the landing platforms - a round pod out on a bridge from the deck, its lifter
## over it (a gasbag on cables, or a ducted fan), bridged on to the platforms either side.
func _pods(rng: RandomNumberGenerator, R: float, seg: int, S: Dictionary) -> void:
	var small := PAD_SMALL
	var large := PAD_LARGE
	for j in 4:
		var a := TAU * j / 4.0 + PI * 0.5
		var o := _out(a)
		var rp := R + POD_OUT + rng.randf_range(-12.0, 12.0)
		var at := o * rp
		var id := "pods#%d" % j
		_part(id, "deck", o * R, o, Vector3.UP)
		# (the bridge out from the deck: a lit walkway, its rails)
		_beam(o * (R - 6.0) + Vector3(0, 7.0, 0), o * (rp - 40.0) + Vector3(0, 7.0, 0), 13.0, 8.0, "hull")
		_beam(o * (R + 4.0) + Vector3(0, 11.6, 0), o * (rp - 44.0) + Vector3(0, 11.6, 0), 2.0, 0.6, "lights")
		var tan := o.cross(Vector3.UP)
		for sd in [-1.0, 1.0]:
			_dress.cyl(o * R + tan * sd * 6.2 + Vector3(0, 14.5, 0), o * (rp - 44.0) + tan * sd * 6.2 + Vector3(0, 14.5, 0), 0.3, 0.3, EmpireKit.STEEL, 6, false)
		# (the pod: a drum, a lit band, its emblem on its deck)
		_soft(_piece(_pc(46.0, 46.0, 20.0, 24), "hull", at + Vector3(0, 2.0, 0)), {"vase": id, "belly": 0.0})
		_piece(_pc(46.6, 46.6, 3.0, mini(seg, 24)), "lights", at + Vector3(0, 0.0, 0))
		_piece(_pc(47.0, 47.0, 2.0, mini(seg, 24)), "trim", at + Vector3(0, 10.4, 0))
		_soft(_piece(_pc(40.0, 22.0, 18.0, 24), "dark", at + Vector3(0, -17.0, 0)), {"vase": id, "belly": 0.18})
		if str(S["lift"]) == "bag":
			# (a gasbag over it, on its cables; a collar under it, the emblem on its side)
			var c := at + Vector3(0, 152.0 + rng.randf_range(-10.0, 14.0), 0)
			var br := BAG_R * rng.randf_range(0.9, 1.05)
			_ball_at(c, br, "hull", mini(seg, 24), 10, 1.12, "paint")
			_piece(_pc(br * 0.3, br * 0.16, 16.0, 12), "dark", c - Vector3(0, br * 1.12 + 6.0, 0))
			if S.get("rings", false):   # (Ionia: a gold ring round it, as its armillary)
				_piece(_pc(br * 1.06, br * 1.06, 2.4, 32), "trim", c)
			for q in 4:
				var qa := a + PI * 0.25 + TAU * q / 4.0
				_strut(at + _out(qa) * 40.0 + Vector3(0, 12.0, 0), c + _out(qa) * br * 0.86 - Vector3(0, br * 0.55, 0), 0.7, 0.7, "steel", 5)
			_piece(_pc(3.0, 3.0, c.y - br * 1.12 - 12.0, 8), "steel", at + Vector3(0, 12.0 + (c.y - br * 1.12 - 12.0) * 0.5, 0))
			_emblem_on(c + o * br * 1.005, o, Vector3.UP, br * 0.34, 28)
		else:
			# (a ducted lifter: a wide duct on a mast, its hub and blades in it, lit under it)
			var c := at + Vector3(0, 70.0, 0)
			var ds := 24
			_soft(_piece(_pc(9.0, 13.0, 58.0, 14), "dark", at + Vector3(0, 41.0, 0)), {"drum": -0.3})
			_soft(_piece(_pc(64.0, 58.0, 34.0, ds), "hull", c + Vector3(0, 17.0, 0)), {"drum": 0.16})
			_piece(_pc(65.0, 65.0, 4.0, ds), "paint", c + Vector3(0, 32.8, 0))
			_piece(_pc(58.6, 58.6, 2.0, ds), "lights", c + Vector3(0, 0.2, 0))
			_piece(_pc(12.0, 9.0, 16.0, 10), "steel", c + Vector3(0, 40.0, 0))
			for q in 4:
				_radial(TAU * q / 4.0 + j * 0.4, 0.0, 60.0, 0.0, 9.0, 2.0, "steel").position += c + Vector3(0, 36.0, 0)
			if S.get("spears", false) or S.get("spikes", false):
				_spike(at + o * 46.0 + Vector3(0, 2.0, 0), (o + Vector3(0, 0.25 if S.get("spikes", false) else 0.0, 0)).normalized(), 70.0, 5.0, "trim")
			if S.get("studs", false):   # (Mycenae: gold studs round the duct)
				for q in 8:
					_piece(_pb(Vector3(5.0, 5.0, 2.0)), "trim", c + _out(TAU * q / 8.0) * 63.0 + Vector3(0, 17.0, 0)).rotation.y = -TAU * q / 8.0 + PI * 0.5
		# (bridges on to the platforms either side: to the nearest point of each one's flank)
		for sd in [-1, 1]:
			var pk := posmod(j + (0 if sd < 0 else 1), 4)
			var pa := TAU * pk / 4.0 + PI * 0.25
			var big := pk % 2 == 0
			var pw := (large + 60.0) if big else (small * 3.0 + 80.0)
			var pd := (large + 60.0) if big else (small + 70.0)
			var dir := _out(pa)
			var side := dir.cross(Vector3.UP)
			var along := clampf(at.dot(dir), R + 16.0, R + pd - 16.0)
			var across := signf(at.dot(side)) * (pw * 0.5 + 1.0)
			var edge := dir * along + side * across
			_beam(at + (edge - at).normalized() * 40.0 + Vector3(0, 7.5, 0), edge + Vector3(0, 7.5, 0), 9.0, 6.0, "dark")
			_beam(at + (edge - at).normalized() * 46.0 + Vector3(0, 10.8, 0), edge + Vector3(0, 10.8, 0), 1.6, 0.5, "lights")
	_at("deck")
