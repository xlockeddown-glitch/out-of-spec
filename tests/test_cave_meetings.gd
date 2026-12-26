extends RefCounted

const Deposits: GDScript = preload("res://tests/test_crawl_deposits.gd")
# Hash of all sixty daily farm layouts per seed, recorded on fc49c114.
const FARM: Dictionary[int, int] = {0: 3514921447, 7: 55196414, 99: 3800666714, 384: 84826835, 424242: 2764618102}


func test_sixty_days() -> String:
	var seen: Dictionary = {}
	for world_seed: int in FARM:
		var days: Array[int] = []
		var empty: Dictionary = {}
		for day: int in 60:
			days.append(hash(Meetings.for_day(world_seed, day)))
			var today := Meetings.cave_for_day(world_seed, day)
			if today.size() != 4 or today != Meetings.cave_for_day(world_seed, day):
				return "Expected four repeatable meetings on day %d." % day
			var caves: Array[String] = []
			var gifts := 0
			for m: Dictionary in today:
				if m.area in caves or m.id != m.kind or m.area != Meetings.CAVES[m.kind].area:
					return "Repeated or misplaced animal %s." % m
				caves.append(m.area)
				if m.gift in ["stone", "seed_stock"]:
					gifts += 1
				elif m.gift != "":
					return "Unknown gift."
				var area := WalkArea.get_area(m.area)
				var cell: Vector2i = m.cell
				if m.at != area.cell_to_world(cell):
					return "Off center."
				if cell not in seen.get_or_add(m.id, []):
					seen[m.id].append(cell)
					var why := _site(area, cell)
					if why != "":
						return "%s %s %s" % [area.id, cell, why]
			if gifts != 1:
				return "Expected one gift."
			for id: String in HandMining.NODES:
				empty[id] = 0 if id in caves else int(empty.get(id, 0)) + 1
				if empty[id] > 10:
					return id + " stayed empty."
		if hash(days) != FARM[world_seed]:
			return "Changed the farm draw for %d." % world_seed
	for kind: String in Meetings.CAVES:
		if seen.get(kind, []).size() != Meetings.CAVES[kind].cells.size():
			return "Not all sites came up for " + kind
	return ""


func _site(area: WalkArea, cell: Vector2i) -> String:
	if area.char_at(cell) != "." or cell.distance_to(area.hatch_cell) < 2 or cell in Deposits.new()._used(area):
		return "Occupied floor."
	if cell in area.thin_air or cell in area.blast.get("cells", []) or area.nodes.any(func(n: Dictionary) -> bool: return n.cell == cell):
		return "Hazard or deposit."
	var before := WalkAreaState.new(area).reachable(area.spawn_cell)
	if not before.erase(cell):
		return "Behind a puzzle."
	var blocked := Deposits.Blocked.new(area)
	blocked.excluded = cell
	return "" if blocked.reachable(area.spawn_cell) == before else "No way past."


const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID


func test_cave_checks_and_book() -> String:
	var held := GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 22)
	var farm: State = State.new()
	farm.build_registry()
	farm.set_world_seed(384)
	farm.walkers_node = CoopWalkers.get_script().new()
	var problem := _visit(farm)
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = held
	return problem


func _visit(farm: State) -> String:
	var today := Meetings.cave_for_day(farm.world_seed, 1)
	var m: Dictionary = today.filter(func(row: Dictionary) -> bool: return row.gift != "").front()
	var area := WalkArea.get_area(m.area)
	var calls: Array[bool] = []
	farm.meetings_changed.connect(func() -> void: calls.append(true))
	var moved := "It has moved on."
	var closer := "Walk a little closer."
	var at: Vector3 = m.at
	var pose := [at.x, at.y, at.z, 0.0, 0.0]
	var walkers: Node = farm.walkers_node
	farm.player_places[HOST] = [area.hub_place, 0]
	if farm.meet_animal(m.id, 1) != closer:
		return "Met from the hub."
	walkers.in_area[HOST] = {"area": "other_cave", "pose": pose}
	if farm.meet_animal(m.id, 1) != closer:
		return "Met in the wrong cave at matching coordinates."
	walkers.in_area[HOST].area = area.id
	farm.player_places.clear()
	if farm.meet_animal(m.id, 1) != closer:
		return "A stale cave pose on the farm counted."
	farm.player_places[HOST] = [area.hub_place, 0]
	pose[0] = at.x + WalkArea.REACH_M + 0.1
	if farm.meet_animal(m.id, 1) != closer:
		return "Met from too far away."
	pose[0] = at.x
	if farm.meet_animal("not_real", 1) != moved or farm.meet_animal(m.id, 2) != moved:
		return "Accepted a made-up or stale meeting."
	for kind: String in Meetings.CAVES:
		if not today.any(func(row: Dictionary) -> bool: return row.id == kind) and farm.meet_animal(kind, 1) != moved:
			return "Accepted an absent kind."
	var good := "stone" if m.gift == "stone" else FabRules.COLLECTIBLE_INPUT + "seed_stock"
	farm.stone = StonePieces.MAX_STONE
	farm.walk_collectibles["seed_stock"] = WalkAreaState.COUNT_MAX
	var full := TradeRules.room_problem(farm, good, 1)
	if full == "" or farm.meet_animal(m.id, 1) != full or not calls.is_empty() or not farm.animals_met.is_empty() or farm.skill_xp("taming", HOST) != 0:
		return "Refusals must be free and keep the meeting open."
	farm.stone = 0
	farm.walk_collectibles.clear()
	var line: String = DataManager.get_value(&"animals", "meetings/" + m.kind).lines[0]
	line += " There's something by its feet: %s." % TradeRules.good_name(good)
	if farm.meet_animal(m.id, 1) != line or farm.meet_animal(m.id, 1) != "You've already stopped here today.":
		return "Wrong first or second greeting."
	if calls.size() != 1 or TradeRules.stock(farm, good) != 1 or farm.skill_xp("taming", HOST) != 6 + Meetings.CAVES.keys().find(m.id):
		return "Expected one signal, one gift and personal XP."
	var book := farm.farm_to_dict()
	var old := book.duplicate(true)
	old.animals_met = {"day": 1, "players": {HOST: ["chicks_0", "pair_1"]}}
	if farm.farm_from_dict(old) != "" or farm.animals_met != old.animals_met:
		return "Lost a slice 703 record."
	old.animals_met.players[HOST].append_array([m.id, m.id])
	if not farm.farm_from_dict(old).contains("animals_met"):
		return "Accepted duplicate cave ids."
	if farm.farm_from_dict(book) != "" or not farm.met_today(m.id, HOST) or TradeRules.stock(farm, good) != 1:
		return "Lost a cave visit on load."
	GameClock.elapsed_days += 1
	return "" if farm.farm_to_dict().animals_met.is_empty() and not farm.met_today(m.id, HOST) else "Yesterday survived."


func test_seven_notebook_rows() -> String:
	var farm: State = State.new()
	farm.build_registry()
	var hidden := Notebook._animals(farm).slice(10)
	for kind: String in Meetings.CAVES:
		farm._award_xp("meet_" + kind, "player_2")
	var found := Notebook._animals(farm).slice(10)
	farm.free()
	if hidden.size() != 7 or found.size() != 7:
		return "Expected seven cave rows after the farm."
	for i: int in 7:
		var kind: String = Meetings.CAVES.keys()[i]
		var words: Dictionary = DataManager.get_value(&"animals", "meetings/" + kind)
		if hidden[i].id != kind or hidden[i].found or hidden[i].name != "???" or hidden[i].text != "Somewhere under the ground.":
			return "A cave row gave the game away."
		if not found[i].found or found[i].name != words.name or found[i].text != words.verb:
			return "Forgot a friend's cave visit."
	return ""
