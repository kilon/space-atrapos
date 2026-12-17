extends TestCase
## A pirate camp's stash (camp_stash.gd): a starting stash with drachmas, refilled by reinforcements up to its caps,
## a fresh one when the camp's settled again; the recruits bring it in (PirateEmpire).

const S := "res://scripts/world/life/camp_stash.gd"
const PE := "res://scripts/sim/pirate_empire.gd"


func test_stash_filled_and_capped() -> void:
	var st: GDScript = load(S)
	var c := {"key": "camp:s:1"}
	var a: Dictionary = st.of(c)
	check(int(a.get("credits", 0)) >= st.START_CREDITS[0], "drachmas in the crates (%s)" % str(a))
	check_eq(str(st.of(c)), str(a), "the same stash after")
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var c0 := int(a["credits"])
	st.bring(c, 2, r)
	check(int(st.of(c)["credits"]) > c0, "two recruits bring more")
	st.bring(c, 200, r)
	var items := 0
	for id in st.of(c):
		if id != "credits":
			items += int(st.of(c)[id])
			check(Items.exists(id), "%s is an item" % id)
	check(int(st.of(c)["credits"]) <= st.CAP_CREDITS, "drachmas capped")
	check(items <= st.CAP_ITEMS + 3, "things capped (%d)" % items)
	c["stash"] = {}
	st.fresh(c, r)
	check(int(st.of(c)["credits"]) >= st.START_CREDITS[0], "a fresh stash for a camp settled again")


func test_recruits_refill_the_crates() -> void:
	People.reset()
	var pe: GDScript = load(PE)
	var key := "camp:s:2"
	var ids: Array = pe.folk(key, "atrapos", "T")
	var c: Dictionary = pe.camp(key)
	c["stash"] = {}
	for i in 3:
		People._die(People.person(ids[-1 - i]), "Killed by an offworlder")
	Galaxy.time += pe.FIGHT_QUIET + 1.0
	People.person(pe.members(key)[0])["money"] = 5000
	pe.folk(key)
	check(int((c.get("stash", {}) as Dictionary).get("credits", 0)) > 0, "the recruits brought loot to the crates (%s)" % str(c.get("stash")))
	People.reset()
