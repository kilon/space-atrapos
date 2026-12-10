@abstract
extends "res://scripts/world/space/cosmos/cw_caves.gd"
## Cosmos 7/10 - talking (Kilon Alios), space monsters, towns.
## Cosmos is one class in a chain of files, each extending the one before (scripts/world/space/cosmos/):
## cw_base < cw_orbits < cw_frame < cw_foot < cw_ship < cw_caves < cw_talk < cw_life < cw_traffic < cosmos.gd - the class the scene runs. A function may call any in
## its own file or below; one defined higher up but called lower down is declared @abstract at the end of cw_base.

# --- Talking: Kilon Alios ------------------------------------------------------------


func talk_kilon() -> void:
	_talk_ui()
	_dialogue.play(QuestData.GIVER.get("greeting", []), _talk_choices)


## The talk's choices' list (made if missing - an older menu's plain list moved into it: live code): a scroll round a
## column of buttons, inside the menu's panel.
func _talk_box() -> VBoxContainer:
	var sc := _talk_menu.get_node_or_null("TalkScroll") as ScrollContainer
	if sc == null:
		sc = ScrollContainer.new()
		sc.name = "TalkScroll"
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.follow_focus = true   # (the choice picked with the keys kept in view)
		var old: Node = _talk_menu.get_child(0) if _talk_menu.get_child_count() > 0 else null
		_talk_menu.add_child(sc)
		if old is VBoxContainer:
			_talk_menu.remove_child(old)
			sc.add_child(old)
		else:
			sc.add_child(VBoxContainer.new())
		(sc.get_child(0) as VBoxContainer).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(sc.get_child(0) as VBoxContainer).add_theme_constant_override("separation", 8)
	return sc.get_child(0) as VBoxContainer


## The choices shown: the panel sized to them and centred in the window, a margin all round (more than fit: it
## scrolls); W / S (A / D) step through them, Space / Enter picks one, Esc says farewell (talk_keys.gd).
func _talk_show() -> void:
	_talk_box()
	_talk_menu.show()
	_talk_keys()
	_talk_fit.call_deferred()


## The talk's keys (made if missing - after a hot reload too): talk_keys.gd.
func _talk_keys() -> void:
	if _talk_layer.get_node_or_null("TalkKeys") == null:
		var k: Node = load("res://scripts/ui/talk_keys.gd").new()
		k.name = "TalkKeys"
		k.set("menu", _talk_menu)
		k.set("cosmos", self)
		k.set("dialogue", _dialogue)
		_talk_layer.add_child(k)


## Esc in a talk: out of it at once - its line and its choices gone, you back on your feet (a station's person turned
## back to their work).
func talk_quit() -> void:
	if _dialogue:
		_dialogue.abort()
	if _talker >= 0:
		_port_end()
	else:
		_talk_end()


const TALK_MARGIN := 64.0   # (px: the talk's choices kept this far inside the window)


func _talk_fit() -> void:
	if not is_instance_valid(_talk_menu) or not _talk_menu.visible:
		return
	var box := _talk_box()
	for c in box.get_children():   # (the last choices, freed only after this: out of the measure - else the panel kept the longest list's height)
		if c.is_queued_for_deletion():
			box.remove_child(c)
	var sc := box.get_parent() as ScrollContainer
	var vs := get_viewport().get_visible_rect().size
	var need := box.get_combined_minimum_size()
	var pad := Vector2(40, 40)   # (the panel's own border and padding)
	var w := clampf(maxf(need.x, 520.0), 0.0, vs.x - TALK_MARGIN * 2.0 - pad.x)
	var h := minf(need.y, vs.y - TALK_MARGIN * 2.0 - pad.y)
	sc.custom_minimum_size = Vector2(w, h)
	_talk_menu.set_anchors_preset(Control.PRESET_CENTER)
	_talk_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_talk_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_talk_menu.offset_left = 0.0
	_talk_menu.offset_right = 0.0
	_talk_menu.offset_top = 0.0
	_talk_menu.offset_bottom = 0.0
	_talk_menu.reset_size()
	var sz := _talk_menu.size
	_talk_menu.offset_left = -sz.x * 0.5
	_talk_menu.offset_right = sz.x * 0.5
	_talk_menu.offset_top = -sz.y * 0.5
	_talk_menu.offset_bottom = sz.y * 0.5


func _talk_ui() -> void:
	if _talk_layer == null:
		_talk_layer = CanvasLayer.new()
		_talk_layer.layer = 6
		_talk_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_talk_layer)
		_dialogue = preload("res://scripts/ui/dialogue.gd").new()
		_talk_layer.add_child(_dialogue)
		_talk_menu = PanelContainer.new()
		_talk_menu.add_theme_stylebox_override("panel", NeonTheme.box(NeonTheme.HEAD))   # (the game's theme)
		_talk_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_talk_menu.offset_left = -300
		_talk_menu.offset_right = 300
		_talk_menu.offset_top = -420
		_talk_menu.offset_bottom = -160
		_talk_layer.add_child(_talk_menu)
	_talk_box()
	_talk_keys()
	if walker:
		walker.control = false
		walker.drive = {}
	_talk_menu.hide()


func talk_port(i: int) -> void:
	if hangar == null or i < 0 or i >= hangar.people.size():
		return
	_talker = i
	hangar.face(i, hangar.to_local(walker.global_position) if walker else Vector3.ZERO, true)
	_talk_ui()
	var p: Dictionary = hangar.people[i]
	_dialogue.play([[_talker_name(), _port_line("hello", str(p["role"]))]], _port_choices)


func _talker_name() -> String:
	var p: Dictionary = hangar.people[_talker]
	return "%s, %s" % [p["name"], hangar.role_name(_talker).to_lower()]


func _port_line(kind: String, role: String) -> String:
	var own := str(hangar.call("staff_line", kind, role)) if hangar and is_instance_valid(hangar) and hangar.has_method("staff_line") else ""
	if own != "":
		return own   # (a line of their own: the warehouse's foreman - CosmosHangar.staff_line)
	var st_name := label_of(port_station()) if port_station() else "the station"
	var t: String = PORT_LINES.get(kind, {}).get(role, "")
	return t % st_name if t.contains("%s") else t


func _port_choices() -> void:
	if hangar == null or _talker < 0:
		_talk_end()
		return
	var p: Dictionary = hangar.people[_talker]
	var role := str(p["role"])
	var box: VBoxContainer = _talk_box()
	for c in box.get_children():
		box.remove_child(c)   # (out at once: the first choice below is the new one, the panel measured without the old)
		c.queue_free()
	var add := func(text: String, then: Callable):
		var b := Button.new()
		b.text = text
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		b.pressed.connect(func():
			_talk_menu.hide()
			then.call())
		box.add_child(b)
	var who := _talker_name()
	var life: Array = People.story(str(p.get("pid", "")))
	if life.is_empty():
		add.call("Who are you?", func(): _dialogue.play([[who, _port_line("who", role)]], _port_choices))
	else:   # (their own life: their work, their ship and where it's bound, their family, their friends, lately)
		add.call("Who are you?", func(): _dialogue.play(life.map(func(l): return [who, l]), _port_choices))
	add.call("Any news?", func(): _dialogue.play([[who, _port_news()]], _port_choices))
	if role != "guard":
		add.call("Any work for me?", _port_work)
	for ch in sandbox.port_choices(role, who):   # (a package for this station; bounty vouchers)
		add.call(ch[0], ch[1])
	add.call("Farewell", func(): _dialogue.play([[who, "Fair winds, captain."]], _port_end))
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_talk_show()
	(box.get_child(0) as Button).grab_focus.call_deferred()


## The latest of the sector's news (Galaxy.news), as they tell it.
func _port_news() -> String:
	var n: Array = Galaxy.news
	if n.is_empty():
		return "Quiet lanes lately. Too quiet, some say."
	var picks: Array = []
	for k in range(n.size() - 1, maxi(-1, n.size() - 3), -1):
		picks.append(str(n[k].get("text", "")))
	return "They say: " + " And: ".join(picks)


## One of the station's missions (its own pick of them), offered.
func _port_work() -> void:
	var who := _talker_name()
	var pst := port_station()
	if pst == null:
		_port_choices()
		return
	if port_refusal() != "":   # (a fine owed to its empire: no work for you here)
		_dialogue.play([[who, port_refusal()]], _port_choices)
		return
	var list: Array = CosmosGame.missions.offers_for(str(pst.record.get("name", "")), str(pst.record.get("empire", "")))
	if list.is_empty():
		_dialogue.play([[who, "Nothing today. Ask again when the haulers come in."]], _port_choices)
		return
	var m: Dictionary = list[(_talker * 3 + hangar.people.size()) % list.size()]
	if not CosmosGame.missions.available(m):
		_dialogue.play([[who, "I'd have work, but not for someone the %s doesn't trust yet. %s" % [Galaxy.empire_name(str(m.get("empire", ""))), CosmosGame.missions.required_text(m)]]], _port_choices)
		return
	_dialogue.play([[who, "%s - %s Pays %s." % [m["title"], m.get("desc", ""), CosmosGame.missions.reward_text(m)]]], func():
		var box: VBoxContainer = _talk_box()
		for c in box.get_children():
			box.remove_child(c)   # (out at once: the first choice below is the new one, the panel measured without the old)
			c.queue_free()
		for pick in [["Accept", true], ["Not now", false]]:
			var b := Button.new()
			b.text = pick[0]
			b.process_mode = Node.PROCESS_MODE_ALWAYS
			var yes: bool = pick[1]
			b.pressed.connect(func():
				_talk_menu.hide()
				if yes and CosmosGame.missions.accept(m):
					hud.flash("Mission accepted: %s" % m["title"], 4.0)
					_dialogue.play([[who, "Good. Don't make me regret it."]], _port_choices)
				elif yes:
					_dialogue.play([[who, "You've too much on your plate already, captain."]], _port_choices)
				else:
					_dialogue.play([[who, "Suit yourself."]], _port_choices))
			box.add_child(b)
		get_tree().paused = true
		_talk_show()
		(box.get_child(0) as Button).grab_focus.call_deferred())


func hail_station(st: CosmosStation, siege: bool) -> void:
	_hail_st = st
	_talk_ui()
	var who := "%s command" % label_of(st)
	var foes: Array = Fleets.besiegers(system_id).filter(func(e): return Galaxy.at_war(e, str(st.record.get("empire", ""))))
	var line := ("Any ship, any ship! %s is under attack by the %s. We need every gun we can get - the pay is good." % [label_of(st), Galaxy.empire_name(foes[0])]) if siege and not foes.is_empty() \
		else ("%s is burning - our crews need materials for the repairs. We'll pay well for them." % label_of(st))
	_dialogue.play([[who, line]], _hail_choices)


func _hail_choices() -> void:
	var st := _hail_st
	if st == null or not is_instance_valid(st):
		_talk_end()
		return
	var who := "%s command" % label_of(st)
	var rec_st: Dictionary = Galaxy.stations.get(str(st.record.get("id", "")), st.record)
	var jobs: Array = CosmosGame.missions.crisis_offers(rec_st, str(st.record.get("empire", ""))).filter(func(m): return not CosmosGame.missions.active.has(m))
	var box: VBoxContainer = _talk_box()
	for c in box.get_children():
		box.remove_child(c)   # (out at once: the first choice below is the new one, the panel measured without the old)
		c.queue_free()
	for m in jobs.slice(0, 3):
		var b := Button.new()
		b.text = "%s (%s)" % [m["title"], CosmosGame.missions.reward_text(m)]
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		var mm: Dictionary = m
		b.pressed.connect(func():
			_talk_menu.hide()
			if CosmosGame.missions.accept(mm):
				hud.flash("Mission accepted: %s" % mm["title"], 4.0)
				_dialogue.play([[who, "%s Thank you, captain." % mm.get("desc", "")]], _talk_end)
			else:
				_dialogue.play([[who, "You can't take that on now, captain."]], _hail_choices))
		box.add_child(b)
	var no := Button.new()
	no.text = "Not now"
	no.process_mode = Node.PROCESS_MODE_ALWAYS
	no.pressed.connect(func():
		_talk_menu.hide()
		_dialogue.play([[who, "Then fly safe - and stay clear of the fighting."]], _talk_end))
	box.add_child(no)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_talk_show()
	(box.get_child(0) as Button).grab_focus.call_deferred()


func talk_person(pid: String) -> void:
	var p := People.person(pid)
	if p.is_empty():
		return
	_person_id = pid
	_talk_ui()
	_dialogue.play([[_person_title(), "Well met, stranger."]], _person_choices)


func _person_title() -> String:
	var p := People.person(_person_id)
	return "%s, %s" % [People.full_name(p), People.job_name(p)]


func _person_choices() -> void:
	var box: VBoxContainer = _talk_box()
	for c in box.get_children():
		box.remove_child(c)   # (out at once: the first choice below is the new one, the panel measured without the old)
		c.queue_free()
	var who := _person_title()
	for pick in [["Who are you?", func(): _dialogue.play(People.story(_person_id).map(func(l): return [who, l]), _person_choices)],
			["Any news?", func(): _dialogue.play([[who, _port_news()]], _person_choices)],
			["Farewell", func(): _dialogue.play([[who, "Go well."]], _talk_end)]]:
		var b := Button.new()
		b.text = pick[0]
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		var then: Callable = pick[1]
		b.pressed.connect(func():
			_talk_menu.hide()
			then.call())
		box.add_child(b)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_talk_show()
	(box.get_child(0) as Button).grab_focus.call_deferred()


func _port_end() -> void:
	if hangar and _talker >= 0 and _talker < hangar.people.size():
		hangar.face(_talker, Vector3.ZERO, false)
	_talker = -1
	_talk_end()


func _talk_choices() -> void:
	var G: Dictionary = QuestData.GIVER
	var q: CosmosQuest = CosmosGame.quest
	var box: VBoxContainer = _talk_box()
	for c in box.get_children():
		box.remove_child(c)   # (out at once: the first choice below is the new one, the panel measured without the old)
		c.queue_free()
	var add := func(text: String, then: Callable):
		var b := Button.new()
		b.text = text
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		b.pressed.connect(func():
			_talk_menu.hide()
			then.call())
		box.add_child(b)
	for t in G.get("topics", []):
		var lines: Array = t["lines"]
		add.call(str(t["ask"]), func(): _dialogue.play(lines, _talk_choices))
	if q and q.stage < 0 and not q.finished:
		add.call(str(G.get("quest_ask", "The quest")), func(): _dialogue.play(G.get("offer", []), _quest_choice))
	elif q and not q.finished:
		add.call(str(G.get("quest_ask_later", "The thread")), func():
			_dialogue.play(G.get("later", []) + [[QuestData.KILON, q.objective_text()]], _talk_choices))
	elif q:
		add.call(str(G.get("quest_ask_later", "The thread")), func(): _dialogue.play(G.get("done", []), _talk_choices))
	add.call("Farewell", func(): _dialogue.play(G.get("farewell", []), _talk_end))
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_talk_show()
	(box.get_child(0) as Button).grab_focus.call_deferred()


func _quest_choice() -> void:
	var G: Dictionary = QuestData.GIVER
	var box: VBoxContainer = _talk_box()
	for c in box.get_children():
		box.remove_child(c)   # (out at once: the first choice below is the new one, the panel measured without the old)
		c.queue_free()
	for pick in [["Accept", true], ["Not now", false]]:
		var b := Button.new()
		b.text = pick[0]
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		var yes: bool = pick[1]
		b.pressed.connect(func():
			_talk_menu.hide()
			if yes:
				CosmosGame.quest.stage = 0
				hud.flash("Main quest: %s" % str(G.get("quest_title", "")), 4.0)
				var first: Array = CosmosGame.quest.current().get("dialogue", [])
				_dialogue.play(G.get("accepted", []) + first, _talk_choices)
			else:
				_dialogue.play(G.get("declined", []), _talk_choices))
		box.add_child(b)
	get_tree().paused = true
	_talk_show()


## A conversation: `lines` ([[who, text]...]) said, then `choices` ([[text, Callable]...])
## offered - each one closes the menu and runs (talking on, or ending it); none: it ends.
func converse(lines: Array, choices: Array) -> void:
	_talk_ui()
	_dialogue.play(lines, func(): _offer(choices))


func _offer(choices: Array) -> void:
	if choices.is_empty():
		_talk_end()
		return
	var box: VBoxContainer = _talk_box()
	for c in box.get_children():
		box.remove_child(c)   # (out at once: the first choice below is the new one, the panel measured without the old)
		c.queue_free()
	for ch in choices:
		var b := Button.new()
		b.text = str(ch[0])
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		var then: Callable = ch[1]
		b.pressed.connect(func():
			_talk_menu.hide()
			then.call())
		box.add_child(b)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_talk_show()
	(box.get_child(0) as Button).grab_focus.call_deferred()


## What a left click on foot does here, if anything: [text, action] - the grab hand at
## the crosshair (CosmosHud) - or [] (the click fires).
func interaction() -> Array:
	if walker == null:
		return []
	var t := terminal_here()
	if not t.is_empty():
		return t
	if walker.deck == ship.interior and ship.interior.at_seat(ship.interior.to_local(walker.global_position)):
		return ["Take the controls", "board"]
	return []


## The left click on foot: does what's in reach (true), or nothing (false: it fires).
func interact() -> bool:
	var t := interaction()
	if t.is_empty():
		return false
	if t[1] is String and t[1] == "board":   # (a terminal's is its index - a number: never compared with a word)
		board()
	else:
		use_terminal(t)
	return true


## Something you did, for the tutorial to note (CosmosTutor).
func note_event(e: String) -> void:
	if tutor:
		tutor.on_event(e)


func _talk_end() -> void:
	_talk_menu.hide()
	get_tree().paused = false
	if walker:
		walker.control = true
		walker.set_meta("jump_spent", true)   # (the key that closed it - Space - not a jump too: spent till it's let go; the game was paused, the walker never saw it)
	if _may_capture() and not (pause_menu and pause_menu.visible) and not (_dialogue and _dialogue.visible):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED   # (the talk over: the mouse yours to steer with again, no click needed)


# --- Space monsters --------------------------------------------------------------------

## The lairs near you: their creatures out (and back in when you're far).
func _lairs_tick() -> void:
	monsters = monsters.filter(func(x): return is_instance_valid(x) and not x.dead)
	if docked:
		return
	var f := focus().global_position
	for lr: CosmosLair in lairs:
		if not is_instance_valid(lr):
			continue
		var d := lr.global_position.distance_to(f)
		if d < LAIR_NEAR and not is_instance_valid(lr.monster):
			var m := CosmosMonster.new()
			m.setup(lr.kind(), self, int(lr.sig.get("seed", 1)), lr.sig)
			world.add_child(m)
			m.global_position = lr.global_position
			m.lair = lr.global_position
			lr.monster = m
			monsters.append(m)
		elif d > LAIR_NEAR * 2.2 and is_instance_valid(lr.monster) and lr.monster.global_position.distance_to(f) > LAIR_NEAR * 2.0:
			monsters.erase(lr.monster)
			lr.monster.queue_free()
			lr.monster = null


func monster_died(m: CosmosMonster) -> void:
	monsters.erase(m)
	if target == m:
		target = null
	var bounty := int(4000.0 * m.mult)
	CosmosGame.data.add_credits(bounty)
	m.signal_rec["done"] = true
	for lr: CosmosLair in lairs.duplicate():
		if lr.monster == m:
			lairs.erase(lr)
			lr.queue_free()
	hud.flash("%s slain - %d dr from the bio-signature's bounty" % [m.label, bounty], 4.0)


# --- Towns -------------------------------------------------------------------------

## The towns of the planet you're near: built as you come within TOWN_NEAR
## (on a worker - CosmosTown.poll brings them in), freed as you leave; their
## people out in the streets when you're close.
func _towns_tick() -> void:
	var f := focus().global_position
	TownLamps.of(self)   # (their lamps' light by night: made the first time - after a hot reload too)
	load("res://scripts/world/life/town_doors.gd").of(self)   # (their doorways' doors, swinging: the same)
	load("res://scripts/world/life/town_signs.gd").of(self)   # (the signposts by their service buildings: the same)
	load("res://scripts/world/life/town_farms.gd").of(self)   # (the cities' farmland round them: the same)
	if CosmosWarm.in_or_ask(CosmosWarm.MEGA):   # (the megaship's fleet: made the first time - after a hot reload too - once its scripts are in)
		load("res://scripts/world/space/mega_fleet.gd").of(self)
	CosmosLandingField.of(self)   # (their landing pads and the ships on them: made the first time - after a hot reload too)
	for pl: CosmosPlanet in planets:
		if pl.towns.is_empty():
			continue
		var near := pl.global_position.distance_to(f) < pl.radius + TOWN_NEAR * 2.0
		if not _towns.has(pl):
			if not near:
				continue
			var list: Array = []
			list.resize(pl.towns.size())
			_towns[pl] = list
		var list: Array = _towns[pl]
		for i in pl.towns.size():
			var s: Dictionary = pl.towns[i]
			if near and list[i] == null:   # (its marker: a node while you're near its planet)
				var xf := CosmosTown.frame(s, pl.radius)
				var t := CosmosTown.new()
				t.setup(pl, s)
				pl.add_child(t)   # (on its world: it goes round the star with it and turns with it, nothing to carry)
				t.transform = xf   # (planet-local)
				list[i] = t
			elif not near and list[i] != null:
				(list[i] as Node).queue_free()
				list[i] = null
			if list[i] == null:
				continue
			var town: CosmosTown = list[i]
			var d := town.global_position.distance_to(f)
			if TownPlaces.CIVIC.stale(town):   # (built before its civic buildings were - town_civic.gd: rebuilt in place)
				town.want(false)
			elif town.built and not town.wet.is_empty() and int(town.get_meta("canal_v", 0)) != TownCanal.FLOOR_V and town._dug_ready():
				town.remake()   # (built with older canals - TownCanal.FLOOR_V: made again in place, nobody on it let fall)
			if d < TOWN_NEAR:
				town.want(true)
			elif d > TOWN_NEAR * 1.4:
				town.want(false)
			if town.built:
				_town_people(town, d)
		if not near:
			_towns.erase(pl)
	for x in citizens:
		if is_instance_valid(x) and not is_instance_valid(x.town):
			x.queue_free()   # (its town gone)
	citizens = citizens.filter(func(x): return is_instance_valid(x) and is_instance_valid(x.town))


## A town's people: out about its streets within 400 m (one more a tick - the field's first), gone past 600.
func _town_people(t: CosmosTown, d: float) -> void:
	citizens = citizens.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion())
	var mine := citizens.filter(func(x): return x.town == t)
	load("res://scripts/world/life/town_homes.gd").tick(self, t, d)   # (its households at home: town_homes.gd)
	if d > 600.0:
		for x in mine:
			x.queue_free()
		return
	if str(t.site["kind"]) == "city" and d < 400.0 and t.built and not CosmosSandbox.ROLES.keys().all(func(r): return mine.any(func(x): return x.role == r)):
		for sp in CosmosSandbox.spots():   # (the city's ore buyer, courier's office and local pilot, by its landing field - each one missing)
			if mine.any(func(x): return x.role == sp[0]) or (sp[0] == "pilot" and sandbox and sandbox.pilot_busy(t)):
				continue   # (there - or the pilot gone aboard his hired ship, still on the field)
			var k := CosmosNpc.new()
			k.cosmos = self
			k.citizen_of(t, hash(str(t.site["name"]) + str(sp[0])), str(sp[0]))
			world.add_child(k)
			k.global_position = t.to_global(t.port + (sp[1] as Vector3))
			citizens.append(k)
			return   # (one person a tick: each made and dressed in a frame of its own, not four in one)
	if d < 400.0 and TownPlaces.CIVIC.people_tick(self, t, mine):
		return   # (its mayor, its guardhouse's guards and prisoners, its market's traders - town_civic.gd: one a tick)
	mine = mine.filter(func(x): return not x.role in CosmosSandbox.ROLES and x.role != "captain" and x.role != "warden" and not x.has_meta("civic"))   # (its own people: not the field's, nor the pilots ashore off its pads, nor its civic people at their posts)
	var want := 9 if str(t.site["kind"]) == "city" else 5
	if d < 400.0 and mine.size() < want and not t.spots.is_empty():
		# (one of its own people - the town's residents (People): out in its streets, their face their own)
		var key := "%s:%s" % [str(t.planet.rec.get("id", "")), str(t.site.get("name", ""))]
		var folk: Array = People.town_folk(key, str(t.site.get("empire", "")), str(t.site["kind"]) == "city") if People.populated else []
		var out: Array = mine.map(func(x): return x.pid)
		var home: Dictionary = t.get_meta("home_pids", {})   # (those at home indoors - town_homes.gd - not out in the streets too)
		folk = folk.filter(func(i): return not i in out and not home.has(i))
		var pid: String = folk[_life_rng.randi() % folk.size()] if not folk.is_empty() else ""
		var npc := CosmosNpc.new()
		npc.cosmos = self
		npc.citizen_of(t, hash(pid) if pid != "" else _life_rng.randi())
		if pid != "":
			npc.pid = pid
			npc.label = "%s, %s" % [People.full_name(People.person(pid)), People.job_name(People.person(pid))]
		world.add_child(npc)
		var at: Vector3 = t.spots[_life_rng.randi() % t.spots.size()]
		npc.global_position = t.to_global(at)
		citizens.append(npc)


func _indoor_light() -> void:
	var inside := dungeon != null and is_instance_valid(walker)   # (the lamp over you on foot - aboard, none)
	if not inside and walker and walker.deck == null and walker.planet:
		var t := town_at(walker.planet, walker.global_position)
		inside = t != null and t.indoors(t.to_local(walker.global_position))
		if not inside and builds:
			inside = builds.indoors(walker.global_position)
	if inside and _lamp == null:
		_lamp = OmniLight3D.new()
		_lamp.light_color = Color(1.0, 0.82, 0.6)
		_lamp.light_energy = 1.6
		_lamp.omni_range = 11.0
		_lamp.omni_attenuation = 0.8
		_lamp.shadow_enabled = false
		world.add_child(_lamp)
	if _lamp:
		_lamp.visible = inside
		var maze := dungeon != null and dungeon.maze   # (the Labyrinth: your lamp brighter, further)
		_lamp.light_energy = 2.6 if maze else 1.6
		_lamp.omni_range = 16.0 if maze else 11.0
		if inside:
			_lamp.global_position = walker.global_position + walker.up() * 2.3


## The towns' floors under planet-local `local` (steps, roofs: what's not
## above its feet + a step): metres above the radius, or -INF.
func town_floor(pl: CosmosPlanet, local: Vector3) -> float:
	var best := -INF
	for t in _towns.get(pl, []):
		if t == null or not t.built:
			continue
		var tl: Vector3 = t.to_local(pl.to_global(local))
		var r: float = t.site["r"]
		if absf(tl.x) > r or absf(tl.z) > r:
			continue
		var top: float = t.walk_floor(tl)   # (what's built under you - down in a canal: its bed, its steps; -INF: the world's ground)
		if top > -INF:
			best = maxf(best, (t.to_global(Vector3(tl.x, top, tl.z)) - pl.global_position).length() - pl.radius)
	if builds:   # (and what you've built)
		best = maxf(best, builds.floor_at(pl, local))
	var farms := get_node_or_null("Farmland")   # (the farmland's farmhouses and market: their terraces, their floors - town_farms.gd)
	if farms:
		best = maxf(best, farms.floor_at(pl, local))
	for d: CosmosDungeon in dungeons_live():   # (a dungeon's floors: its dais, its steps)
		if d.planet == pl:
			var dl: Vector3 = d.to_local(pl.to_global(local))
			if d.inside(dl):
				var top: float = d.floor_top(dl)
				if top > -49.0:
					best = maxf(best, (d.to_global(Vector3(dl.x, top, dl.z)) - pl.global_position).length() - pl.radius)
	return best


## The town that `p` (global) is in, or null.
## Animals keep out of towns: at `local` (planet-local) within `margin` m of a town's
## edge (its site's reach), the way out of it (planet-local, along the ground) - else ZERO.
func town_keep_out(pl: CosmosPlanet, local: Vector3, margin: float) -> Vector3:
	if pl == null:
		return Vector3.ZERO
	var u := local.normalized()
	for t: Dictionary in pl.towns:
		var c: Vector3 = (t["dir"] as Vector3) * pl.radius
		var off := local - c
		off -= u * off.dot(u)
		var reach := float(t["r"]) * 1.42 + margin   # (its square site's corner, and the margin)
		if off.length() < reach:
			return off.normalized() if off.length() > 0.01 else u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	return Vector3.ZERO


func town_at(pl: CosmosPlanet, p: Vector3) -> CosmosTown:
	for t in _towns.get(pl, []):
		if t != null and t.built:
			var tl: Vector3 = t.to_local(p)
			var r: float = t.site["r"]
			if absf(tl.x) < r and absf(tl.z) < r and tl.y < 40.0:
				return t
	return null
