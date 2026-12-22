extends RefCounted
## The animals about you: which of a world's kinds may come next, how many keep together, where they come in
## (cw_life - eco.gd's numbers say how many there are of each). No class_name (live reload).

## How many of a kind keep together (least, most); any other: a herd's (HERD) or one alone.
const TOGETHER := {"goat": [4, 8], "sheep": [5, 10], "deer": [3, 7], "donkey": [2, 4], "hare": [2, 5], "boar": [2, 5], "tortoise": [1, 3],
	"fox": [1, 2], "owl": [1, 2], "eagle": [1, 2], "wolf": [2, 4], "dragonfly": [2, 4], "firefly": [3, 6], "moth": [2, 5], "toad": [2, 4],
	"pangolin": [1, 3], "triceratops": [2, 5], "icestag": [3, 7], "icehare": [2, 5], "frostwolf": [2, 4], "wisp": [2, 5], "frostray": [1, 3],
	"pyrohound": [2, 4], "ventcrab": [2, 5], "scuttler": [2, 5]}
const HERD := [3, 6]
const HUNTERS := 0.12     # the hunters' share of all that's about, at most...
const GREAT := 1          # ...and of each great one (a monster, a tyrannosaur) no more than this
const KIND := 0.3         # one kind's share, at most (no field of one animal)
const NEAR_BEHIND := 28.0 # m: how near they come in behind your back...
const NEAR_AHEAD := 55.0  # ...before your eyes: the small...
const NEAR_BIG := 100.0   # ...the great (2 m and more)
const FAR := 125.0
const ABOUT := 170.0      # m: the country kept full - those further off count little, so more come as you walk on
const OVER := 1.35        # ...yet never more in all than this times its cap
const TOWN_EDGE := 45.0   # m: in a town - they come in this close round its edge, at most
const GONE := 290.0       # (short of cw_base's LIFE_GONE: not taken away as they come)


## Those of `kinds` that may come next, with `about` ({kind id: count}) about you already, `cap` in all.
static func welcome(kinds: Array, about: Dictionary, cap: int, eco: GDScript) -> Array:
	var hunters := 0
	for k: Dictionary in kinds:
		if eco.hunter(k):
			hunters += int(about.get(eco.kid(k), 0))
	var most := maxi(int(cap * HUNTERS), 1)
	return kinds.filter(func(k: Dictionary) -> bool:
		var have := int(about.get(eco.kid(k), 0))
		if eco.hunter(k):
			var great := bool(k.get("monster", false)) or bool(k.get("rampage", false))
			return hunters < most and (not great or have < GREAT)
		return kinds.size() < 4 or have < maxi(int(cap * KIND), 3))


## How many count as about you: those within ABOUT m - and those over what may trail behind (`near` within it, `all` out).
static func counted(near: int, all: int, cap: int) -> int:
	return all if near == 0 else maxi(near, all - int(cap * (OVER - 1.0)))   # (none near: in a town, all of them round its edge)


static func together(k: Dictionary, rng: RandomNumberGenerator) -> int:
	var r: Array = TOGETHER.get(str(k.get("id", "")), HERD if k.get("herd", false) else [1, 1])
	return rng.randi_range(int(r[0]), int(r[1]))


## Where the next come in round `here` (planet-local): a direction from its centre. On land, out of the towns: in one, on
## the country at its edge; behind your back nearer than before your eyes.
static func spot(cosmos: Node, pl: Node, here: Vector3, k: Dictionary, rng: RandomNumberGenerator) -> Vector3:
	var u := here.normalized()
	var side := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	var look := Vector3.ZERO
	var cam: Camera3D = cosmos.get_viewport().get_camera_3d() if cosmos.is_inside_tree() else null
	if cam:
		look = pl.dir_local(-cam.global_basis.z)
		look = (look - u * look.dot(u)).normalized()
	var ahead := NEAR_BIG if float(k.get("size", 1.0)) * float(k.get("scale", 1.0)) > 2.0 or k.has("metres") else NEAR_AHEAD
	var at := u
	for tries in 10:
		var t := side.rotated(u, rng.randf() * TAU)
		at = (here + t * rng.randf_range(ahead if t.dot(look) > 0.2 else NEAR_BEHIND, maxf(FAR, ahead * 1.4))).normalized()
		for i in 12:   # (in a town: on outward till it's out of it)
			if cosmos.town_keep_out(pl, at * pl.radius, 34.0) == Vector3.ZERO:
				break
			at = (at * pl.radius + t * TOWN_EDGE * rng.randf_range(0.5, 1.0)).normalized()
		if (at * pl.radius).distance_to(u * pl.radius) < GONE and not (pl.shape.sea > 0 and pl.shape.height(at) < 0.5) and cosmos.town_keep_out(pl, at * pl.radius, 34.0) == Vector3.ZERO:
			break
	return at
