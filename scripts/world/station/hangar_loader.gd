extends Node3D
## A station port's cargo loaders - the way in (its statics), the loaders themselves are hover_loader.gd (their
## home: the port's warehouse, warehouse.gd; what they carry: containers, container_look.gd). A loader of this script
## is an old one (before the hover loaders, alive in a running game): it hands over to a hover loader of its name and
## goes (the old painted bay goes with the first warehouse). Its members are kept for those (the live-code rule).
## No class name (the live-code rule): load("res://scripts/world/station/hangar_loader.gd").
##   HL.of(hangar, cosmos)     # your ship's crew's lead (made if missing)
##   HL.split(units)           # -> [containers, boxes]: a load as the loaders' containers and the boxes carried by hand

const SELF := "res://scripts/world/station/hangar_loader.gd"
const HOVER := "res://scripts/world/station/hover_loader.gd"
const LOOK := "res://scripts/world/looks/loader_look.gd"

static var _looks := {}        # (its built look: shared meshes)

var cosmos: Node = null
var _units := -1
var _queue: Array = []         # "in" / "out" trips to make
var _trip := ""                # the trip under way ("" none)
var _phase := ""
var _t := 0.0
var _poll := 0.0
var _yaw := 0.0
var _speed := 0.0
var _h := 0.18                 # (the old forks' height)
var _look: Dictionary = {}
var _door: Dictionary = {}     # the door's places in the port's frame (_door_now)
var _crate_k := 0.0            # (the slide in / out)
var _slot := -1                # the rack place its trip takes a crate from / puts one in
var _park := -1                # its parking place in the bay
var waits := 0.0               # s it's stood waiting (tests)


## The lead loader of the port `hangar` (made if missing) for `c` (Cosmos) - your ship's crew of `n`: a hover loader.
static func of(hangar: Node3D, c: Node, n := 3) -> Node3D:
	return (load(HOVER) as GDScript).call("of", hangar, c, n)


## The loaders' look (hover_loader.gd's: shared meshes).
static func look_of(emp := "") -> Dictionary:
	return (load(HOVER) as GDScript).call("look_of", emp)


## `units` of cargo as [containers, boxes] (hover_loader.gd's split): the loaders carry the containers, the port's hands
## the boxes.
static func split(units: int) -> Array:
	return (load(HOVER) as GDScript).call("split", units)


## An old loader: a hover loader in its place (its lead's name, its pad, its ship, its crew's size) - its helpers just
## go (the new lead makes its own).
func _process(_delta: float) -> void:
	var hangar := get_parent() as Node3D
	if hangar == null or is_queued_for_deletion():
		return
	var nm := str(name)
	name = nm + "_old"
	if not has_meta("lead"):
		var ld: Node3D = (load(HOVER) as GDScript).new()
		ld.name = nm
		ld.set("cosmos", cosmos)
		for k in ["pad", "ship", "crew_n"]:
			if has_meta(k):
				ld.set_meta(k, get_meta(k))
		hangar.add_child(ld)
	queue_free()


## (Busy? - an old one, going: no.)
func busy() -> bool:
	return false
