class_name CosmosHull
extends RefCounted
## The 3D game's other ships' hulls: each in its empire's own design
## (EmpireHulls - from the empires' reference sheets), built at its class's
## size. Built into `root` (its forward is -z); returns the engine nozzles'
## positions (for their glows).
##   var nozzles := CosmosHull.build(node, rng, "trader", "athens")
## A ship of a design (ShipDesigns.hull_of - the one mapping of design ids to hulls): place_of / ready_of.

const SIZE := {"fighter": 1.2, "pirate": 1.25, "patrol": 1.5, "shuttle": 2.0, "trader": 2.6, "freighter": 4.0, "hauler": 9.0}
## (a "shuttle" - a town's landing field's traffic, CosmosLandingField - wears its trader's design, smaller: tall
## enough inside for two decks - the bridge and the quarters over the engine room and the hold, TraderInteriorLook -
## in every empire's design; SHUTTLE: an empire's own size, where its design needs more)
const DESIGN := {"shuttle": "trader"}
const SHUTTLE := {}


## A ship's size (its half length / 11 m) of `kind` and `empire`.
static func size_of(kind: String, empire: String) -> float:
	if kind == "shuttle":
		return float(SHUTTLE.get(empire, SIZE["shuttle"]))
	return float(SIZE.get(kind, 1.0))


## `empire`: whose it is ("pirates": a raider's; unknown: the independents' plain hull).
static func build(root: Node3D, rng: RandomNumberGenerator, kind: String, empire: String) -> Array:
	var reach: float = size_of(kind, empire) * 11.0
	var sd := rng.randi()
	return EmpireHulls.place(root, empire, DESIGN.get(kind, kind), reach, sd, kind, sd)


## Is the hull such a ship would wear made? (Its build is started if not: launch it later.)
static func ready(kind: String, empire: String) -> bool:
	return EmpireHulls.ready(empire, DESIGN.get(kind, kind), size_of(kind, empire) * 11.0)


## A design's hull (ShipDesigns.hull_of(id) - `h`) into `root`: the same as anyone flying that design wears, you
## or them - EmpireHulls' at its size and variant, or MinoanShip's own. Returns the engine nozzles' positions.
## `copy_seed`: this ship's own (which of its design's variants it is - each ship of a design can be another).
static func place_of(root: Node3D, h: Dictionary, copy_seed := -1) -> Array:
	if h.get("minoan", false):
		return MinoanShip.place_npc(root)
	var kind := str(h["kind"])
	return EmpireHulls.place(root, str(h["emp"]), DESIGN.get(kind, kind), float(h["reach"]), int(h["variant"]), kind, copy_seed)


## Is a design's hull (hull_of's `h`) made? (Its build is started if not: launch it later.)
static func ready_of(h: Dictionary) -> bool:
	if h.get("minoan", false):
		return MinoanShip.npc_ready()
	var kind := str(h["kind"])
	return EmpireHulls.ready(str(h["emp"]), DESIGN.get(kind, kind), float(h["reach"]), int(h["variant"]))


## The same for a design id.
static func ready_design(id: String) -> bool:
	return ready_of(ShipDesigns.hull_of(id))
