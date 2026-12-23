extends TestCase
## A new game's markets warmed up by the native library (native/src/economy.cpp) are the scripts' to the last bit.


func test_warm_up_the_same() -> void:
	if not ClassDB.class_exists(&"AtrEconomy"):
		check(not FileAccess.file_exists("res://native/bin/atrapos.linux.x86_64.so"), "the library's here: its class too")
		return
	Galaxy.new_game(false, false)
	var states: Array = Galaxy.STATES.keys()
	var i := 0
	for sid in Galaxy.stations:   # (every state of an empire's, and a war)
		Galaxy.systems[Galaxy.stations[sid]["system"]]["state"] = states[i % states.size()]
		i += 1
	Galaxy.war = Galaxy.war.duplicate()
	var start: Dictionary = Galaxy.stations.duplicate(true)
	var t0 := Time.get_ticks_usec()
	for sid in Galaxy.stations:
		for k in 60:
			Galaxy._economy_tick_station(sid, false)
	var t1 := Time.get_ticks_usec()
	var plain: Dictionary = Galaxy.stations
	Galaxy.stations = start
	for sid in start:
		Galaxy._economy_ticks_station(sid, 60)
	var t2 := Time.get_ticks_usec()
	print("economy warm-up, %d stations: scripts %.1f ms, native %.1f ms" % [start.size(), (t1 - t0) / 1000.0, (t2 - t1) / 1000.0])
	var off := 0
	for sid in plain:
		if (plain[sid]["stock"] as Dictionary).keys() != (start[sid]["stock"] as Dictionary).keys() or plain[sid]["efficiency"] != start[sid]["efficiency"]:
			off += 1
		for c in plain[sid]["stock"]:
			if float(plain[sid]["stock"][c]) != float(start[sid]["stock"][c]):
				off += 1
	check(off == 0, "the same stocks and output everywhere (%d differ)" % off)
	Galaxy.new_game(false, false)
