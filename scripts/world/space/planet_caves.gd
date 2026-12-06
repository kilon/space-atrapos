class_name PlanetCaves
extends RefCounted
## A planet's cave systems (PlanetShape.cav - grown from its seed on a worker, PlanetShape.make_caves; set once,
## whole: then only read): each a system under its mouth in a hillside - winding passages that branch and rejoin
## (loops, dead ends, squeezes, climbs and drops between levels), chambers along them and great caverns (tens of
## metres high and across: lobes at their own floor levels, ledges, boulder falls, pillars left standing, a rifted
## roof), a lake in a bowl of a cavern's floor, a shaft open to the sky over one (a skylight), a second way out
## somewhere else on the hill. All of it one field of air in the rock - `air(p)`: > 0 in a cave, m to its wall,
## roughly - PlanetShape.density's, with its carves: the voxels mesh it (CosmosVoxels), the walker, the camera, the
## bolts read it. Its shapes: tubes (a passage's stretch: wide or tall, its own flat floor) and blobs (a chamber's
## lobe, its floor), their union; then what stands in it (pillars, mounds: boulder falls, ledges' ramps). Organic:
## every point looked up is first moved sideways by a slow noise (the passages wind, the walls bulge - never a
## chain of balls), the walls in and out by another. Its mouths (and its skylights' tops) are real carves
## (PlanetShape._cave_dig): they break the ground's face - the heightfield's cut there.
## Thread-safe once made: only read.

const CELL := 16.0              # m: the lookup's cells (the voxels' coarse chunks too)
const WARP := 2.2               # m: a point's moved sideways by up to this
const ROUGH := 0.55             # m: the walls in and out by this (features ~5 m)
const FINE := 0.2               # m: and by this, finer (the walls only: floors stay walkable)
const COVER := 5.0              # m of rock at least over any of it
const DEEP := 20.0              # m of rock over a cell's top: the ground's face can't matter in it
const PASS_R := 2.7             # m: a passage's usual half-width
const FLOOR_K := 0.55           # a passage's floor this far (x its half-width) under its middle line
const BLOB_FLOOR := 0.35        # a chamber's floor this far (x its half-height) under its middle

## The kinds of cave by the world's type, its caves in turn: limestone on the temperate worlds ("karst"), ice
## caves on the ice worlds, lava tubes on the volcanic ones, dry rock on the moons - and crystal caves among them
## where the world has crystals.
const KINDS := {"ocean": ["karst"], "ice": ["ice", "crystal", "ice"], "volcanic": ["lava", "crystal", "lava"], "moon": ["crystal", "dry", "crystal"]}

var radius := 3000.0
var systems: Array = []         # the caves' own dictionaries (PlanetShape.caves), what grow added to each - below
var stats := {}                 # (what grow made: counts - tests, the patch notes)

# The air: tubes (0) and blobs (1).
var _t := PackedByteArray()
var _a := PackedVector3Array()      # a tube's start; a blob's middle
var _b := PackedVector3Array()      # a tube's end less its start; a blob's (half-width, half-height, floor under its middle - below 0)
var _u := PackedVector3Array()      # its up
var _p := PackedVector3Array()      # a tube's (half-width at its start, at its end, how tall x); a blob's: its clip's normal (air only past it, on the real position - ZERO: none) -
var _k := PackedFloat32Array()      # a tube's: 1 / its length squared; a clipped blob's: how far along that normal its clip is; its floor (x half-width under its line) in _fk
var _fk := PackedFloat32Array()
var _mid := PackedVector3Array()    # (round it, all of it - with the noise's reach)
var _reach := PackedFloat32Array()
var _sys := PackedInt32Array()      # (its system)
# What stands in the air: pillars (0) and mounds (1).
var _st := PackedByteArray()      # (2: a stalagmite - a cone up from the floor; 3: a stalactite - down from the roof)
var _sa := PackedVector3Array()     # its foot's middle
var _su := PackedVector3Array()
var _sp := PackedVector3Array()     # a pillar's (radius, height, -); a mound's (its flat top's radius, its height, its slope's run)
var _smid := PackedVector3Array()
var _sreach := PackedFloat32Array()
## The big dripstones' solids, by their cell (Vector3i, CELL m) - [a (3), b (3), radius]... planet-local capsules:
## CosmosVoxels' as it grows each cell's (CaveLook.place), main thread only - density (the walker, the bolts, the
## camera) reads them; the meshing never.
var drips := {}
var _hash := {}                     # Vector3i (CELL cells) -> PackedInt32Array [flags (1: deep), airs, air..., solid...]
var _warp := FastNoiseLite.new()
var _rough := FastNoiseLite.new()
var _fine := FastNoiseLite.new()


## The cave systems of `shape` (a PlanetShape - untyped: Morpheas's copy isn't one) under `sites` (each a cave's
## dictionary: mouth, way, under, seed, dry) - their mouths' carves given to the shape (_cave_dig), the rest here.
static func grow(shape: Variant, sites: Array, seed: int, type: String) -> PlanetCaves:
	var pc := PlanetCaves.new()
	pc.radius = float(shape.radius)
	pc._warp.seed = seed
	pc._warp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	pc._warp.frequency = 1.0 / 30.0
	pc._warp.fractal_type = FastNoiseLite.FRACTAL_NONE
	pc._rough.seed = seed + 5
	pc._rough.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	pc._rough.frequency = 1.0 / 5.5
	pc._rough.fractal_type = FastNoiseLite.FRACTAL_NONE
	pc._fine.seed = seed + 9
	pc._fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
	pc._fine.frequency = 0.55
	pc._fine.fractal_type = FastNoiseLite.FRACTAL_NONE
	var kinds: Array = KINDS.get(type, ["dry"])
	var land := 0
	for i in sites.size():
		var s: Dictionary = sites[i]
		if s.get("labyrinth", false):   # (the Labyrinth's great cavern: limestone, grown its own way)
			s["kind"] = "karst"
			s["system"] = i
			s["far"] = 330.0   # (its walls drawn from far off: its mouth seen across the valley - CosmosVoxels)
			var gl := Grower.new()
			gl.pc = pc
			gl.sh = shape
			gl.R = pc.radius
			gl.si = i
			gl.grow_cavern(s)
			pc.systems.append(s)
			continue
		s["kind"] = "karst" if bool(s["under"]) else str(kinds[land % kinds.size()])
		if not bool(s["under"]):
			land += 1
		s["system"] = i
		var g := Grower.new()
		g.pc = pc
		g.sh = shape
		g.R = pc.radius
		g.si = i
		g.grow(s)
		pc.systems.append(s)
	pc._index(shape)
	pc.stats = {"systems": pc.systems.size(), "tubes": pc._t.count(0), "blobs": pc._t.count(1), "solids": pc._st.size(), "cells": pc._hash.size()}
	return pc


## How many shapes of air it's made of.
func count() -> int:
	return _t.size()


# --- The field ----------------------------------------------------------------------------

## `p` (planet-local) moved sideways by the slow noise: where the shapes are looked up.
func warped(p: Vector3) -> Vector3:
	var w := Vector3(_warp.get_noise_3dv(p), _warp.get_noise_3d(p.y + 31.7, p.z - 12.3, p.x + 5.1), _warp.get_noise_3d(p.z - 47.1, p.x + 19.9, p.y + 77.7)) * WARP
	var u := p.normalized()
	return p + w - u * w.dot(u)   # (sideways only: floors stay level, a lake's water flat)


## Where a point of the plan (`a`: a passage's middle line, a chamber's middle) really is: the point the noise moves onto it.
func unwarped(a: Vector3) -> Vector3:
	var p := a
	for i in 4:
		p = a - (warped(p) - p)
	return p


## Any of the caves near planet-local `p` (in its lookup's cell)?
func near(p: Vector3) -> bool:
	return _hash.has(Vector3i((p / CELL).floor()))


## All of `p`'s cell deep under the ground (its face can't matter there: no height looked up).
func deep(p: Vector3) -> bool:
	var c = _hash.get(Vector3i((p / CELL).floor()))
	return c != null and (c as PackedInt32Array)[0] == 1


## The caves' air at planet-local `p`: > 0 in a cave (m to its wall, roughly), < 0 in the rock; -INF far from any.
## `cand`: a chunk's own shapes (shapes_in - a worker's), else its cell's.
func air(p: Vector3, cand: Variant = null) -> float:
	var l: PackedInt32Array
	if cand != null:
		l = cand
	else:
		var c = _hash.get(Vector3i((p / CELL).floor()))
		if c == null:
			return -INF
		l = c
	var na := l[1]
	if na == 0:
		return -1000.0
	var q := warped(p)
	var best := -1000.0
	var best_clip := INF   # (the leading shape's clip, if it has one)
	var floor_led := false
	var tube_led := false
	var in_tube := false   # (in a passage - whatever's widest here)
	for i in range(2, 2 + na):
		var k := l[i]
		var rr := _reach[k]
		if q.distance_squared_to(_mid[k]) > rr * rr:
			continue
		var f: float
		var fl: float
		var clip := INF
		var up := _u[k]
		if _t[k] == 0:
			var ba := _b[k]
			var pa := q - _a[k]
			var h := clampf(pa.dot(ba) * _k[k], 0.0, 1.0)
			var d := pa - ba * h
			var par := _p[k]
			var v := d.dot(up)
			var r := par.x + (par.y - par.x) * h
			var hv2 := (d - up * v).length_squared()
			var vs := v / par.z if v > 0.0 else v   # (how tall: its roof's side only)
			f = r - sqrt(hv2 + vs * vs)
			fl = v + r * _fk[k]
		else:
			var d := q - _a[k]
			var par := _b[k]
			var v := d.dot(up)
			var hx2 := (d - up * v).length_squared()
			var k0 := sqrt(hx2 / (par.x * par.x) + v * v / (par.y * par.y))
			if k0 < 0.001:
				f = minf(par.x, par.y)
			else:
				var k1 := sqrt(hx2 / (par.x * par.x * par.x * par.x) + v * v / (par.y * par.y * par.y * par.y))
				f = k0 * (1.0 - k0) / k1
			if _p[k] != Vector3.ZERO:   # (clipped: no air before the plane - the Labyrinth's dome stops at its cliff; on `p`, not
				clip = p.dot(_p[k]) - _k[k]   # warped: just where the terrain shader cuts the ground - PlanetShape.lab_clip)
				f = minf(f, clip)
			fl = v - par.z
		var on_floor := fl < f
		if on_floor:
			f = fl
		if f > 0.0 and _t[k] == 0 and _fk[k] < 50.0:
			in_tube = true
		if f > best:
			best = f
			floor_led = on_floor
			tube_led = _t[k] == 0
			best_clip = clip
	if best < -3.0:
		return best
	var rg := _rough.get_noise_3dv(p)
	if floor_led:
		best += rg * ROUGH * 0.45
	else:
		best += rg * ROUGH * (1.0 if tube_led else 1.7)
		if tube_led:
			best += _fine.get_noise_3dv(p) * FINE
	best = minf(best, best_clip)   # (a clip's plane hard, after the walls' roughness: no rough fringe of air past it - a film under the meadow's edge, too thin to mesh, seen through)
	if in_tube:
		return best   # (a passage goes on through what stands in a chamber - its scree, a ledge's ramp: never blocked by it)
	for i in range(2 + na, l.size()):
		var k := l[i]
		var rr := _sreach[k]
		if q.distance_squared_to(_smid[k]) > rr * rr:
			continue
		var d := q - _sa[k]
		var up := _su[k]
		var v := d.dot(up)
		var par := _sp[k]
		var dh := (d - up * v).length()
		if _st[k] == 0:   # (a pillar: wider at its foot and under the roof)
			var t := clampf(v / par.y, 0.0, 1.0) * 2.0 - 1.0
			var s := dh - par.x * (1.0 + 1.1 * t * t * t * t) + rg * 0.5
			if s < best:
				best = s
		elif _st[k] >= 2:   # (a giant dripstone: a cone along its axis, from its root in the rock to its point)
			var t := clampf(v / par.y, 0.0, 1.0)
			var s := maxf(dh - (par.x * pow(1.0 - t, 1.4) + 0.15) + rg * 0.3 * par.x * 0.25, v - par.y)
			if s < best:
				best = s
		elif v > -2.5:   # (a mound: the floor raised - a boulder fall, a ledge and its ramp)
			var t := clampf(1.0 - (dh - par.x) / par.z, 0.0, 1.0)
			var top := par.y * t * t * (3.0 - 2.0 * t)
			var s := (v - top) * 0.8 + _rough.get_noise_3d(p.x * 2.1, p.y * 2.1, p.z * 2.1) * 0.5 * minf(top, 1.0)
			if s < best:
				best = s
	return best


## (Main thread) A cell's big dripstones set (CosmosVoxels: its solids, or none - empty).
func set_drips(key: Vector3i, sol: PackedFloat32Array) -> void:
	if sol.is_empty():
		drips.erase(key)
	else:
		drips[key] = sol
	_dc_key = Vector3i(1 << 30, 0, 0)


var _dc_key := Vector3i(1 << 30, 0, 0)   # (the last looked-up cell's: its and its neighbours' dripstones, together)
var _dc := PackedFloat32Array()

## (Main thread) The big dripstones at `p`: < 0 in one (m to its skin), else a large number.
func drip(p: Vector3) -> float:
	if drips.is_empty():
		return 1000.0
	var c := Vector3i((p / CELL).floor())
	if c != _dc_key:
		_dc_key = c
		_dc = PackedFloat32Array()
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var l = drips.get(c + Vector3i(dx, dy, dz))
					if l != null:
						_dc.append_array(l)
	var best := 1000.0
	var b := _dc
	for i in range(0, b.size(), 7):
		var a := Vector3(b[i], b[i + 1], b[i + 2])
		var ab := Vector3(b[i + 3], b[i + 4], b[i + 5]) - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t) - b[i + 6])
	return best


## (A worker's) The shapes that can reach the box at `o`, `size` m a side - `air`'s `cand`.
func shapes_in(o: Vector3, size: float) -> PackedInt32Array:
	var lo := ((o - Vector3.ONE * 2.0) / CELL).floor()
	var hi := ((o + Vector3.ONE * (size + 2.0)) / CELL).floor()
	var airs := {}
	var solids := {}
	var all_deep := true
	var any := false
	for x in range(int(lo.x), int(hi.x) + 1):
		for y in range(int(lo.y), int(hi.y) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				var c = _hash.get(Vector3i(x, y, z))
				if c == null:
					continue
				any = true
				var l: PackedInt32Array = c
				if l[0] != 1:
					all_deep = false
				for i in range(2, 2 + l[1]):
					airs[l[i]] = true
				for i in range(2 + l[1], l.size()):
					solids[l[i]] = true
	var out := PackedInt32Array([1 if any and all_deep else 0, 0])
	var mid := o + Vector3.ONE * size * 0.5
	var half := size * 0.5 + 2.0
	for k: int in airs:
		if _box_gap(_mid[k], mid, half) < _reach[k]:
			out.append(k)
	out[1] = out.size() - 2
	for k: int in solids:
		if _box_gap(_smid[k], mid, half) < _sreach[k]:
			out.append(k)
	return out


## Whether a wall of the caves can cross the box at `o`, `size` m a side (`l`: its shapes - a cell's, shapes_in's):
## 0 no (all rock, or all a cavern's air), 1 a passage's (or what stands in a cavern: meshed fine), 2 a cavern's alone.
func crossed(o: Vector3, size: float, l: PackedInt32Array) -> int:
	var mid := o + Vector3.ONE * size * 0.5
	var half := size * 0.5
	var blob := false
	for i in range(2, 2 + l[1]):
		var k := l[i]
		if _t[k] == 0 and _fk[k] < 50.0:   # (a passage; a shaft, a roof's rift count as the cavern's own)
			var par := _p[k]
			var gap := minf(_box_gap(_a[k], mid, half), minf(_box_gap(_a[k] + _b[k] * 0.5, mid, half), _box_gap(_a[k] + _b[k], mid, half)))
			if gap < maxf(par.x, par.y) * maxf(par.z, 1.0) + WARP + ROUGH + FINE + 1.2:
				return 1
		elif _box_gap(_mid[k], mid, half) < _reach[k] + WARP:
			blob = true
	if not blob:
		return 0
	for i in range(2 + l[1], l.size()):
		if _box_gap(_smid[l[i]], mid, half) < _sreach[l[i]] + WARP:
			return 2   # (a pillar, a mound in it)
	var lo := INF
	var hi := -INF
	for x in 3:
		for y in 3:
			for z in 3:
				var f := air(o + Vector3(x, y, z) * half, l)
				lo = minf(lo, f)
				hi = maxf(hi, f)
	if lo > 2.5 or hi < -(half + WARP + 2.0):
		return 0
	return 2


static func _box_gap(p: Vector3, mid: Vector3, half: float) -> float:
	var d := (p - mid).abs() - Vector3.ONE * half
	return Vector3(maxf(d.x, 0.0), maxf(d.y, 0.0), maxf(d.z, 0.0)).length()


## The cells (CELL m, by their key) of system `si` that its walls cross: x, y, z, how they're meshed (1 fine - a
## passage in it; 2 coarse - a cavern's alone) - CosmosVoxels' chunks.
func cells_of(si: int) -> PackedInt32Array:
	return systems[si]["cells"]


# --- Made -----------------------------------------------------------------------------------

func _tube(a: Vector3, b: Vector3, ra: float, rb: float, tall: float, floor_k: float, si: int) -> void:
	var ba := b - a
	if ba.length_squared() < 0.0001:
		return
	_t.append(0)
	_a.append(a)
	_b.append(ba)
	_u.append(((a + b) * 0.5).normalized())
	_p.append(Vector3(ra, rb, tall))
	_k.append(1.0 / ba.length_squared())
	_fk.append(floor_k)
	_mid.append(a + ba * 0.5)
	_reach.append(ba.length() * 0.5 + maxf(ra, rb) * maxf(tall, 1.0) + ROUGH + FINE + 0.6)
	_sys.append(si)


func _blob(c: Vector3, rh: float, rv: float, floor_v: float, si: int) -> void:
	_t.append(1)
	_a.append(c)
	_b.append(Vector3(rh, rv, floor_v))
	_u.append(c.normalized())
	_p.append(Vector3.ZERO)
	_k.append(0.0)
	_fk.append(0.0)
	_mid.append(c)
	_reach.append(maxf(rh, rv) + ROUGH * 1.7 + 0.6)
	_sys.append(si)


func _pillar(foot: Vector3, r: float, h: float) -> void:
	_st.append(0)
	_sa.append(foot)
	_su.append(foot.normalized())
	_sp.append(Vector3(r, h, 0.0))
	_smid.append(foot + foot.normalized() * h * 0.5)
	_sreach.append(h * 0.5 + r * 2.2 + 1.5)


## A giant dripstone: a cone `h` m long from its root `foot` along `axis` (up: a stalagmite; down: a stalactite), `r` round at its root.
func _cone(foot: Vector3, axis: Vector3, r: float, h: float, down: bool) -> void:
	_st.append(3 if down else 2)
	_sa.append(foot)
	_su.append(axis)
	_sp.append(Vector3(r, h, 0.0))
	_smid.append(foot + axis * h * 0.5)
	_sreach.append(h * 0.5 + r + 2.0)


func _mound(foot: Vector3, flat: float, h: float, run: float) -> void:
	_st.append(1)
	_sa.append(foot)
	_su.append(foot.normalized())
	_sp.append(Vector3(flat, h, maxf(run, 0.5)))
	_smid.append(foot + foot.normalized() * h * 0.5)
	_sreach.append(maxf(flat + run, h) + 3.0)


## The lookup made: each shape into the cells its reach touches (the noise's reach more); each cell deep or not;
## each system's cells its walls cross, fine or coarse; its bounds.
func _index(shape: Variant) -> void:
	var cells := {}   # key -> [airs: Array, solids: Array]
	for k in _t.size():
		_into(cells, _mid[k], _reach[k] + WARP + 0.5, k, 0)
	for k in _st.size():
		_into(cells, _smid[k], _sreach[k] + WARP + 0.5, k, 1)
	for key: Vector3i in cells:
		var e: Array = cells[key]
		var l := PackedInt32Array([0, (e[0] as Array).size()])
		for k: int in e[0]:
			l.append(k)
		for k: int in e[1]:
			l.append(k)
		_hash[key] = l
	var per: Array = []
	var lo: Array = []
	var hi: Array = []
	for s in systems:
		per.append([])
		lo.append(Vector3.ONE * INF)
		hi.append(-Vector3.ONE * INF)
	var half_diag := CELL * 0.87
	for key: Vector3i in _hash:
		var l: PackedInt32Array = _hash[key]
		var c := (Vector3(key) + Vector3.ONE * 0.5) * CELL
		var g: float = radius + _ground(shape, c.normalized()) if shape != null else -INF
		if g - (c.length() + half_diag) > DEEP:
			l[0] = 1
			_hash[key] = l
		if l[1] == 0:
			continue
		var how := crossed(Vector3(key) * CELL, CELL, l)
		if how == 0:
			continue   # (all rock, or all air: no wall crosses it)
		var si := _sys[l[2]]
		if si >= systems.size():
			continue
		(per[si] as Array).append_array([key.x, key.y, key.z, how])
		lo[si] = (lo[si] as Vector3).min(c)
		hi[si] = (hi[si] as Vector3).max(c)
	for i in systems.size():
		systems[i]["cells"] = PackedInt32Array(per[i] as Array)
		var mid: Vector3 = ((lo[i] as Vector3) + (hi[i] as Vector3)) * 0.5 if (per[i] as Array).size() > 0 else systems[i]["mouth"]
		systems[i]["bound"] = [mid, ((hi[i] as Vector3) - mid).length() + CELL if (per[i] as Array).size() > 0 else 0.0]


func _into(cells: Dictionary, mid: Vector3, reach: float, k: int, which: int) -> void:
	var lo := ((mid - Vector3.ONE * reach) / CELL).floor()
	var hi := ((mid + Vector3.ONE * reach) / CELL).floor()
	for x in range(int(lo.x), int(hi.x) + 1):
		for y in range(int(lo.y), int(hi.y) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				var key := Vector3i(x, y, z)
				if _box_gap(mid, (Vector3(key) + Vector3.ONE * 0.5) * CELL, CELL * 0.5) > reach:
					continue
				if not cells.has(key):
					cells[key] = [[], []]
				(cells[key][which] as Array).append(k)


## The ground over direction `d` as the caves are made (the noises', its lakes' and rivers' beds cut in: before the
## towns level theirs).
static func _ground(shape: Variant, d: Vector3) -> float:
	var h: float = shape.raw_height(d)
	var wt: Variant = shape.water
	if wt != null:
		h = wt.carve(d, h)
	return h


# --- A system grown -------------------------------------------------------------------------

## One system's growing: its plan in the rock under its mouth, checked against the ground over it as it goes.
## What it leaves in the cave's dictionary: kind; chambers [[a point 2 m over its floor's middle, its reach]...]
## and `deepest` (as the old caves': the dead, the chest); rooms [{c (its floor's middle), up, rh, rv, floor (m
## above the radius), cls (small / medium / great / hall), node}]; great (rooms' indices); nodes (points) and
## edges [[node, node, PackedVector3Array - its middle line]] (all of it joined to node 0: the entry's end);
## trunk (the nodes of its main way in turn); lakes [{c (its water's middle), up, r, kind}]; skylights [{top,
## foot, r}]; exits [{mouth, way}]; pillars / mounds (their feet: nothing put on them).
class Grower:
	var pc: PlanetCaves
	var sh: Variant
	var R := 0.0
	var si := 0
	var rng := RandomNumberGenerator.new()
	var cave: Dictionary
	var kind := "karst"
	var floor_min := -INF        # (m above the radius: no floor under this - a sea world's caves kept dry)
	var nodes: Array = []        # planet-local points (a passage's middle line's end; a chamber's floor's middle)
	var edges: Array = []
	var rooms: Array = []
	var node_room := {}          # node -> its room's index
	var wide := 1.0              # (its passages' width x: lava tubes wider)

	func alt(p: Vector3) -> float:
		return p.length() - R

	func tan_of(v: Vector3, u: Vector3) -> Vector3:
		var t := v - u * v.dot(u)
		return t.normalized() if t.length() > 0.0001 else u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()

	## `p` moved `dist` m along `dir` (the ground's way), set `a` m above the radius.
	func at(p: Vector3, dir: Vector3, dist: float, a: float) -> Vector3:
		return (p.normalized() * R + dir * dist).normalized() * (R + a)

	func ground(p: Vector3) -> float:
		return PlanetCaves._ground(sh, p.normalized())

	## The lowest ground over a round patch `r` m wide over `p`.
	func ground_min(p: Vector3, r: float) -> float:
		var u := p.normalized()
		var t1 := tan_of(Vector3.UP, u)
		var g := ground(p)
		for ring in [0.55, 1.05]:
			for k in 8:
				g = minf(g, ground(at(p, t1.rotated(u, k * TAU / 8.0 + ring), r * ring, 0.0)))
		return g

	func grow(c: Dictionary) -> void:
		cave = c
		kind = str(c["kind"])
		rng.seed = hash(int(c["seed"]) * 31 + 7)
		var under: bool = c["under"]
		var dry: float = c["dry"]
		floor_min = dry - R + 3.0 if dry > -INF else -INF
		wide = 1.25 if kind == "lava" else 1.0
		var mouth: Vector3 = c["mouth"]
		# Its entry: carves in from the mouth - level at first, then down till there's rock enough over it.
		var p := mouth
		var dir: Vector3 = c["way"]
		var r := 2.8
		var went := 0.0
		var pitch := 0.0
		var f := dir
		while went < 70.0:
			var u := p.normalized()
			var gh := ground(p)
			var depth := R + gh - p.length()
			if went > 12.0 and depth >= r + COVER + 1.0:
				break
			var want := -0.45 if went > 10.0 else 0.0
			if p.length() - r < dry:
				want = 0.2
			pitch = lerpf(pitch, want, 0.25)
			f = tan_of(dir, u).rotated(u, rng.randfn(0.0, 0.05))
			dir = f
			p += (f * cos(pitch) + u * sin(pitch)) * (r * 0.55)
			sh._cave_dig(p, r, gh)
			went += r * 0.55
		var u0 := p.normalized()
		var start := p - u0 * (r * (1.0 - FLOOR_K))   # (its floor the entry's: the carve's bottom)
		nodes.append(start)
		var trunk: Array = [0]
		# Its main way: chambers in turn, deeper and further in - one of them a great cavern, the last a hall.
		var n_trunk := 3 if under else rng.randi_range(5, 7)
		var great_at := 1 if under else rng.randi_range(1, 2)
		var great2 := great_at + 3 if not under and n_trunk >= 6 and rng.randf() < 0.6 else -1
		var head := tan_of(f, u0)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var last := 0
		for i in n_trunk:
			var cls := "medium"
			if i == great_at or i == great2:
				cls = "great" if not under else "medium"
			elif i == n_trunk - 1:
				cls = "hall"
			elif rng.randf() < 0.45:
				cls = "small"
			var got := -1
			for attempt in 14:
				var turn := side * rng.randf_range(0.2, 0.95) + (attempt / 2) * 0.45 * (1.0 if attempt % 2 == 0 else -1.0)
				got = _room_from(last, head.rotated(nodes[last].normalized(), turn), cls, rng.randf_range(5.0, 15.0), attempt)
				if got >= 0:
					break
				if attempt == 7 and cls == "great":
					cls = "medium"   # (no room for it here)
			if got < 0:
				break
			head = tan_of((nodes[got] as Vector3) - (nodes[last] as Vector3), (nodes[got] as Vector3).normalized())
			side = -side if rng.randf() < 0.7 else side
			trunk.append(got)
			last = got
		if rooms.is_empty():   # (rock too thin all round: a pocket at the entry's end at least)
			var c0 := start + u0 * 0.3
			_add_room(c0 + f * 5.0, 5.0, 3.2, "hall", 0, nodes.size())
			nodes.append(c0 + f * 5.0)
			_edge(0, nodes.size() - 1, _route(start, at(start, f, 3.0, alt(start)), 2.4, 0))
			trunk.append(nodes.size() - 1)
		# The great cavern there must be: none fitted along the main way - one off its side, wherever the rock's deep enough.
		if not under and not rooms.any(func(rm): return rm["cls"] == "great"):
			for ti in range(trunk.size() - 1, 0, -1):
				var made := -1
				for attempt in 10:
					made = _room_from(trunk[ti], tan_of(Vector3.UP, (nodes[trunk[ti]] as Vector3).normalized()).rotated((nodes[trunk[ti]] as Vector3).normalized(), rng.randf() * TAU), "great", rng.randf_range(4.0, 14.0), attempt)
					if made >= 0:
						break
				if made >= 0:
					break
		# Side ways: loops round its main way, dead ends, a second way out.
		if not under:
			var loops := rng.randi_range(1, 2)
			for k in loops:
				if trunk.size() >= 4:
					var i0 := rng.randi_range(1, trunk.size() - 3)
					_loop(trunk[i0], trunk[i0 + 2])
			for k in rng.randi_range(2, 4):
				_dead_end(trunk[rng.randi_range(1, trunk.size() - 1)])
			_second_exit(trunk)
		else:
			_dead_end(trunk[trunk.size() - 1])
		for ri in rooms.size():
			_dress(ri)
		# What the old caves kept: chambers and the deepest (the hall at the main way's end).
		var chambers: Array = []
		var great: Array = []
		var deepest := 0
		for k in rooms.size():
			var rm: Dictionary = rooms[k]
			var at_c: Vector3 = pc.unwarped((rm["c"] as Vector3) + (rm["up"] as Vector3) * 2.0)
			chambers.append([at_c, float(rm["rh"]) * 0.8])
			if rm["cls"] == "great":
				great.append(k)
			if int(rm["node"]) == int(trunk[trunk.size() - 1]):
				deepest = k
		cave["chambers"] = chambers
		cave["deepest"] = deepest
		cave["rooms"] = rooms
		cave["great"] = great
		cave["nodes"] = nodes
		cave["edges"] = edges
		cave["trunk"] = trunk
		if not cave.has("lakes"):
			cave["lakes"] = []
		if not cave.has("skylights"):
			cave["skylights"] = []
		if not cave.has("exits"):
			cave["exits"] = []

	## The Labyrinth's great cavern (PlanetShape._labyrinth_at - `c["hall"]`): one dome, its floor level with the
	## mountain's foot, out through the cliff (its mouth), a way on from its back down to the maze's doorway; giant
	## stalagmites on its floor and stalactites from its roof (the way across from its mouth to the way on kept clear),
	## a few columns where they've met. Nothing else of a cave's (no chambers: none of a cave's dead or its chest).
	func grow_cavern(c: Dictionary) -> void:
		cave = c
		kind = str(c["kind"])
		rng.seed = hash(int(c["seed"]) * 31 + 7)
		var H: Dictionary = c["hall"]
		var d: Vector3 = H["d"]
		var way: Vector3 = H["way"]
		var side: Vector3 = H["side"]
		var hf: float = H["hf"]
		var xc: float = H["xc"]
		var rh: float = H["rh"]
		var rv: float = H["rv"]
		var mid: float = H["mid"]
		var face: float = H["face"]
		var pt := func(x: float, s: float, a: float) -> Vector3: return (d * R + way * x + side * s).normalized() * (R + a)
		var ctr: Vector3 = pt.call(xc, 0.0, hf + mid)
		pc._blob(ctr, rh, rv, -mid, si)
		var clip := PlanetShape.lab_clip(d, way, hf, R)   # (its air only from the cliff's foot in, its floor ramping up to the
		pc._p[pc._p.size() - 1] = Vector3(clip.x, clip.y, clip.z)   # meadow: none out over the meadow in front - the ground
		pc._k[pc._k.size() - 1] = clip.w   # there whole, you standing on it - and no air under its edge)
		# The way on: from its back wall, narrowing, to the maze's doorway (its floor down to the maze's if it's lower).
		var x0 := xc + rh - 12.0
		var x1: float = float(H["x_door"]) + 0.6
		var f1: float = H["door_floor"]
		var n := 4
		for i in n:
			var ta := float(i) / n
			var tb := float(i + 1) / n
			var ra := lerpf(8.5, 4.0, ta)
			var rb := lerpf(8.5, 4.0, tb)
			pc._tube(pt.call(lerpf(x0, x1, ta), 0.0, lerpf(hf, f1, ta) + ra * FLOOR_K), pt.call(lerpf(x0, x1, tb), 0.0, lerpf(hf, f1, tb) + rb * FLOOR_K), ra, rb, 1.5, FLOOR_K, si)
		var roof := func(x: float, s: float) -> float:   # (its dome's roof over its floor at (x, s) - 0 past its wall)
			var q := (Vector2(x - xc, s).length()) / rh
			return mid + rv * sqrt(maxf(1.0 - q * q, 0.0)) if q < 1.0 else 0.0
		var clear := func(x: float, s: float, r: float) -> bool:   # (off the way across - mouth to way on - and its mouth)
			return absf(s) > 12.0 + r and x > face + 4.0 + r
		var taken: Array = []
		var free := func(x: float, s: float, r: float) -> bool:
			for t: Vector3 in taken:
				if Vector2(x - t.x, s - t.y).length() < r + t.z + 3.0:
					return false
			return true
		var mites := 0
		for k in 90:   # (stalagmites: up to 26 m, wide at the foot)
			if mites >= 18:
				break
			var a := rng.randf() * TAU
			var rr := rh * sqrt(rng.randf_range(0.04, 0.8))
			var x := xc + cos(a) * rr
			var s := sin(a) * rr
			var hgt := rng.randf_range(4.0, 26.0) * (0.6 + 0.4 * rr / rh)
			var r := hgt * rng.randf_range(0.17, 0.26) + 0.8
			if not clear.call(x, s, r) or not free.call(x, s, r) or roof.call(x, s) < hgt + 8.0:
				continue
			pc._cone(pt.call(x, s, hf - 2.0), (pt.call(x, s, hf) as Vector3).normalized(), r * 1.08, hgt + 2.0, false)
			taken.append(Vector3(x, s, r))
			mites += 1
		var tites := 0
		for k in 160:   # (stalactites: from its roof, the longest near its crown - their points kept well over the floor)
			if tites >= 34:
				break
			var a := rng.randf() * TAU
			var rr := rh * sqrt(rng.randf_range(0.0, 0.72))
			var x := xc + cos(a) * rr
			var s := sin(a) * rr
			if x < face + 10.0:
				continue   # (not over its mouth: no rock there)
			var top: float = roof.call(x, s)
			var len := minf(rng.randf_range(6.0, 34.0) * (1.0 - 0.5 * rr / rh), top - 12.0)
			if len < 4.0:
				continue
			var r := len * rng.randf_range(0.13, 0.2) + 0.7
			var up: Vector3 = (pt.call(x, s, hf) as Vector3).normalized()
			pc._cone(pt.call(x, s, hf + top + 3.0), -up, r * 1.1, len + 3.0, true)
			tites += 1
		var reach := 0
		for k in 400:   # (and a few great ones: from its high roof down almost to its floor - off the way across, clear of the rest)
			if reach >= 6:
				break
			var a := rng.randf() * TAU
			var rr := rh * sqrt(rng.randf_range(0.04, 0.62))
			var x := xc + cos(a) * rr
			var s := sin(a) * rr
			var top: float = roof.call(x, s)
			var r := rng.randf_range(3.0, 4.6)
			if x < face + 10.0 or top < 26.0 or not clear.call(x, s, r) or not free.call(x, s, r):
				continue
			var up: Vector3 = (pt.call(x, s, hf) as Vector3).normalized()
			var len := top - rng.randf_range(1.6, 3.2)   # (its point a man's height or less off the floor)
			pc._cone(pt.call(x, s, hf + top + 3.0), -up, r, len + 3.0, true)
			taken.append(Vector3(x, s, r))
			reach += 1
			tites += 1
		for k in 40:   # (columns: where the two have met - a few, by its walls)
			if (cave.get("columns", 0) as int) >= 3:
				break
			var a := rng.randf() * TAU
			var rr := rh * rng.randf_range(0.55, 0.78)
			var x := xc + cos(a) * rr
			var s := sin(a) * rr
			var pr := rng.randf_range(2.6, 4.2)
			if not clear.call(x, s, pr * 2.0) or not free.call(x, s, pr * 2.0):
				continue
			var h: float = roof.call(x, s)
			if h < 12.0:
				continue
			pc._pillar(pt.call(x, s, hf - 1.0), pr, h + 3.0)
			taken.append(Vector3(x, s, pr * 2.0))
			cave["columns"] = int(cave.get("columns", 0)) + 1
		nodes.append(pt.call(xc, 0.0, hf))
		cave["chambers"] = []
		cave["deepest"] = 0
		cave["rooms"] = []
		cave["great"] = []
		cave["nodes"] = nodes
		cave["edges"] = []
		cave["trunk"] = [0]
		cave["lakes"] = []
		cave["skylights"] = []
		cave["exits"] = []
		cave["giants"] = [mites, tites, reach]   # (stalagmites, stalactites - of them the great ones, down almost to the floor)

	## A room of class `cls` grown from node `from` along `dir`, `drop` m lower if the rock allows, the passage to
	## it made: its node, or -1 (no rock for it there).
	func _room_from(from: int, dir: Vector3, cls: String, drop: float, attempt: int) -> int:
		var a: Vector3 = nodes[from]
		var rh := 0.0
		var rv := 0.0
		match cls:
			"great":
				rh = rng.randf_range(31.0, 47.0)
				rv = rng.randf_range(17.0, 27.0)
			"hall":
				rh = rng.randf_range(13.0, 19.0)
				rv = rng.randf_range(8.0, 12.0)
			"medium":
				rh = rng.randf_range(9.0, 14.0)
				rv = rng.randf_range(6.0, 9.0)
			_:
				rh = rng.randf_range(5.0, 8.0)
				rv = rng.randf_range(3.6, 5.0)
		var from_rh := float(rooms[node_room[from]]["rh"]) if node_room.has(from) else 0.0
		var from_floor := float(rooms[node_room[from]]["floor"]) if node_room.has(from) else alt(a) - PASS_R * FLOOR_K
		var run := rng.randf_range(24.0, 48.0) + attempt * 3.0   # (wall to wall)
		var dist := from_rh * 0.85 + run + rh * 0.85
		var c := at(a, dir, dist, 0.0)
		for rm: Dictionary in rooms:   # (clear of what's there)
			if ((rm["c"] as Vector3).normalized() * R).distance_to(c.normalized() * R) < rh + float(rm["rh"]) + 8.0:
				return -1
		if ((cave["mouth"] as Vector3).normalized() * R).distance_to(c.normalized() * R) < rh + 12.0:
			return -1
		var gmin := ground_min(c, rh)
		var high := rv * (1.0 + BLOB_FLOOR)                  # (its floor to its roof's top)
		var fl := from_floor - drop
		fl = maxf(fl, from_floor - run * 0.5)                 # (no steeper than a walk down)
		fl = maxf(fl, floor_min)
		if cls == "great":   # (as deep as it takes for all its height, if the way down allows)
			fl = minf(fl, gmin - PlanetCaves.COVER - 2.0 - high)
			fl = maxf(maxf(fl, from_floor - run * 0.6), floor_min)
		var room_top := gmin - PlanetCaves.COVER - 1.5
		if fl + high > room_top:
			var low := 12.0 if cls == "great" else (6.5 if cls == "hall" else 4.2)
			var fits := room_top - fl
			if fits < low:
				fl = room_top - low   # (lower still, if the way down allows)
				if fl < floor_min or fl < from_floor - run * 0.62:
					return -1
				fits = low
			rv = fits / (1.0 + BLOB_FLOOR)
		if fl > from_floor + run * 0.45:
			return -1
		var fc := c.normalized() * (R + fl)
		# The passage: from the wall it leaves (a chamber's: by its floor) to this one's wall - a great cavern's high on it, a ledge.
		var u_a := a.normalized()
		var r0 := PASS_R * wide * rng.randf_range(0.85, 1.15)
		var out_pt := at(a, dir, from_rh * 0.8, from_floor + r0 * FLOOR_K) if from_rh > 0.0 else a
		var back := tan_of(a - c, c.normalized())
		var ledge := 0.0
		if cls == "great":
			ledge = clampf(minf(from_floor - fl, rv * 0.75), 0.0, 13.0)
			if ledge < 3.0:
				ledge = 0.0
		var in_pt := at(fc, back, rh * 0.8, fl + ledge + r0 * FLOOR_K)
		var route := _route(out_pt, in_pt, r0, rng.randi_range(0, 3) if cls != "great" else 0)
		if route.is_empty():
			return -1
		var ni := nodes.size()
		nodes.append(fc)
		_add_room(fc, rh, rv, cls, ledge, ni, back)
		if ledge <= 0.0:
			(rooms[node_room[ni]]["doors"] as Array).append(in_pt)
		if from_rh > 0.0:   # (across its chamber's floor to the wall it leaves by)
			(rooms[node_room[from]]["doors"] as Array).append(out_pt)
			route.insert(0, [at(a, dir, from_rh * 0.4, from_floor + r0 * FLOOR_K), r0, 1.0])
		route.append([at(fc, back, rh * 0.45, fl + ledge + r0 * FLOOR_K), r0, 1.0])
		_edge(from, ni, route)
		return ni

	## A passage's line from `a` to `b` (its middle line's points: [point, half-width, how tall]), winding, its
	## width changing - `style` 1 a squeeze on the way (narrow and tall), 2 a rift (tall), 3 a low wide stretch -
	## kept under the ground (lowered where the rock's thin): [] if it can't be.
	func _route(a: Vector3, b: Vector3, r0: float, style: int) -> Array:
		var len := a.distance_to(b)
		var n := maxi(int(ceil(len / 4.0)), 2)
		var u := ((a + b) * 0.5).normalized()
		var along := tan_of(b - a, u)
		var across := along.cross(u)
		var a1 := minf(len * 0.13, 9.0) * rng.randf_range(0.5, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		var a2 := minf(len * 0.06, 4.0) * rng.randf_range(0.4, 1.0)
		var ph := rng.randf() * TAU
		var f2 := rng.randf_range(2.0, 3.5)
		var bob := rng.randf_range(0.0, 1.2)
		var ts := rng.randf_range(0.25, 0.6)
		var tw := clampf(8.0 / len, 0.08, 0.3)
		var out: Array = []
		var aa := alt(a)
		var ab := alt(b)
		for i in n + 1:
			var t := float(i) / n
			var env := sin(t * PI)
			var p := a.lerp(b, t) + across * env * (a1 * sin(t * PI) + a2 * sin(t * TAU * f2 + ph))
			var st := t * t * (3.0 - 2.0 * t)
			var want := lerpf(aa, ab, st) + env * bob * sin(t * TAU * 1.5 + ph)
			var r := r0 * (1.0 + 0.22 * sin(t * TAU * 2.3 + ph * 1.7))
			var tall := 1.0
			var in_style := smoothstep(ts - 0.05, ts + 0.03, t) * (1.0 - smoothstep(ts + tw - 0.03, ts + tw + 0.05, t))
			match style:
				1:
					r = lerpf(r, 1.35, in_style)
					tall = lerpf(1.0, 2.1, in_style)
				2:
					r = lerpf(r, 1.9, in_style)
					tall = lerpf(1.0, 3.0, in_style)
				3:
					r = lerpf(r, 3.6 * wide, in_style)
					tall = lerpf(1.0, 0.72, in_style)
			var g := ground(p)
			var top := g - PlanetCaves.COVER - r * tall - PlanetCaves.ROUGH
			if want > top:
				if i == 0 or i == n:
					if want > top + 2.0:
						return []
				else:
					want = top
			if want - r * FLOOR_K < floor_min - 0.5 and i > 0 and i < n:
				return []
			out.append([p.normalized() * (R + want), r, tall])
		for i in range(1, out.size()):   # (no wall of a step in it: a walk, a scramble at most)
			var d: Vector3 = out[i][0] - out[i - 1][0]
			var rise := absf(alt(out[i][0]) - alt(out[i - 1][0]))
			if rise > d.length() * 0.8 and rise > 2.5:
				return []
		return out

	## The passage `route` made (its tubes) between nodes `i` and `j`.
	func _edge(i: int, j: int, route: Array, floor_k := PlanetCaves.FLOOR_K) -> void:
		var line := PackedVector3Array()
		for k in route.size():
			line.append(route[k][0])
			if k > 0:
				pc._tube(route[k - 1][0], route[k][0], float(route[k - 1][1]), float(route[k][1]), (float(route[k - 1][2]) + float(route[k][2])) * 0.5, floor_k, si)
		edges.append([i, j, line])

	## A chamber at `fc` (its floor's middle): its main hollow, its lobes at their own floors, and - a great
	## cavern's, a hall's - pillars, boulder falls, a rifted roof, a lake, a skylight; `ledge` m: the way in high on
	## its wall towards `back`, a ledge there and its ramp down.
	func _add_room(fc: Vector3, rh: float, rv: float, cls: String, ledge: float, node: int, back := Vector3.ZERO) -> void:
		var up := fc.normalized()
		var fl := alt(fc)
		pc._blob(fc + up * rv * PlanetCaves.BLOB_FLOOR, rh, rv, -rv * PlanetCaves.BLOB_FLOOR, si)
		var room := {"c": fc, "up": up, "rh": rh, "rv": rv, "floor": fl, "cls": cls, "node": node, "pillars": [], "mounds": [], "lobes": [], "doors": [], "ledge_h": ledge, "back": back}
		node_room[node] = rooms.size()
		rooms.append(room)
		var t1 := tan_of(back if back != Vector3.ZERO else Vector3.UP, up)
		var big := cls == "great"
		# Lobes: the plan uneven, floors at their own levels (terraces - a ramp of fallen rock down from each).
		var lobes := rng.randi_range(3, 5) if big else (rng.randi_range(1, 3) if cls != "small" else rng.randi_range(0, 1))
		for k in lobes:
			var ang := (k + rng.randf_range(0.15, 0.85)) * TAU / maxf(lobes, 1.0) + 0.6
			var dir := t1.rotated(up, ang)
			var lr := rh * rng.randf_range(0.42, 0.66)
			var off := rh * rng.randf_range(0.5, 0.78)
			var lift := rng.randf_range(2.5, 7.0) if (big or cls == "hall") and rng.randf() < 0.55 else 0.0
			var lc := at(fc, dir, off, fl + lift)
			var lv := rv * rng.randf_range(0.5, 0.85)
			var room_top := ground_min(lc, lr) - PlanetCaves.COVER - 1.5
			lv = minf(lv, (room_top - (fl + lift)) / (1.0 + PlanetCaves.BLOB_FLOOR))
			if lv < 2.6:
				continue
			pc._blob(lc + lc.normalized() * lv * PlanetCaves.BLOB_FLOOR, lr, lv, -lv * PlanetCaves.BLOB_FLOOR, si)
			(room["lobes"] as Array).append([lc, lr, lift, ang])

	## A chamber's dressing, once every passage through its walls is known (its doors: nothing in their way): the
	## ramps of fallen rock down from its raised lobes, its way in's ledge, a lake, a skylight, pillars, boulder falls,
	## rifts up into its roof.
	func _dress(ri: int) -> void:
		var room: Dictionary = rooms[ri]
		var fc: Vector3 = room["c"]
		var up: Vector3 = room["up"]
		var rh: float = room["rh"]
		var rv: float = room["rv"]
		var fl: float = room["floor"]
		var cls: String = room["cls"]
		var ledge: float = room["ledge_h"]
		var back: Vector3 = room["back"]
		var t1 := tan_of(back if back != Vector3.ZERO else Vector3.UP, up)
		var big := cls == "great"
		var taken: Array = []   # [point, radius]: where nothing more goes (the doors, the lake, the skylight's fall)
		for d: Vector3 in room["doors"]:
			taken.append([d.normalized() * (R + fl), 5.5])
		for lb: Array in room["lobes"]:
			var lift: float = lb[2]
			if lift <= 0.0:
				continue
			for turn in [0.0, 0.45, -0.45, 0.9, -0.9]:   # (its way down: fallen rock against the step, where the lobe opens into the hollow)
				var foot := at(fc, t1.rotated(up, float(lb[3]) + turn), rh * 0.86, fl)
				if _free(foot, 2.5 + lift * 0.8, taken):
					pc._mound(foot, 2.5, lift, lift * 1.5)
					(room["mounds"] as Array).append([foot, 2.5 + lift * 1.5, lift])
					taken.append([foot, 2.5 + lift * 0.8])
					break
		if ledge > 0.0:   # (the way in's ledge, high on the wall: its floor out into the cavern, a ramp of scree down)
			var foot := at(fc, t1, rh * 0.86, fl)
			pc._mound(foot, 6.5, ledge, ledge * 1.55)
			(room["mounds"] as Array).append([foot, 6.5 + ledge * 1.55, ledge])
			room["ledge"] = at(fc, t1, rh * 0.8, fl + ledge)
			taken.append([foot, 6.5 + ledge * 1.2])
		if cls == "small":
			return
		# A lake in a bowl of its floor (a great cavern's most of all; lava in a lava tube, ice in an ice cave).
		if not bool(cave["under"]) and rng.randf() < (0.85 if big else 0.3):
			var lr := rh * rng.randf_range(0.26, 0.4)
			var lc := at(fc, t1.rotated(up, rng.randf_range(1.6, 4.6)), rh * rng.randf_range(0.1, 0.38), fl)
			if _free(lc, lr + 2.0, taken):
				pc._blob(lc, lr, 1.5, -99.0, si)
				taken.append([lc, lr + 1.0])
				var lk := {"c": lc - lc.normalized() * 0.42, "up": lc.normalized(), "r": lr + 1.5, "kind": "lava" if kind == "lava" else ("ice" if kind == "ice" else "water"), "room": ri}
				var lakes: Array = cave.get("lakes", [])
				lakes.append(lk)
				cave["lakes"] = lakes
				room["lake"] = lk
		# A skylight: a shaft from its roof up to the open sky, the rock that fell from it a mound under it.
		if big and not bool(cave["under"]) and (cave.get("skylights", []) as Array).is_empty():
			for attempt in 8:
				var sdir := t1.rotated(up, rng.randf_range(1.2, 5.0))
				var sc := at(fc, sdir, rh * rng.randf_range(0.12, 0.45), fl)
				var sr := rng.randf_range(3.2, 5.2)
				var g := ground(sc)
				var roof := fl + rv * (1.0 + PlanetCaves.BLOB_FLOOR) * 0.9
				var gn := ground_min(sc, sr * 2.5)
				if g - roof > 55.0 or g - gn > sr * 1.6 or (floor_min > -INF and g < 4.0) or not _free(sc, sr * 2.2 + 3.0, taken):
					continue
				var s_up := sc.normalized()
				var bottom := s_up * (R + fl + rv * 0.75)
				var top_pt := s_up * (R + g - sr * 0.8)
				var n := maxi(int(ceil(bottom.distance_to(top_pt) / 6.0)), 1)
				for j in n:
					var pa := bottom.lerp(top_pt, float(j) / n)
					var pb := bottom.lerp(top_pt, float(j + 1) / n)
					pc._tube(pa, pb, sr, sr, 1.0, 60.0, si)
				sh._cave_dig(s_up * (R + g - sr * 0.35), sr + 0.5, g)
				sh._cave_dig(s_up * (R + g - sr * 1.3), sr + 0.3, g)
				var fall_h := rng.randf_range(2.5, 4.5)
				pc._mound(sc, 1.5, fall_h, fall_h * 2.2)
				(room["mounds"] as Array).append([sc, 1.5 + fall_h * 2.2, fall_h])
				taken.append([sc, sr * 2.2])
				var sk := {"top": s_up * (R + g), "foot": sc + s_up * fall_h, "r": sr, "len": g - fl, "room": ri}
				var sks: Array = cave.get("skylights", [])
				sks.append(sk)
				cave["skylights"] = sks
				room["skylight"] = sk
				break
		# Pillars left standing; boulder falls by its walls; rifts up into its roof.
		for k in (rng.randi_range(2, 4) if big else rng.randi_range(0, 1)):
			var pr := rng.randf_range(1.3, 3.2) if big else rng.randf_range(0.9, 1.6)
			var off := rh * rng.randf_range(0.25, 0.62)
			var foot := at(fc, t1.rotated(up, rng.randf() * TAU), off, fl)
			if not _free(foot, pr * 2.4 + 2.5, taken):
				continue
			var x := off / rh
			var h := rv * (PlanetCaves.BLOB_FLOOR + sqrt(maxf(1.0 - x * x, 0.05))) + 2.5
			pc._pillar(foot - foot.normalized() * 1.0, pr, h + 1.0)
			(room["pillars"] as Array).append([foot, pr, h])
			taken.append([foot, pr * 2.4])
		for k in (rng.randi_range(2, 4) if big else rng.randi_range(0, 2)):
			var mh := rng.randf_range(2.5, 7.5) if big else rng.randf_range(1.2, 3.0)
			var foot := at(fc, t1.rotated(up, rng.randf() * TAU), rh * rng.randf_range(0.55, 0.9), fl)
			if not _free(foot, mh * 1.2, taken):
				continue
			pc._mound(foot, 0.5, mh, mh * rng.randf_range(1.4, 2.0))
			(room["mounds"] as Array).append([foot, 0.5 + mh * 1.7, mh])
		if big or cls == "hall":
			for k in rng.randi_range(1, 3 if big else 1):
				var ang := rng.randf() * TAU
				var dir := t1.rotated(up, ang)
				var len := rh * rng.randf_range(0.7, 1.3)
				var mid := at(fc, t1.rotated(up, rng.randf() * TAU), rh * rng.randf_range(0.0, 0.35), fl + rv * 1.05)
				var rr := rng.randf_range(1.4, 2.6)
				var tall := rng.randf_range(2.2, 3.4)
				var pa := at(mid, dir, -len * 0.5, alt(mid))
				var pb := at(mid, dir, len * 0.5, alt(mid))
				var ok := true
				for q: Vector3 in [pa, mid, pb]:
					if alt(q) + rr * tall + PlanetCaves.COVER > ground(q):
						ok = false
				if ok:
					pc._tube(pa, mid, rr * 0.6, rr, tall, 60.0, si)
					pc._tube(mid, pb, rr, rr * 0.6, tall, 60.0, si)

	func _free(p: Vector3, r: float, taken: Array) -> bool:
		for t: Array in taken:
			if (t[0] as Vector3).distance_to(p) < r + float(t[1]):
				return false
		return true

	## Another way from node `i` to node `j`: out sideways through a small chamber of its own, and back in.
	func _loop(i: int, j: int) -> void:
		var a: Vector3 = nodes[i]
		var b: Vector3 = nodes[j]
		var u := ((a + b) * 0.5).normalized()
		var along := tan_of(b - a, u)
		var across := along.cross(u) * (1.0 if rng.randf() < 0.5 else -1.0)
		var ra := float(rooms[node_room[i]]["rh"]) if node_room.has(i) else 0.0
		var rb := float(rooms[node_room[j]]["rh"]) if node_room.has(j) else 0.0
		var fa := float(rooms[node_room[i]]["floor"]) if node_room.has(i) else alt(a) - PASS_R * FLOOR_K
		var fb := float(rooms[node_room[j]]["floor"]) if node_room.has(j) else alt(b) - PASS_R * FLOOR_K
		for attempt in 5:
			var off := rng.randf_range(26.0, 44.0) + maxf(ra, rb) * 0.6
			var mid_alt := (fa + fb) * 0.5 + rng.randf_range(-3.0, 7.0)
			var m := at((a + b) * 0.5, across, off, 0.0)
			var rh := rng.randf_range(4.5, 7.0)
			var rv := rng.randf_range(3.4, 4.6)
			var room_top := ground_min(m, rh) - PlanetCaves.COVER - 1.5
			mid_alt = maxf(minf(mid_alt, room_top - rv * (1.0 + PlanetCaves.BLOB_FLOOR)), floor_min)
			if mid_alt + rv * (1.0 + PlanetCaves.BLOB_FLOOR) > room_top:
				continue
			var clear := true
			for rm: Dictionary in rooms:
				if (rm["c"] as Vector3).distance_to(m.normalized() * (R + mid_alt)) < float(rm["rh"]) + rh + 5.0:
					clear = false
			if not clear:
				continue
			var fc := m.normalized() * (R + mid_alt)
			var r0 := PASS_R * wide * rng.randf_range(0.75, 1.0)
			var da := tan_of(fc - a, a.normalized())
			var db := tan_of(fc - b, b.normalized())
			var r1 := _route(at(a, da, ra * 0.8, fa + r0 * FLOOR_K), at(fc, -tan_of(fc - a, fc.normalized()), rh * 0.6, mid_alt + r0 * FLOOR_K), r0, rng.randi_range(0, 2))
			var r2 := _route(at(fc, -tan_of(fc - b, fc.normalized()), rh * 0.6, mid_alt + r0 * FLOOR_K), at(b, db, rb * 0.8, fb + r0 * FLOOR_K), r0, rng.randi_range(0, 3))
			if r1.is_empty() or r2.is_empty():
				continue
			var ni := nodes.size()
			nodes.append(fc)
			_add_room(fc, rh, rv, "small", 0.0, ni)
			if ra > 0.0:
				(rooms[node_room[i]]["doors"] as Array).append(at(a, da, ra * 0.8, fa))
				r1.insert(0, [at(a, da, ra * 0.4, fa + r0 * FLOOR_K), r0, 1.0])
			r1.append([fc + fc.normalized() * r0 * FLOOR_K, r0, 1.0])
			r2.insert(0, [fc + fc.normalized() * r0 * FLOOR_K, r0, 1.0])
			if rb > 0.0:
				(rooms[node_room[j]]["doors"] as Array).append(at(b, db, rb * 0.8, fb))
				r2.append([at(b, db, rb * 0.4, fb + r0 * FLOOR_K), r0, 1.0])
			_edge(i, ni, r1)
			_edge(ni, j, r2)
			return

	## A side passage off node `i` to a small chamber of its own - or pinching out to nothing.
	func _dead_end(i: int) -> void:
		var a: Vector3 = nodes[i]
		var u := a.normalized()
		for attempt in 6:
			var dir := tan_of(Vector3.UP, u).rotated(u, rng.randf() * TAU)
			if rng.randf() < 0.6:
				if _room_from(i, dir, "small", rng.randf_range(-6.0, 9.0), attempt) >= 0:
					return
				continue
			var ra := float(rooms[node_room[i]]["rh"]) if node_room.has(i) else 0.0
			var fa := float(rooms[node_room[i]]["floor"]) if node_room.has(i) else alt(a) - PASS_R * FLOOR_K
			var r0 := PASS_R * rng.randf_range(0.7, 0.95)
			var len := rng.randf_range(18.0, 36.0)
			var from := at(a, dir, ra * 0.8, fa + r0 * FLOOR_K)
			var to := at(a, dir, ra * 0.8 + len, fa + r0 * FLOOR_K + rng.randf_range(-4.0, 5.0))
			var route := _route(from, to, r0, 0)
			if route.is_empty():
				continue
			for k in route.size():   # (narrowing to nothing)
				route[k][1] = float(route[k][1]) * lerpf(1.0, 0.3, pow(float(k) / (route.size() - 1), 2.0))
			if ra > 0.0:
				(rooms[node_room[i]]["doors"] as Array).append(from)
				route.insert(0, [at(a, dir, ra * 0.4, fa + r0 * FLOOR_K), r0, 1.0])
			nodes.append(to)
			_edge(i, nodes.size() - 1, route)
			return

	## A second way out: from one of its first chambers a passage climbing to the hillside somewhere else - its
	## last metres carves (they break the ground's face).
	func _second_exit(trunk: Array) -> void:
		for ti in range(1, mini(trunk.size(), 4)):
			var i: int = trunk[ti]
			if not node_room.has(i):
				continue
			var rm: Dictionary = rooms[node_room[i]]
			var a: Vector3 = nodes[i]
			var u := a.normalized()
			var way: Vector3 = cave["way"]
			for attempt in 12:
				var dir := tan_of(-way, u).rotated(u, rng.randf_range(-1.9, 1.9))
				var r0 := PASS_R * rng.randf_range(0.8, 1.0)
				var fa := float(rm["floor"])
				var p := at(a, dir, float(rm["rh"]) * 0.8, fa + r0 * FLOOR_K)
				var pts: Array = [[at(a, dir, float(rm["rh"]) * 0.4, fa + r0 * FLOOR_K), r0, 1.0], [p, r0, 1.0]]
				var went := 0.0
				var out := false
				var bend := rng.randf_range(-0.012, 0.012)
				while went < 170.0:
					dir = tan_of(dir, p.normalized()).rotated(p.normalized(), bend * 4.0 + rng.randfn(0.0, 0.04))
					var g := ground(at(p, dir, 4.0, 0.0))
					var top := g - PlanetCaves.COVER - r0 - PlanetCaves.ROUGH
					var a_now := alt(p)
					var want := minf(a_now + 4.0 * 0.5, top)       # (up as fast as a walk allows, under the rock)
					if a_now + 4.0 * 0.5 >= g - r0 * 0.4:           # (the hillside's there: out)
						out = true
					want = maxf(want, a_now - 4.0 * 0.5)
					if want - r0 * FLOOR_K < floor_min:
						break
					p = at(p, dir, 4.0, want)
					pts.append([p, r0, 1.0])
					went += 4.0
					if out:
						break
				if not out or went < 30.0:
					continue
				var clear := true
				for rm2: Dictionary in rooms:
					if rm2 != rm and (rm2["c"] as Vector3).distance_to(p) < float(rm2["rh"]) + 12.0:
						clear = false
				if (cave["mouth"] as Vector3).distance_to(p) < 45.0 or not clear:
					continue
				# Out through the hill's face: carves on along and up to it.
				var q := p + p.normalized() * (r0 * (1.0 - FLOOR_K))
				var mouth2 := q
				for k in 14:
					var g := ground(q)
					sh._cave_dig(q, 2.6, g)
					mouth2 = q
					if alt(q) > g - 0.4:
						break
					dir = tan_of(dir, q.normalized())
					q = at(q, dir, 1.5, minf(alt(q) + 0.8, g + 0.3))
				nodes.append(p)
				(rm["doors"] as Array).append(pts[1][0])
				_edge(i, nodes.size() - 1, pts)
				var exits: Array = cave.get("exits", [])
				exits.append({"mouth": mouth2, "way": -dir, "node": nodes.size() - 1})
				cave["exits"] = exits
				return
