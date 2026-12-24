extends TestCase
## The loading screen's steps (scripts/core/load_steps.gd), the screen (load_screen.gd), and the work done ahead while
## the world's code comes in: a save laid over a galaxy made beforehand is the save it was.

const STEPS := preload("res://scripts/core/load_steps.gd")


func teardown() -> void:
	STEPS.finish(false)


func test_the_bar_never_goes_back() -> void:
	for kind: String in STEPS.KINDS:
		STEPS.start(kind)
		var last := STEPS.share()
		check(last < 0.05, "%s begins empty" % kind)
		for s: Array in STEPS.KINDS[kind]:
			for i in 4:
				STEPS.note(s[0], i, 4, "part %d" % i)
				check(STEPS.share() >= last, "%s, %s: the bar never goes back" % [kind, s[0]])
				last = STEPS.share()
				check(last <= 1.0 and STEPS.left() >= 0.0, "within the bar")
		check(last > 0.5, "%s: at its last step most of the bar's full (%.2f)" % [kind, last])


func test_a_step_gone_by_stays_done() -> void:
	STEPS.start("save")
	STEPS.note("worlds", 2, 5, "Akrotiri")
	STEPS.note("save", 0, 0, "late")
	var rows := STEPS.rows()
	check_eq(rows.filter(func(r): return r["state"] == "now").size(), 1, "one step at work")
	for r: Dictionary in rows:
		if r["state"] == "now":
			check_eq(r["what"], "Akrotiri", "the worlds still, not back to the save")
	STEPS.finish(false)
	check_eq(STEPS.kind, "", "over")
	STEPS.note("worlds", 3, 5)   # (nothing loading: nothing said)
	check_eq(STEPS.share(), 1.0, "nothing left")


func test_the_screen_draws_every_load() -> void:
	for kind: String in STEPS.KINDS:
		STEPS.start(kind)
		STEPS.note(STEPS.KINDS[kind][1][0], 1, 3, "a part")
		var s: Control = load("res://scripts/ui/load_screen.gd").new()
		s.set("title", "Continue")
		s.set("under", "Knossos")
		tree.root.add_child(s)
		await tree.process_frame
		await tree.process_frame
		check(str(s.call("now_text")).contains(str(STEPS.KINDS[kind][1][1])), "%s: says what it's on" % kind)
		s.queue_free()
		await tree.process_frame


func test_a_save_over_a_galaxy_made_ahead() -> void:
	Galaxy.new_game(false)
	var d: Dictionary = JSON.parse_string(JSON.stringify(Galaxy.get_save_data()))
	Galaxy.load_save_data(d.duplicate(true))
	var plain := _facts()
	await Galaxy.base_async()
	check(Galaxy.has_meta("base"), "made ahead")
	Galaxy.load_save_data(d.duplicate(true))
	check(not Galaxy.has_meta("base"), "and taken, once")
	var ahead := _facts()
	for k: String in plain:
		check_eq(ahead[k], plain[k], "the same %s" % k)
	check(Galaxy.active, "running")


func _facts() -> Dictionary:
	var stock := {}
	for sid in Galaxy.stations:
		stock[sid] = Galaxy.stations[sid]["stock"].duplicate()
	return {"systems": str(Galaxy.systems.keys()), "stations": str(Galaxy.stations.keys()), "stocks": hash(stock),
		"traders": hash(Galaxy.traders.keys()), "owners": str(Galaxy.systems.values().map(func(s): return s["owner"])),
		"planets": hash(Galaxy.planets.keys())}
