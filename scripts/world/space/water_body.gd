extends RefCounted
## How bodies move in a world's water: what floats (a swimmer, loot) is borne up by it, dragged on by it, carried by its
## currents and swayed by its waves; what falls in plunges with the speed it had; a bullet strikes it, throws up a splash
## and is spent in a couple of metres; the sea's waves as high as its wind makes them.
## Not Godot's Area3D / RigidBody buoyancy: the walker, the loot and the shots are no physics bodies (a round world, turning
## under a floating origin), and the surface is a formula (CosmosWaters.wave_height, PlanetShape.water_level) - a few
## multiplies each. No class_name: loaded by path. No state of its own but metas on whoever it's asked for.

const LIFT := 15.0          # 1/s2: borne up, for each metre too deep (or let down, too high)
const LIFT_MAX := 6.0       # m/s2 at most, wholly under
const SETTLE := 3.6         # 1/s: the bobbing dies away...
const SETTLE_UNDER := 0.8   # ... wholly under, the way you had kept longer
const DRAG := 0.4          # 1/m: water's drag on a body falling in or shooting up (with the speed squared)
const RIDE := 0.95          # of the waves' height a swimmer rides
const SWAY := 0.6           # of the water's own to and fro in a wave, felt
const HARD_IN := 24.0       # m/s: hitting the water faster than this hurts
const SHOT_IN := 2.4        # m a bullet still carries under water
const CALM := 0.2           # m: the biggest wave with no wind
const GALE := 0.8           # ... in a gale out at sea (under a quay's height - SeaPorts.QUAY_H - with all of them together)
const SHELTER := 0.32       # ... by a shore, whatever the wind
const FLOAT_SINK := 0.06    # m: how deep loot lies


# --- A swimmer ------------------------------------------------------------------------------

## The height over the radius a swimmer's feet float at, at `local` (water's level there `wl`).
static func line(local: Vector3, wl: float, depth: float) -> float:
	return wl - depth + (CosmosWaters.wave_height(local) * RIDE if wl <= 0.01 else 0.0)


## A swimmer's (at the surface, or plunged under it) upward speed after `delta`: `deep` m under where it floats (< 0 over
## it), `v` its speed up now, `lift` the water's own (a wave rising under it: the drag is against that). Drag stepped implicitly: a body falling in at any speed never bounces off the numbers.
static func bob(v: float, deep: float, delta: float, lift := 0.0) -> float:
	v -= lift
	v += clampf(deep * LIFT, -9.8, LIFT_MAX) * delta
	v /= 1.0 + lerpf(SETTLE, SETTLE_UNDER, smoothstep(0.2, 0.9, deep)) * delta
	return lift + (v / (1.0 + DRAG * absf(v) * delta) if deep > 0.0 else v)


## The walker's: its speed up, in the water. A leap out of it (Space) is a leap: only its weight, till it falls again.
static func walker_step(w: Node3D, v: float, gravity: float, delta: float) -> float:
	if w.has_meta("leap"):
		if v > 0.0:
			return v - gravity * delta
		w.remove_meta("leap")
	return bob(v, float(w.get_meta("deep", 0.0)), delta, float(w.get_meta("lift", 0.0)))


## Into the water from the air at `v` m/s down: white water and a ring as big as the fall, and from high enough, a hurt.
static func plunge(w: Node3D, v: float, wl: float) -> void:
	if v < 1.5:
		return
	var pl: Node3D = w.get("planet")
	var d := pl.to_local(w.global_position).normalized()
	splash(w.get("cosmos"), pl, d * (float(pl.get("radius")) + wl), clampf(v / 6.0, 0.6, 3.2))
	if v > HARD_IN:
		w.call("hurt", (v - HARD_IN) * 2.0)


## White water thrown up at `local` (on the surface), `k` its size (1: a stroke in the rapids).
static func splash(cosmos: Variant, pl: Node3D, local: Vector3, k: float) -> void:
	var at := pl.to_global(local)
	load("res://scripts/world/space/water_touch.gd").at(pl, at, 1.0 + k * 1.3, 0.2 + 0.3 * k)
	if DisplayServer.get_name() == "headless" or not (cosmos is Node) or cosmos.get("world") == null:
		return
	Fx.spawn("water_spray", cosmos.world, at, k, Fx.basis_up((pl.global_basis * local).normalized()))


## The water's own to and fro under a wave (planet-local, m/s) at `p`, `deep` m down: with it at a crest, back in a
## trough, less the deeper - the long waves felt further down than the short.
static func sway(p: Vector3, deep := 0.0) -> Vector3:
	var up := p.normalized()
	var out := Vector3.ZERO
	for i in CosmosWaters.WL.size():
		var D := (CosmosWaters.WIND * cos(CosmosWaters.WANG[i]) + CosmosWaters.SIDE * sin(CosmosWaters.WANG[i])).normalized()
		var along := D - up * D.dot(up)
		var k: float = TAU / CosmosWaters.WL[i]
		var om := sqrt(9.81 * k)
		out += along * (CosmosWaters.wave_amp * float(CosmosWaters.WA[i]) * om * exp(-k * maxf(deep, 0.0)) * sin(k * p.dot(D) - om * CosmosWaters.clock + float(CosmosWaters.WPH[i])))
	return out * SWAY


# --- The sea's waves ------------------------------------------------------------------------

## The biggest wave's height wanted round `eye` (planet-local): the wind's there, less by a shore.
static func swell(pl: Node3D, eye: Vector3, now: Dictionary) -> float:
	var windy := clampf(maxf(float(now.get("air_wind", 0.0)), maxf(float(now.get("wind", 0.0)), float(now.get("storm", 0.0)) * 0.8)), 0.0, 1.0)
	var top := lerpf(CALM, GALE, smoothstep(0.1, 0.85, windy))
	if top <= SHELTER:
		return top
	var u := eye.normalized()
	var side := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	var open := 0.0
	for k in 8:   # (deep water all round: the open sea)
		var d := (u + side.rotated(u, TAU * k / 8.0) * (45.0 + 45.0 * (k % 2)) / float(pl.get("radius"))).normalized()
		open += smoothstep(-1.5, -7.0, float(pl.get("shape").height(d))) / 8.0
	return lerpf(SHELTER, top, smoothstep(0.5, 1.0, open))


# --- A shot ---------------------------------------------------------------------------------

## How far along a shot's way `a` -> `b` (global) it meets the water (INF: it doesn't): its flight under it is SHOT_IN more.
static func shot_in(pl: Node3D, a: Vector3, b: Vector3) -> float:
	var sh = pl.get("shape")
	if int(sh.sea) != 1:
		return INF
	var R := float(pl.get("radius"))
	var lb := pl.to_local(b)
	var db := lb.normalized()
	var wl: float = sh.water_level(db)
	if wl <= 0.01 and wl > -INF:
		wl += CosmosWaters.wave_height(lb)
	var hb := lb.length() - R - wl
	if wl == -INF or hb > 0.0 or sh.height(db) >= wl:
		return INF
	var ha := pl.to_local(a).length() - R - wl
	return a.distance_to(b) * clampf(ha / maxf(ha - hb, 0.001), 0.0, 1.0) if ha > 0.0 else 0.0


# --- What floats ---------------------------------------------------------------------------

## Loot `n` (a child of its world) afloat a moment on: up and down with the water, carried by its current and its waves,
## held at the shallows. `st`: {d (its direction), wl, sea, v} - changed in place.
static func drift(pl: Node3D, n: Node3D, st: Dictionary, delta: float) -> void:
	var R := float(pl.get("radius"))
	var d: Vector3 = st["d"]
	var sh = pl.get("shape")
	var way: Vector3 = (st["flow"] as Vector3) * 0.8
	if st["sea"]:
		way += sway(d * R)
	if way.length_squared() > 1e-5:
		var to := (d + way * delta / R).normalized()
		st["t"] = float(st.get("t", 0.0)) - delta
		if float(st["t"]) <= 0.0:   # (the shallows, a bank ahead: looked for a few times a second)
			st["t"] = 0.25
			var ahead := (d + way.normalized() * 0.8 / R).normalized()
			st["held"] = sh.water_level(ahead) - sh.height(ahead) < 0.3
		if not st.get("held", false):
			d = to
			st["d"] = d
	var y := n.position.length() - R
	var at := float(st["wl"]) - FLOAT_SINK + (CosmosWaters.wave_height(d * R) if st["sea"] else 0.0)
	var v := bob(float(st["v"]), at - y, delta, clampf((at - float(st.get("at", at))) / maxf(delta, 0.001), -3.0, 3.0))
	st["at"] = at
	st["v"] = v
	n.position = d * (R + clampf(y + v * delta, at - 1.5, at + 1.5))
