extends RefCounted
## Slice 538b with friends, over real sessions: one tea, one trunk, one last free seed.

const TopCoop: GDScript = preload("res://tests/test_elevator_top_coop.gd")
const Bottom: GDScript = preload("res://tests/test_elevator_bottom.gd")
const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const F1: String = "elevator_f1"
const ROOM: String = "elevator_top"
const CROP: String = ElevatorLasts.CROP
const TEA: Array = ["tea", "", ""]
const TRUNK: Array = ["trunk", "", ""]

var _coop: TopCoop = TopCoop.new()
var _b: Bottom = _coop._b
var _net: Net = _coop._net


## Day 7 at 08:00, with quest 6 behind everybody.
func _play(body: Callable) -> String:
	return _coop._play(func(farm: Farm, guest: Node, _beds: Node) -> String:
		farm.elevator_state = _b._books._state("top")
		farm.quest_state[_coop.Q].merge({"steps_done": ["doze", "plate", "tea"], "done": 6}, true)
		return body.call(farm, guest))


## Sends the farm out, and waits until the guest has the host's book.
func _synced(farm: Farm, guest: Node) -> bool:
	var copy: Farm = guest.commands.state
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	return _net._both(func() -> bool: return copy.elevator_state == farm.elevator_state)


## Both ask before either has an answer. Returns the two lines, or what went wrong.
func _at_once(guest: Node, args: Array) -> Array[String]:
	var left: Array = _net._request(_net._host_end, &"elevator_do", args)
	var right: Array = _net._request(guest, &"elevator_do", args)
	if not _net._both(func() -> bool: return left.size() == 1 and right.size() == 1):
		return ["no answer"]
	var said: Array[String] = []
	for answer: Variant in [left[0], right[0]]:
		if not answer is Dictionary or not answer.ok:
			return ["refused: %s" % [answer]]
		said.append(answer.line)
	said.sort()
	return said


func test_two_open_the_trunk_and_it_holds_twelve() -> String:
	return _play(func(farm: Farm, guest: Node) -> String:
		for who: String in [HOST, _b._id(guest)]:
			_b._stand_at(who, F1, "trunk")
		var writes: Array[int] = []
		farm.elevator_changed.connect(func() -> void: writes.append(farm.elevator_state["seeds"]))
		var want: Array[String] = [ElevatorLasts.trunk_words(), ElevatorLasts.line("empty")]
		want.sort()
		var said: Array[String] = _at_once(guest, TRUNK)
		if said != want or writes != [12] or farm.elevator_state["seeds"] != 12:
			return "One opens it, one finds it empty: %s, %s." % [said, writes]
		if not _synced(farm, guest) or guest.commands.state.seed_cost(CROP) != 0:
			return "The guest's price is not the host's."
		return "")


func test_two_sit_down_and_it_is_one_tea() -> String:
	return _play(func(farm: Farm, guest: Node) -> String:
		farm.elevator_state["tea_day"] = 6
		for who: String in [HOST, _b._id(guest)]:
			_b._stand_at(who, ROOM, "seat")
		var writes: Array[int] = []
		farm.elevator_changed.connect(func() -> void: writes.append(farm.elevator_state["tea_day"]))
		var before: Array = [farm.credits, farm.lab_xp, farm.quest_points.duplicate(true)]
		var want: Array[String] = [ElevatorLasts.tea_line(7), ElevatorLasts.line("cup")]
		want.sort()
		var said: Array[String] = _at_once(guest, TEA)
		if said != want or writes != [7]:
			return "One tea and one cup that is left: %s, %s." % [said, writes]
		if before != [farm.credits, farm.lab_xp, farm.quest_points]:
			return "The tea paid something."
		return "" if _synced(farm, guest) else "The guest does not know of the tea.")


func test_two_plant_the_last_free_seed() -> String:
	return _play(func(farm: Farm, guest: Node) -> String:
		var price: int = farm.seed_cost(CROP)
		farm.elevator_state["seeds"] = 1
		farm.elevator_changed.emit()
		if price <= 0 or not _synced(farm, guest) or guest.commands.state.seed_cost(CROP) != 0:
			return "Setup: one free seed on both screens."
		# The host takes the two presses one after the other, as it does all commands.
		var row: int = 0
		for who: String in [HOST, _b._id(guest)]:
			var cell := Vector3i(row, 0, 3)
			farm.plantings.erase(cell)
			farm.tilled_cells[cell] = true
			if farm.plant_crop(cell, CROP, 0, who) != "":
				return "%s could not plant." % who
			row += 1
		if farm.credits != 500 - price or farm.elevator_state["seeds"] != 0:
			return "One is free and one pays %d: %d CR, %d seeds." % [price, farm.credits, farm.elevator_state["seeds"]]
		if not _synced(farm, guest) or guest.commands.state.seed_cost(CROP) != price:
			return "The guest still sees a free seed."
		return "")


## The same last seed, asked for by two guests at once, through the command the hoe sends.
func test_two_guests_ask_for_the_last_free_seed_at_once() -> String:
	return _play(func(farm: Farm, guest: Node) -> String:
		var other: Node = _net._join()
		if other == null:
			return "A second guest could not join."
		CoopSession.players.assign(_net._host_end.players)
		var price: int = farm.seed_cost(CROP)
		farm.elevator_state["seeds"] = 1
		var shown := farm.seed_cost(CROP)
		var asked: Array = []
		for end: Node in [guest, other]:
			var cell := Vector3i(asked.size(), 0, 3)
			farm.plantings.erase(cell)
			farm.tilled_cells[cell] = true
			farm._set_place(_b._id(end), ZonePresence.FARM, 0)
			farm.rover_transforms[farm.rover_for(_b._id(end))] = Transform3D(Basis.IDENTITY, Vector3(cell) * Terrain.CELL_M)
			asked.append(_net._request(end, &"plant_crop", [cell, CROP, 0, shown]))
		if not _net._both(func() -> bool: return asked[0].size() == 1 and asked[1].size() == 1):
			return "Missing reply."
		var replies := [asked[0][0], asked[1][0]]
		if replies.count("") != 1 or not "The seed price changed. Try again." in replies:
			return "Only the first free planting should go through: %s." % [asked]
		if shown != 0 or farm.credits != 500 or farm.elevator_state["seeds"] != 0 or farm.seed_cost(CROP) != price:
			return "The last free seed should cost nothing and leave the next at full price."
		for index: int in 2:
			if farm.plantings.has(Vector3i(index, 0, 3)) != (replies[index] == ""):
				return "The crops do not match the replies."
		return "")


func test_a_guest_before_the_last_stop_and_a_late_friend() -> String:
	return _play(func(farm: Farm, guest: Node) -> String:
		var who: String = _b._id(guest)
		farm.elevator_state = _b._books._state("counted")
		var before: Dictionary = farm.elevator_state.duplicate(true)
		for row: Array in [[F1, "trunk", TRUNK], [ROOM, "seat", TEA]]:
			_b._stand_at(who, row[0], row[1])
			var got: Variant = _net._ask(guest, &"elevator_do", row[2])
			if not got is Dictionary or got.ok or farm.elevator_state != before:
				return "Too soon, %s gave %s." % [row[2], got]
		farm.elevator_state = _b._books._with("top", ["seeds"], 7)
		farm.elevator_state["tea_day"] = 7
		var late: Node = _net._join()
		if late == null:
			return "A late friend could not join."
		CoopSession.players.assign(_net._host_end.players)
		var book: Dictionary = late.commands.state.elevator_state
		if book != farm.elevator_state or late.commands.state.seed_cost(CROP) != 0 or not ElevatorLasts.music(book, 18.0):
			return "The late friend got another book."
		farm._set_place(_b._id(late), VallesDepth.ZONE, 0)
		_b._stand_at(_b._id(late), ROOM, "seat")
		var cup: Variant = _net._ask(late, &"elevator_do", TEA)
		return "" if cup is Dictionary and cup.ok and cup.line == ElevatorLasts.line("cup") else "The late friend's cup: %s." % [cup])
