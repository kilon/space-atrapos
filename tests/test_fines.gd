extends TestCase
## An empire's fines (CosmosLaw.empire_fine / issue_empire_fine / pay_empire_fine): owed
## across its stations and cities, not taken; while one's owed its stations refuse their
## services (the port's terminals, its people's work, the Station Menu's pages) - docking
## and paying at the harbour office aside; another empire's stations deal with you; paid,
## everything works again; not enough drachmas, nothing taken.

var _old_system := ""


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""
	CosmosGame.extra.erase("fines")


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""
	CosmosGame.extra.erase("fines")


func _cosmos(sid := "atrapos") -> Cosmos:
	Galaxy.current_system = sid
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func _credits(n: int) -> void:
	CosmosGame.data.add_credits(n - int(CosmosGame.data.credits))


## The record: owed, why, the count; each trespass fine dearer; paying all or part; not enough - nothing.
func test_fine_issued_owed_and_paid() -> void:
	if CosmosGame.data == null or not is_instance_valid(CosmosGame.data):
		CosmosGame._fresh_data()   # (your credits: no game started in this process yet)
	check_eq(CosmosLaw.empire_fine("minoa"), 0, "nothing owed to start")
	check_eq(CosmosLaw.next_trespass_fine("minoa"), 250, "the first fine 250 dr")
	_credits(1000)
	check_eq(CosmosLaw.issue_empire_fine("minoa", 250, "trespassing aboard their ships"), 250, "issued: 250 owed")
	check_eq(int(CosmosGame.data.credits), 1000, "not taken from your credits")
	check_eq(CosmosLaw.next_trespass_fine("minoa"), 500, "the next 500 dr (250 x fines)")
	check_eq(CosmosLaw.issue_empire_fine("minoa", 500, "trespassing aboard their ships"), 750, "added to what's owed")
	check(CosmosLaw.refusal("minoa", "stations") == "The Minoans' stations won't deal with you: 750 dr owed for trespassing aboard their ships. Pay it at the harbour office.",
		"the refusal (%s)" % CosmosLaw.refusal("minoa", "stations"))
	check_eq(CosmosLaw.refusal("athens"), "", "the Athenians deal with you")
	check(CosmosLaw.fines_owed() == [["minoa", 750]], "the fines you owe listed")
	_credits(600)
	check_eq(CosmosLaw.pay_empire_fine("minoa"), 0, "not enough for all of it: nothing paid")
	check_eq(int(CosmosGame.data.credits), 600, "nothing taken")
	check_eq(CosmosLaw.pay_empire_fine("minoa", 500), 500, "part of it paid")
	check_eq(CosmosLaw.empire_fine("minoa"), 250, "the rest owed")
	check_eq(CosmosLaw.pay_empire_fine("minoa"), 0, "100 dr left: not enough")
	_credits(300)
	check_eq(CosmosLaw.pay_empire_fine("minoa"), 250, "the rest paid")
	check_eq(int(CosmosGame.data.credits), 50, "taken from your credits")
	check_eq(CosmosLaw.refusal("minoa"), "", "cleared")


## Docked at a station whose empire you owe: its terminals and its people's work refused
## (the refusal said), the Station Menu's service pages too; its harbour office takes the
## fine; another empire's fine refuses nothing here; paid, the market opens again.
func test_station_services_refused_while_fined() -> void:
	var c := await _cosmos()
	c.dry_run = true
	check(c.request_dock(true), "a pad granted")
	for k in 900:
		c._docking(1.0 / 30.0)
		c.ship._process(1.0 / 30.0)
		if c.docked and c._dock.is_empty():
			break
	check(c.docked and c.hangar != null, "docked: in the port")
	if c.hangar == null:
		c.queue_free()
		return
	for k in patience(300):   # (a wait: longer under load)
		await tree.process_frame
		if c.hangar.built and c.hangar._spawned >= c.hangar._staff.size():
			break
	c.disembark()
	var w := c.walker
	var emp := str(c.dock_station.record.get("empire", ""))
	var other := "athens" if emp != "athens" else "sparta"
	var market: Array = c.hangar.terminals.filter(func(x): return x[0] == "Market")[0]
	var office: Array = c.hangar.terminals.filter(func(x): return int(x[1]) == 8)[0]
	# Another empire's fine: this station deals with you.
	CosmosLaw.issue_empire_fine(other, 250, "trespassing aboard their ships")
	check_eq(c.port_refusal(), "", "another empire's fine refuses nothing here")
	w.global_position = c.hangar.to_global(market[2])
	c.use_terminal(market)
	await _frames(2)
	check(c._station_menu != null and c._station_menu.visible and c._station_menu.current == 1, "its market open")
	c._station_menu.close()
	# Its own empire's fine: refused.
	CosmosLaw.issue_empire_fine(emp, 500, "trespassing aboard their ships")
	check(c.port_refusal().contains("stations won't deal with you: 500 dr owed") and c.port_refusal().contains("harbour office"), "refused (%s)" % c.port_refusal())
	c.use_terminal(market)
	await _frames(2)
	check(not c._station_menu.visible, "the market terminal doesn't open")
	check(c._dialogue.visible, "its refusal said")
	c._dialogue.hide()
	c._talk_end()
	# The Station Menu itself, opened all the same: every service page refused, the missions page the fine to pay.
	for tab in [0, 1, 2, 3, 4, 5, 8]:
		c.open_service(tab)
		await _frames(1)
		var labels: Array = _texts(c._station_menu._content)
		check(labels.has("SERVICES REFUSED") or labels.any(func(s): return s.contains("won't deal with you")), "page %d refused" % tab)
		check(c._station_menu._subtitle.text.contains("FINE OWED: 500 dr"), "the fine in its header")
	check(_texts(c._station_menu._content).any(func(s): return s.begins_with("Pay the fine (500 dr)")), "the missions page: pay the fine")
	c._station_menu.close()
	c.open_service(6)
	await _frames(1)
	check(not _texts(c._station_menu._content).has("SERVICES REFUSED"), "the reputation page still yours")
	check(_texts(c._station_menu._content).any(func(s): return s.contains("FINE OWED 500 dr")), "the fine on it")
	c._station_menu.close()
	# Its people: no work; the harbour office: only the fine to pay.
	var ch: Array = c.sandbox.port_choices("officer", "The harbour officer")
	check(ch.size() >= 1 and str(ch[0][0]) == "Pay the fine (500 dr)", "the harbour office takes the fine (%s)" % str(ch.map(func(q): return q[0])))
	CosmosGame.extra["bounties"] = {"n": 1, "dr": 100}
	check(not c.sandbox.port_choices("officer", "x").any(func(q): return str(q[0]).begins_with("Hand in")), "no bounty vouchers taken")
	CosmosGame.extra.erase("bounties")
	var m0: int = CosmosGame.missions.active.size()
	var who: int = c.hangar.people.find(c.hangar.people.filter(func(q): return q["role"] == "bartender" or q["role"] == "patron")[0])
	c.talk_port(who)
	c._port_work()
	check_eq(CosmosGame.missions.active.size(), m0, "no work offered")
	c._talk_end()
	c._port_end()
	# Not enough drachmas: nothing.
	_credits(200)
	(ch[0][1] as Callable).call()
	c._dialogue.hide()
	c._talk_end()
	check_eq(int(CosmosGame.data.credits), 200, "200 dr: nothing taken")
	check_eq(CosmosLaw.empire_fine(emp), 500, "still owed")
	# Paid at the harbour office's terminal: everything works again.
	_credits(1500)
	w.global_position = c.hangar.to_global(office[2])
	c.use_terminal(office)
	await _frames(1)
	check(c._dialogue.visible and not c._station_menu.visible, "the harbour office speaks - its missions board not opened")
	ch = c.sandbox.port_choices("officer", "The harbour office")
	(ch[0][1] as Callable).call()
	c._dialogue.hide()
	c._talk_end()
	check_eq(int(CosmosGame.data.credits), 1000, "500 dr paid")
	check_eq(CosmosLaw.empire_fine(emp), 0, "cleared")
	check_eq(c.port_refusal(), "", "the station deals with you again")
	w.global_position = c.hangar.to_global(market[2])
	c.use_terminal(market)
	await _frames(2)
	check(c._station_menu.visible and not _texts(c._station_menu._content).has("SERVICES REFUSED"), "its market open again")
	c._station_menu.close()
	c.queue_free()
	await _frames(2)


func _texts(n: Node) -> Array:
	var out: Array = []
	for k in n.get_children():
		if k is Label or k is Button:
			out.append(str(k.text))
		out.append_array(_texts(k))
	return out
