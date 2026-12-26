extends RefCounted

const C := preload("res://scripts/world/play_it_back.gd")
const Lamp := preload("res://tests/test_lamp_strings.gd")
const Town := Lamp.Town
const ME := Town.ME
const ACTION := &"play_it_back"

func test_programme() -> String:
	for world: int in [0, -145, 753]:
		var titles: Array[String] = []
		for i: int in 15:
			var name := C.title(world, i)
			if name in titles or name.is_empty() or name.length() > 60 or name != C.title(world, i + 15):
				return "Title repeated or lost."
			titles.append(name)
		for day: int in 60:
			for slot: int in 3:
				var tune := C.tune(world, day, slot)
				if tune != C.tune(world, day, slot) or tune.length() != [4, 5, 7][slot] or tune[-1] not in "13":
					return "Bad draw or ending."
				for i: int in tune.length():
					if tune[i] not in "12345" or (i and absi(int(tune[i]) - int(tune[i - 1])) not in [1, 2]):
						return "Bad step in " + tune
	return ""

func _args(farm: Node, slot: int = 0) -> Array:
	var day := GameClock.get_day_index()
	return [day, slot, C.tune(farm.world_seed, day, slot)]

func _refused(cmd: Node, args: Array, who: String = ME) -> bool:
	var before: Dictionary = cmd.state.farm_to_dict()
	var answer: Dictionary = cmd.execute(who, ACTION, args)
	return not answer.ok and before == cmd.state.farm_to_dict()

func test_host_compares_notes() -> String:
	return Lamp.new()._alone(func(farm: Node, cmd: Node) -> String:
		Lamp.Trip.stand(farm, ME, C.AT)
		var notes: String = _args(farm)[2]
		var wrong := ("2" if notes[0] == "1" else "1") + notes.substr(1)
		for args: Array in [[3,0,wrong], [3,1,notes], [3,0,"abcd"], [3,0,notes.repeat(100)], [3,0,""], [3,-1,notes],
				[3,0,NAN], [NAN,0,notes], [3,{},notes], [3,0,[]], [3,0], [], [3,0,notes,"neat"], [2,0,notes]]:
			if not _refused(cmd, args):
				return "Paid or changed state for %s." % [args]
		return "")

func test_must_be_here_on_foot() -> String:
	return Lamp.new()._alone(func(farm: Node, cmd: Node) -> String:
		for issue: String in ["far", "away", "riding", "missing", "nan", "bad", "unknown"]:
			var who := "player_19" if issue == "unknown" else ME
			Lamp.Trip.stand(farm, who, C.AT)
			cmd.walkers.riding.clear()
			match issue:
				"far": Lamp.Trip.stand(farm, who, C.AT + Vector2.RIGHT * 2.01)
				"away": farm.player_places.erase(who)
				"riding": cmd.walkers.riding[who] = GameState.ROVER
				"missing": cmd.walkers.on_moon.erase(who)
				"nan": cmd.walkers.on_moon[who].pose[2] = NAN
				"bad": cmd.walkers.on_moon[who].pose = ["x"]
			if not _refused(cmd, _args(farm), who):
				return "Paid despite " + issue
		return "")

func test_three_per_day() -> String:
	return Lamp.new()._alone(func(farm: Node, cmd: Node) -> String:
		Lamp.Trip.stand(farm, ME, C.AT)
		var credits: int = farm.credits
		for i: int in 3:
			var args := _args(farm, i)
			var answer: Dictionary = cmd.execute(ME, ACTION, args)
			if not answer.ok or answer.xp != i + 2 or not _refused(cmd, args):
				return "Did not pay exactly once for tune %d." % i
		if not _refused(cmd, [3,3,"123"]) or farm.chimes.total != 3 or farm.chimes.players[ME].sets != 1:
			return "Wrong daily limit."
		var xp: int = farm.skill_xp("relationships", ME)
		if 3 * Vector2(156, 156).length() / Walker.SPEED_MPS > 600 or xp > 3 * Forage.KINDS.stone.xp or xp != 9 or farm.credits != credits:
			return "Wrong pay or over forage budget."
		var old := _args(farm)
		GameClock.elapsed_days = 3
		return "" if _refused(cmd, old) and cmd.execute(ME, ACTION, _args(farm)).ok else "Lost the day boundary.")

func test_book_and_clock() -> String:
	return Lamp.new()._alone(func(farm: Node, cmd: Node) -> String:
		var book: Dictionary
		for day: int in [0, 1, 5, 3, 5, 6]:
			GameClock.elapsed_days = day
			Lamp.Trip.stand(farm, ME, C.AT)
			var paid: bool = cmd.execute(ME, ACTION, _args(farm)).ok
			if paid != (day != 3 and (day != 5 or farm.chimes.total == 3 and book.chimes.total == 2)):
				return "Clock paid twice or skipped."
			book = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			if farm.farm_from_dict(book.duplicate(true)) != "" or farm.chimes != book.chimes:
				return "Lost on load."
		var row: Dictionary = book.chimes.players[ME]
		var huge := {}
		for i: int in 66:
			huge["player_%d" % (i + 1)] = row
		for value: Variant in [null, [], 4, {"total": 66, "players": huge}, {"total": 1, "players": []},
				{"total": 1000000001, "players": {}}, {"total": 2, "players": {ME: row}}, {"total": 1, "players": {ME: 3}}]:
			var bad := book.duplicate(true)
			bad.chimes = value
			if farm.farm_from_dict(bad) == "" or farm.chimes != book.chimes:
				return "Loaded corrupt book."
		for key: String in ["count", "sets", "day", "mask", "extra"]:
			for v: Variant in [-1, "1", [], NAN, 1000000001]:
				var bad := book.duplicate(true)
				bad.chimes.players[ME][key] = v
				if farm.farm_from_dict(bad) == "" or farm.chimes != book.chimes:
					return "Loaded corrupt " + key
		book.chimes = {"total": 1, "players": {ME: {"count":1,"sets":0,"mask":1,"day":0}}}
		if farm.farm_from_dict(book.duplicate(true)) != "":
			return "Day zero rejected."
		book.erase("chimes")
		return "" if farm.farm_from_dict(book) == "" and farm.chimes.is_empty() else "Old book failed.")

func test_guest_late_join_and_forgetting() -> String:
	var net := Lamp.Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		Lamp.Trip.stand(farm, ME, C.AT)
		Lamp.Trip.stand(farm, who, C.AT + Vector2.RIGHT * (2.01 + CoopWalkers.AREA_SLACK_M))
		var args := _args(farm)
		var before: Dictionary = farm.farm_to_dict()
		if net._ask(guest, ACTION, args).ok or farm.farm_to_dict() != before:
			return "Guest too far."
		Lamp.Trip.stand(farm, who, C.AT + Vector2.RIGHT * 2.01)
		FarmCommands.guest = true
		var pending: Array = net._send(guest, ACTION, args)
		FarmCommands.guest = false
		var local: Dictionary = net._host_end.commands.execute(ME, ACTION, args)
		if not net._both(func() -> bool: return not pending.is_empty()) or not local.ok or not pending[0].ok:
			return "Simultaneous tunes failed."
		net._host_sync.tick(1000000)
		if not net._both(func() -> bool: return guest.commands.state.chimes == farm.chimes) or farm.skill_xp("relationships", who) != 2:
			return "Guest missed credit."
		var late: Node = net._join()
		if late == null or late.commands.state.chimes != farm.chimes:
			return "Missed on join."
		guest.leave()
		if not net._both(func() -> bool: return who not in net._host_end.players):
			return "Still connected."
		farm._forget_a_guest(net._host_end.players)
		net._host_sync.tick(2000000)
		if who in farm.chimes.players or farm.chimes.total != 2 or not net._both(func() -> bool: return late.commands.state.chimes == farm.chimes):
			return "Lost the corner or kept a guest."
		return farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict()))))

func test_corner_steps_and_cost() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var town := hub.get_node("Town") as HullabalooTown
		var triangles := 0
		var surfaces := 0
		for piece: MeshInstance3D in town.get_node("Chimes").find_children("*", "MeshInstance3D", true, false):
			triangles += MoonKit.triangles(piece.mesh)
			surfaces += piece.mesh.get_surface_count()
		print("Chimes: %d triangles in %d surfaces" % [triangles, surfaces])
		if triangles > 4500 or triangles < 1000 or surfaces != 6 or town.band.size() != 5:
			return "Bad corner budget."
		var steps := [1, 5, 12, 24, 40]
		for i: int in 5:
			for total: int in [steps[i] - 1, steps[i]]:
				GameState.chimes = {"total": total, "players": {ME: {"count": total, "sets": 0}}}
				GameState.chimes_changed.emit()
				for j: int in 5:
					if town.band[j].visible != (total >= steps[j]):
						return "Wrong addition at %d." % total
				if town.musicians.text.is_empty() != (total < 40):
					return "Names at the wrong step."
		GameState.player_loadouts["player_4"] = {"name":"[Oops\n"}
		GameState.chimes.players = {ME: {"count": 1}, "player_2":{"count":3}, "player_3":{"count":4}, "player_4":{"count":32}}
		GameState.chimes_changed.emit()
		return "" if town.musicians.text.begins_with("Oops") and town.musicians.text.split("\n").size() == 3 else "Bad names.")
