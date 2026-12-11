extends RefCounted
## The clips the game plays for ships and stations (2026-12-11, animation-control track C). The Animation editor's control
## models (control_rig.gd: ids "ship_<empire>_<s|b><v>", "ship_yours", "station_<empire>") hold clips of named controls
## (legs, wings, ramp; lift, shutters); whatever the user keys and saves there (art/<id>_3d/clips/<clip>.tres) moves the
## parts in the game. No saved clip = the game's own motion, which IS the default clip (`clip()` gives the generated one).
## Same service as the creatures': CreatureClips.saved polls the files (~2 s) and drops Stage3D's cache, so a saved clip
## plays at once in the running game.
## - ships: `progress(id, control, p, up)` the control's value when its move is at progress p (0..1): the clip "take_off"
##   (up) or "land" sampled at p x its length (take_off at (1 - p) x length) - ShipRig.pose.
## - stations: `lift_at(id, clip, t)`, `shutters_at(id, clip, t)`: the clip sampled at the time since the manoeuvre began;
##   `length(id, clip, dflt)` how long it runs - CosmosWorld._docking.
## No class_name: load by path. Static state only.

const CRIG := "res://scripts/world/life/control_rig.gd"
const CLIPS := "res://scripts/world/life/creature_clips.gd"

static var _defaults := {}   # id -> {name: Animation}


static func has_saved(id: String) -> bool:
	return (load(CLIPS) as GDScript).call("has_saved", id)


static func saved(id: String) -> Dictionary:
	return (load(CLIPS) as GDScript).call("saved", id)


## Clip `name` of `id`: the saved one, else the generated default.
static func clip(id: String, name: String) -> Animation:
	var s := saved(id)
	if s.has(name):
		return s[name]
	if not _defaults.has(id):
		_defaults[id] = (load(CRIG) as GDScript).call("clips", id)
	return _defaults[id].get(name)


static func length(id: String, name: String, dflt: float) -> float:
	var a := clip(id, name)
	return a.length if a != null and a.length > 0.0 else dflt


static func progress(id: String, control: String, p: float, up: bool) -> float:
	var a := clip(id, "take_off" if up else "land")
	if a == null:
		return p
	var t := (1.0 - p) * a.length if up else p * a.length
	return (load(CRIG) as GDScript).call("value", a, control, t, p)


static func lift_at(id: String, name: String, t: float, dflt: float) -> float:
	return (load(CRIG) as GDScript).call("value", clip(id, name), "lift", t, dflt)


static func shutters_at(id: String, name: String, t: float, dflt: float) -> float:
	return (load(CRIG) as GDScript).call("value", clip(id, name), "shutters", t, dflt)
