extends RefCounted

const State := preload("res://scripts/autoload/GameState.gd")
const ME := GameState.HOST_PLAYER_ID

func test_entrance_without_a_key() -> String:
	var area := WalkArea.get_area(LavaCrawl.ID)
	var fresh := WalkAreaState.new(area)
	var cell := EchoHoles.CELL
	if not fresh.reachable(area.spawn_cell).has(cell) or not area.is_solid(cell + Vector2i.UP):
		return "No walk to the wall on the unopened crawl."
	var busy: Array = [area.spawn_cell, area.hatch_cell] + Meetings.CAVES.lava_goat.cells
	for target: Array in area.targets():
		busy.append(target[2])
	for thing: Dictionary in area.nodes + area.doors + area.pieces + area.caches + area.fishing_spots + SideRooms.doors_of(area.id):
		busy.append(thing.cell)
		busy.append(thing.get("pad", thing.cell))
	for other: Vector2i in busy:
		if EchoHoles.near(area.cell_to_world(other)):
			return "Shares a stop with %s" % other
	return ""

func test_four_readable_drawings_for_two_hundred_days() -> String:
	for day: int in 200:
		for which: int in 3:
			var hole := EchoHoles.new(84, day, which)
			var again := EchoHoles.new(84, day, which)
			if hole.drawings != again.drawings or hole.right != again.right or hole.strip.size() != which + 2:
				return "Different days for two players."
			if hole.drawings.size() != 4 or hole.drawings[hole.right] != hole.strip:
				return "Missing drawing."
			for i: int in 4:
				var steps: Array[int] = []
				for ledge: Vector2i in hole.drawings[i]:
					if ledge.x <= steps.size() or ledge.x > 8 or ledge.y not in [0, 1]:
						return "Echo hidden on strip."
					steps.resize(ledge.x)
					steps[ledge.x - 1] = 1 + ledge.y
				for j: int in i:
					var same: bool = true
					for other: Vector2i in hole.drawings[j]:
						if other.x > steps.size() or steps[other.x - 1] != 1 + other.y:
							same = false
					if same:
						return "Indistinguishable drawings on day %d." % day
				var expected: String = ""
				for k: int in hole.strip.size():
					var a: Vector2i = hole.drawings[i][k]
					var b: Vector2i = hole.strip[k]
					if a != b:
						expected = ["sooner", "later", "louder", "softer"][0 if a.x < b.x else (1 if a.x > b.x else (2 if a.y > b.y else 3))]
						if ["first", "second", "third", "fourth"][k] not in hole.clue(i):
							return "Wrong ledge in clue."
						break
				if (expected == "") != (i == hole.right) or not hole.clue(i).ends_with(expected + "." if expected else ""):
					return "Wrong clue."
	return ""

func test_answers_without_repeats() -> String:
	var seen: Array[String] = []
	for i: int in 15:
		var line := EchoHoles.answer(72, i)
		if line in seen or line.is_empty() or line.length() > 70 or line != EchoHoles.answer(72, i + 15):
			return "Answer out of order or too long."
		seen.append(line)
	return ""

func _host(check: Callable) -> String:
	var f := State.new()
	f.build_registry()
	f.set_world_seed(84)
	var commands: Node = FarmCommands.get_script().new()
	commands.state = f
	f.walkers_node = CoopWalkers.get_script().new()
	commands.walkers = f.walkers_node
	f.player_places[ME] = [LavaHub.ZONE, 0]
	var at := EchoHoles.site()
	f.walkers_node.in_area[ME] = {"area": LavaCrawl.ID, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}
	var time := GameClock.elapsed_days
	var answer: String = check.call(f, commands, GameClock.get_day_index())
	GameClock.elapsed_days = time
	f.walkers_node.free()
	commands.free()
	f.free()
	return answer

func test_host_place_and_proof_or_no_change() -> String:
	return _host(func(f: State, commands: Node, day: int) -> String:
		var at := EchoHoles.site()
		var right := EchoHoles.new(84, day, 0).right
		for bad: String in ["place", "area", "far", "riding", "nan", "unknown", "args"]:
			var pos: Dictionary = f.walkers_node.in_area[ME]
			pos.area = IceCrawl.ID if bad == "area" else LavaCrawl.ID
			pos.pose[0] = NAN if bad == "nan" else at.x + (2.61 if bad == "far" else 0.0)
			f.player_places[ME] = [ZonePresence.FARM if bad == "place" else LavaHub.ZONE, 0]
			f.walkers_node.riding.clear()
			if bad == "riding":
				f.walkers_node.riding[ME] = "rover"
			var before := var_to_bytes(f.farm_to_dict())
			var cases: Array = [[day, 0, right]]
			if bad == "args":
				cases = [[], [day, 0, 4], [day, -1, right], [day - 1, 0, right], [day, 0, right ^ 1],
					[NAN, 0, right], [day, {}, right], [day, 0, "x".repeat(200)], [day, 0, right, 0]]
			for args: Array in cases:
				if commands.execute("player_99" if bad == "unknown" else ME, &"chart_echo", args) == "" or before != var_to_bytes(f.farm_to_dict()):
					return "Paid or changed the farm for " + bad
		return "")

func test_three_holes_a_day_and_clock_rollback() -> String:
	return _host(func(f: State, commands: Node, _day: int) -> String:
		for day: int in [0, 1, 4, 2, 3, 4, 5]:
			GameClock.elapsed_days = day - 1
			var before := f.echo_total
			var xp := f.skill_xp("spelunking")
			var due: bool = day > f.echo_charts.get(ME, {}).get("day", -1)
			for attempt: int in 5:
				var index: int = [0, 1, 2, 3, 1][attempt]
				var pick := EchoHoles.new(84, day, mini(index, 2)).right
				var saved := var_to_bytes(f.farm_to_dict())
				var answer: String = commands.execute(ME, &"chart_echo", [day, index, pick])
				if (answer == "") != (due and attempt < 3):
					return "Unexpected daily payment on %d for %d. %s" % [day, index, answer]
				if answer != "" and saved != var_to_bytes(f.farm_to_dict()):
					return "A refusal changed the save."
			var gain := f.skill_xp("spelunking") - xp
			if f.echo_total != before + (3 if due else 0) or gain != (6 if due else 0) or gain > 2 * int(Forage.KINDS.stone.xp) or f.echo_charts[ME].full * 3 != f.echo_total:
				return "Wrong pay or day count."
			var book: Dictionary = bytes_to_var(var_to_bytes(f.farm_to_dict()))
			if f.farm_from_dict(book) != "" or book.echo_charts != f.echo_charts:
				return "A farm refused its own chart."
			f.player_places[ME] = [LavaHub.ZONE, 0]
		return "")

func test_optional_and_bad_books() -> String:
	return _host(func(f: State, _commands: Node, day: int) -> String:
		f.echo_total = 1
		f.echo_charts[ME] = {"total": 1, "mask": 2, "day": day, "full": 0}
		var book := f.farm_to_dict()
		for key: String in ["day", "mask", "full", "total", "echo_total", "echo_charts"]:
			for bad: Variant in [-1, NAN, 0.1, null, "1", 1000000001, [], {"oops": 1}]:
				var damaged := book.duplicate(true)
				var where: Dictionary = damaged if key.begins_with("echo") else damaged.echo_charts[ME]
				where[key] = bad
				if f.farm_dict_problem(damaged) == "":
					return "Accepted bad " + key
		book.erase("echo_charts")
		book.erase("echo_total")
		if f.farm_from_dict(book) != "" or f.echo_total or not f.echo_charts.is_empty():
			return "An old farm kept a chart."
		return "")
