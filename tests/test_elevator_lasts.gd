extends RefCounted
## Slice 538b: what stays once the elevator has been to the top. Tea, the true heights, Ansel's trunk
## and the music, by the farm's commands and in the rooms themselves.

const Top: GDScript = preload("res://tests/test_elevator_top.gd")
const Bottom: GDScript = preload("res://tests/test_elevator_bottom.gd")
const Tape: GDScript = preload("res://tests/test_elevator_tape_ui.gd")
const Crops: GDScript = preload("res://tests/test_crops.gd")
const FarmScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const CAR: String = ElevatorRooms.CAR_ID
const ROOM: String = "elevator_top"
const F1: String = "elevator_f1"
const Q: String = ElevatorTop.QUEST_ID
const CROP: String = ElevatorLasts.CROP
const TEA: Array = ["tea", "", ""]
const TRUNK: Array = ["trunk", "", ""]
const HEIGHTS: Dictionary[String, String] = {"f1": "800", "f2": "2600", "f3": "1900", "f4": "3700", "f5": "4660"}
const TRIO: Array[String] = ["Case1", "Case2", "Case3", "MusicStand"]
## What the older tests look for in a room.
const FOUND_ONCE: Array[String] = ["Stairs", "Landing", "Tube", "Port", "Gauge", "Plate", "Call"]
const CAR_FOUND_ONCE: Array[String] = ["Stairs", "Bell", "KeyBoard", "Port", "Lever", "Stool"]
const MINUTE: float = 1.0 / 60.0  # Of an hour.
## A walker as test_elevator_furniture has it.
const BODY_M: float = 0.3
const FOOT_Y: float = 0.35
const STEP_M: float = 0.1
const NEAR_M: float = 1.0

var _top: Top = Top.new()
var _b: Bottom = _top._b
var _tape: Tape = Tape.new()


## Quest 6 is over and paid, on the morning of day 7.
func _book() -> void:
	GameState.elevator_state = _b._books._state("top")
	GameState.quest_state[Q].merge({"steps_done": ["doze", "plate", "tea"], "done": 6}, true)


func _lasting(body: Callable) -> String:
	return _top._alone(func() -> String:
		_book()
		return body.call())


func _clock(day: int, hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)


## The whole farm but the elevator's own book.
func _rest() -> PackedByteArray:
	var farm: Dictionary = GameState.farm_to_dict().duplicate()
	farm.erase("elevator_state")
	return var_to_bytes(farm)


# --- 1. Tea -------------------------------------------------------------------

func test_tea_once_a_morning_and_only_in_its_hours() -> String:
	return _lasting(func() -> String:
		var writes: Array[int] = []
		var count := func() -> void: writes.append(1)
		GameState.elevator_changed.connect(count)
		var problem: String = _tea_rows(writes)
		GameState.elevator_changed.disconnect(count)
		return problem)


func _tea_rows(writes: Array[int]) -> String:
	var cold: String = ElevatorLasts.line("cold")
	var cup: String = ElevatorLasts.line("cup")
	var book: Dictionary = GameState.elevator_state
	_b._at(ROOM, "seat")
	# [day, hour, the last tea before, words, whether it is written]. 05:59 belongs to the day before.
	for row: Array in [
		[7, 5.0 + 59.0 * MINUTE, 7, cold, false],
		[8, 6.0, 7, ElevatorLasts.tea_line(8), true],
		[8, 6.0, 8, cup, false],
		[8, 9.0 + 59.0 * MINUTE, 8, cup, false],
		[8, 10.0, 8, cold, false],
		[9, 9.0 + 59.0 * MINUTE, 8, ElevatorLasts.tea_line(9), true],
		[10, 10.0, 9, cold, false],
		[10, 15.0, 9, cold, false],
	]:
		_clock(row[0], row[1])
		book["tea_day"] = row[2]
		var rest: PackedByteArray = _rest()
		var now: float = GameClock.elapsed_days
		writes.clear()
		var got: Dictionary = _b._do(&"elevator_do", TEA)
		if not got.ok or got.line != row[3] or got.line == "":
			return "Day %d at %.2f said %s, not '%s'." % [row[0], row[1], got, row[3]]
		if writes.size() != int(row[4]) or book["tea_day"] != (row[0] if row[4] else row[2]):
			return "Day %d at %.2f wrote %d times, tea_day %s." % [row[0], row[1], writes.size(), book["tea_day"]]
		if _rest() != rest or GameClock.elapsed_days != now:
			return "Tea on day %d at %.2f gave or cost something." % [row[0], row[1]]
	return ElevatorCase.problem(book)


func test_the_first_sitting_works_at_any_hour() -> String:
	return _lasting(func() -> String:
		_b._at(ROOM, "seat")
		_clock(7, 15.0)
		var got: Dictionary = _b._do(&"elevator_do", TEA)
		if not got.ok or got.line != ElevatorTop.line("tea") or GameState.elevator_state["tea_day"] != 7:
			return "The first sitting at 15:00 gave %s." % got
		got = _b._do(&"elevator_do", TEA)
		if not got.ok or got.line != ElevatorLasts.line("cold") or GameState.elevator_state["tea_day"] != 7:
			return "After it the kettle is cold until the morning: %s." % got
		_clock(8, 6.0)
		got = _b._do(&"elevator_do", TEA)
		return "" if got.ok and got.line == ElevatorLasts.tea_line(8) else "The next morning gave %s." % got)


func test_thirty_days_away_change_nothing() -> String:
	return _lasting(func() -> String:
		var said: Array[String] = []
		_b._at(ROOM, "seat")
		for last: int in [36, 7]:
			_clock(37, 7.0)
			GameState.elevator_state["tea_day"] = last
			var got: Dictionary = _b._do(&"elevator_do", TEA)
			if not got.ok:
				return "No tea on day 37: %s." % got
			said.append(got.line)
		if said[0] != said[1]:
			return "She has another line for who stayed away: %s." % [said]
		var lines: Array = ElevatorLasts.tea_lines()
		if lines.size() < 10:
			return "Only %d lines." % lines.size()
		var orins: int = 0
		for one: String in lines:
			orins += int(one.contains("Orin always said there'd be a window seat."))
			for word: String in ["missed", "long time", "yesterday", "come back", "where have you", "every day"]:
				if one.to_lower().contains(word):
					return "She counts the days: %s" % one
		return "" if orins == 1 else "Orin's line is there %d times." % orins)


## The kettle steams for a minute after a tea, and not for the second cup.
func test_the_kettle_steams_for_the_first_cup_only() -> String:
	return await _tape._in_room(ROOM, "top", func(scene: WalkAreaScene) -> String:
		GameState.elevator_state = _b._books._with("top", ["tea_day"], 6)
		scene.walker.position = scene.area.cell_to_world(ElevatorRooms.CELLS[ROOM]["seat"])
		await _tape._world._frames(3)
		var room: ElevatorTopRoom = scene._elevator.top
		if room._boiling:
			return "It steams before anybody sat, for yesterday's tea."
		scene.use_nearest()
		await _tape._world._frames(3)
		if scene._hint.text != ElevatorLasts.tea_line(7) or not room._boiling:
			return "No tea or no steam: '%s'." % scene._hint.text
		room.update(GameState.elevator_state, ElevatorTopRoom.STEAM_S)
		if room._boiling:
			return "It steams for more than a minute."
		scene.use_nearest()
		await _tape._world._frames(3)
		if scene._hint.text != ElevatorLasts.line("cup") or room._boiling:
			return "The second cup should be quiet: '%s'." % scene._hint.text
		return "")


# --- 2. Before the last stop, and after it --------------------------------------

func test_before_the_last_stop_the_commands_are_refused_free() -> String:
	return _lasting(func() -> String:
		for stage: String in _b._books.STAGES:
			if stage == "top":
				continue
			GameState.elevator_state = _b._books._state(stage)
			for row: Array in [[F1, "trunk", TRUNK], [ROOM, "seat", TEA]]:
				_b._at(row[0], row[1])
				var before: PackedByteArray = var_to_bytes([GameState.farm_to_dict(), GameClock.elapsed_days])
				var got: Dictionary = _b._do(&"elevator_do", row[2])
				if got.ok or got.line == "" or var_to_bytes([GameState.farm_to_dict(), GameClock.elapsed_days]) != before:
					return "At '%s' %s gave %s." % [stage, row[2], got]
		return "")


func test_the_trunk_refuses_what_is_not_its_own() -> String:
	return _lasting(func() -> String:
		var before: Dictionary = GameState.elevator_state.duplicate(true)
		_b._at(F1, "trunk")
		for args: Array in [["trunk", "x", ""], ["trunk", "", "x"]]:
			if _b._do(&"elevator_do", args).ok:
				return "Accepted %s." % [args]
		_b._at(F1, "port")
		if _b._do(&"elevator_do", TRUNK).line != ElevatorQuests.line("near"):
			return "The trunk opens from across the room."
		_b._at(ROOM, "seat")
		if _b._do(&"elevator_do", TRUNK).line != ElevatorQuests.line("wrong_room"):
			return "The trunk opens at the top."
		return "" if GameState.elevator_state == before else "A refusal wrote something.")


# --- 3. The true heights --------------------------------------------------------

func _once(scene: WalkAreaScene, names: Array[String]) -> String:
	for title: String in names:
		var found: int = scene.find_children(title, "Node3D", true, false).size()
		if found != 1:
			return "%s draws %d %s." % [scene.area.id, found, title]
	return ""


func test_five_signs_with_the_true_heights() -> String:
	for place: String in ElevatorCase.PLACES:
		var id: String = ElevatorRooms.PREFIX + place
		for guest: bool in [false, true]:
			var why: String = await _tape._in_room(id, "counted", func(scene: WalkAreaScene) -> String:
				FarmCommands.guest = guest
				GameState.elevator_state = _b._books._state("counted")
				await _tape._world._frames(2)
				if not scene.find_children("HeightSign", "", true, false).is_empty() or not scene.find_children("SeedTrunk", "", true, false).is_empty():
					return "Something is there before the last stop."
				# It comes while somebody stands here.
				GameState.elevator_state = _b._books._state("top")
				await _tape._world._frames(2)
				var signs: Array[Node] = scene.find_children("HeightSign", "Node3D", true, false)
				if scene.find_children("SeedTrunk", "Node3D", true, false).size() != int(place == "f1"):
					return "The trunk belongs on Floor 1 only."
				if not HEIGHTS.has(place):
					return "" if signs.is_empty() else "There is a sign."
				var words: String = "%s m %s 120 m" % [HEIGHTS[place], char(0xB1)]
				if signs.size() != 1 or (signs[0].get_node(^"Words") as Label3D).text.replace("\n", " ") != words:
					return "The sign should say %s." % words
				var plate: Node3D = scene.find_children("Plate", "Node3D", true, false)[0]
				if plate.global_position.distance_to((signs[0] as Node3D).global_position) > 2.0:
					return "The sign is far from the plate."
				return _once(scene, FOUND_ONCE))
			if why != "":
				return "%s, guest %s: %s" % [place, guest, why]
	return ""


func test_the_hotels_line() -> String:
	return await _tape._in_room("elevator_f2", "top", func(scene: WalkAreaScene) -> String:
		GameState.elevator_state = _b._books._state("top")
		scene.walker.position = scene.area.cell_to_world(ElevatorRooms.CELLS["elevator_f2"]["desk"])
		await _tape._world._frames(3)
		scene.use_nearest()
		await _tape._world._frames(1)
		return "" if scene._hint.text == "Nearly everything is up from here. I've checked." else "The desk says '%s'." % scene._hint.text)


# --- 4. Ansel's trunk -------------------------------------------------------------

func test_the_trunk_opens_once() -> String:
	return _lasting(func() -> String:
		var writes: Array[int] = []
		var count := func() -> void: writes.append(1)
		GameState.elevator_changed.connect(count)
		_b._at(F1, "trunk")
		var rest: PackedByteArray = _rest()
		var first: Dictionary = _b._do(&"elevator_do", TRUNK)
		var opened: int = GameState.elevator_state["seeds"]
		# Some are planted: opening it again must not fill it up.
		GameState.elevator_state["seeds"] = 5
		var second: Dictionary = _b._do(&"elevator_do", TRUNK)
		var after: int = GameState.elevator_state["seeds"]
		GameState.elevator_state["seeds"] = 0
		var third: Dictionary = _b._do(&"elevator_do", TRUNK)
		GameState.elevator_changed.disconnect(count)
		if not first.ok or first.line != ElevatorLasts.trunk_words() or not first.line.contains("12") or opened != 12:
			return "The trunk gave %s and %d seeds." % [first, opened]
		for again: Dictionary in [second, third]:
			if not again.ok or again.line != "Empty. There's some soil in the corner.":
				return "The second time it says %s." % again
		if after != 5 or GameState.elevator_state["seeds"] != 0 or writes.size() != 1:
			return "The trunk was opened twice: %d seeds, %d writes." % [after, writes.size()]
		return "" if _rest() == rest else "Opening the trunk cost or gave something else.")


func _fronted(gs: FarmScript) -> int:
	return gs.phone_log.filter(func(entry: Variant) -> bool: return str(entry).begins_with("LIN: I will cover the ")).size()


func test_twelve_free_plantings_and_the_thirteenth_is_paid() -> String:
	var gs: FarmScript = _crops_farm()
	var problem: String = _plant_them(gs)
	_crops_done(gs)
	return problem


func _crops_farm() -> FarmScript:
	var gs: FarmScript = Crops.new()._make_state()
	gs.set_world_seed(538)
	return gs


func _crops_done(gs: FarmScript) -> void:
	Crops.new()._done(gs)


func _seed_cell(index: int) -> Vector3i:
	return Vector3i(index % 8 - 4, 0, index / 8 - 4)


func _plant_them(gs: FarmScript) -> String:
	var price: int = gs.seed_cost(CROP)
	var other_price: int = gs.seed_cost("lensberry")
	if price != 17 or other_price <= 0:
		return "Setup: a seed costs %d, the other %d." % [price, other_price]
	gs.elevator_state = _b._books._with("top", ["seeds"], 12)
	gs.credits = 0
	var writes: Array[int] = []
	gs.elevator_changed.connect(func() -> void: writes.append(gs.elevator_state["seeds"]))
	var calls: int = _fronted(gs)
	for i: int in 12:
		var cell := _seed_cell(i)
		var left: int = 12 - i
		if gs.seed_cost(CROP) != 0 or gs.seed_cost("lensberry") != other_price:
			return "With %d left the prices are %d and %d." % [left, gs.seed_cost(CROP), gs.seed_cost("lensberry")]
		writes.clear()
		# Refused: not tilled, and something is growing there already.
		if gs.plant_crop(cell, CROP) == "" or (i > 0 and gs.plant_crop(_seed_cell(i - 1), CROP) == ""):
			return "A bad planting went through."
		if gs.elevator_state["seeds"] != left or not writes.is_empty():
			return "A refused planting took a seed: %d of %d left." % [gs.elevator_state["seeds"], left]
		gs.tilled_cells[cell] = true
		if gs.plant_crop(cell, CROP) != "":
			return "Free planting %d was refused." % i
		if gs.elevator_state["seeds"] != left - 1 or writes != [left - 1]:
			return "Planting %d left %d seeds, told %s." % [i, gs.elevator_state["seeds"], writes]
		if gs.credits != 0 or gs.plantings[cell]["advance"] != 0 or _fronted(gs) != calls:
			return "Lin fronted a free seed."
		if ElevatorCase.problem(gs.elevator_state) != "":
			return "The book can't be saved with %d left." % (left - 1)
	writes.clear()
	# The thirteenth has its price again, and Lin fronts it.
	if gs.seed_cost(CROP) != price:
		return "The thirteenth costs %d." % gs.seed_cost(CROP)
	gs.tilled_cells[_seed_cell(12)] = true
	if gs.plant_crop(_seed_cell(12), CROP) != "" or gs.plantings[_seed_cell(12)]["advance"] != price or _fronted(gs) != calls + 1:
		return "Lin should front the thirteenth."
	gs.credits = 100
	gs.tilled_cells[_seed_cell(13)] = true
	if gs.plant_crop(_seed_cell(13), CROP) != "" or gs.credits != 100 - price:
		return "The next should cost %d, credits are %d." % [price, gs.credits]
	return "" if gs.elevator_state["seeds"] == 0 and writes.is_empty() else "The trunk went below nothing."


func test_two_plantings_from_one_free_quote_cannot_take_an_advance() -> String:
	var gs := _crops_farm()
	var commands := preload("res://scripts/autoload/FarmCommands.gd").new()
	commands.state = gs
	gs.credits = 0
	gs.elevator_state = _b._books._with("top", ["seeds"], 1)
	var shown := gs.seed_cost(CROP)
	var calls := _fronted(gs)
	var first := _seed_cell(0)
	var next := _seed_cell(1)
	gs.tilled_cells[first] = true
	gs.tilled_cells[next] = true
	var problem := ""
	if shown != 0 or commands.execute(HOST, &"plant_crop", [first, CROP, 0, shown]) != "":
		problem = "The first free seed was refused."
	elif commands.execute(HOST, &"plant_crop", [next, CROP, 0, shown]) == "" or gs.plantings.has(next) or _fronted(gs) != calls:
		problem = "The second free press planted or took an advance."
	elif commands.execute(HOST, &"plant_crop", [next, CROP, 0, gs.seed_cost(CROP)]) != "" or gs.plantings[next].advance != 17:
		problem = "A fresh press at full price should still let Lin front the seed."
	commands.free()
	_crops_done(gs)
	return problem


func test_the_uplink_keeps_the_seed_and_price_from_the_press() -> String:
	var errand: RefCounted = preload("res://tests/test_earn_tractor.gd").new()
	return errand._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		CoopWalkers.out.erase(HOST)
		var rover: RoverController = farm._rover
		var cell := Vector3i.ZERO
		rover.global_position = rover.soil_grid.to_global(rover.soil_grid.map_to_local(cell))
		GameState.plantings.erase(cell)
		GameState.tilled_cells[cell] = true
		GameState.soil_tilled.emit(cell)
		GameState.elevator_state = _b._books._with("top", ["seeds"], 0)
		GameState.seed_crop_id = CROP
		GameState.planting_offset_steps = 1
		rover.queue_command(RoverController.Command.PLANT)
		GameState.planting_offset_steps = -1
		rover.queue_command(RoverController.Command.TILL)
		GameState.elevator_state.seeds = 1
		GameState.seed_crop_id = "lensberry"
		GameState.planting_offset_steps = 0
		var sent: Array = []
		var remote := FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, args: Array) -> String:
			sent.append([action, args])
			return "Try again."
		rover._uplink_clock += rover.get_current_lag() + 1.0
		rover._deliver_uplink()
		FarmCommands.remote = remote
		FarmCommands.guest = false
		if sent != [[&"plant_crop", [cell, CROP, 1, 17]], [&"plant_crop", [cell, CROP, -1, 17]]]:
			return "Plant and till must keep their own quotes. Sent %s." % [sent]
		return "")


func test_another_crop_takes_no_seed_and_pays() -> String:
	var gs: FarmScript = _crops_farm()
	gs.elevator_state = _b._books._with("top", ["seeds"], 7)
	var price: int = gs.seed_cost("lensberry")
	var why: String = gs.plant_crop(Crops.CELL, "lensberry")
	var got: Array = [gs.credits, gs.elevator_state["seeds"]]
	_crops_done(gs)
	return "" if why == "" and price > 0 and got == [1000 - price, 7] else "Another crop gave %s, '%s'." % [got, why]


func test_the_shown_price_is_the_paid_price() -> String:
	return _lasting(func() -> String:
		GameState.seed_crop_id = CROP
		if GameState.current_seed() != CROP:
			return "Setup: the seed can't be chosen."
		# On a guest's screen too: the price comes from the book, which is synced.
		for guest: bool in [false, true]:
			FarmCommands.guest = guest
			for row: Array in [[-1, "17 CR each"], [7, "0 CR each, from Ansel's trunk, 7 left"], [1, "0 CR each, from Ansel's trunk, 1 left"], [0, "17 CR each"]]:
				GameState.elevator_state["seeds"] = row[0]
				var shown: String = ""
				for slot: Dictionary in ToolRollUI.slots(ToolRollUI.TAB_CROPS):
					if slot["id"] == "seed":
						shown = slot["detail"]
				if not shown.ends_with(row[1]) or not shown.contains(" %d CR" % GameState.seed_cost(CROP)):
					FarmCommands.guest = false
					return "With %d left the roll says '%s'." % [row[0], shown]
		FarmCommands.guest = false
		return "")


func test_the_trunk_by_key_for_host_and_guest() -> String:
	for guest: bool in [false, true]:
		var why: String = await _tape._in_room(F1, "top", func(scene: WalkAreaScene) -> String:
			GameState.elevator_state = _b._books._state("top")
			scene.walker.position = scene.area.cell_to_world(ElevatorRooms.CELLS[F1]["trunk"])
			await _tape._world._frames(3)
			if not scene._interactions["elevator:trunk"][1].enabled:
				return "The trunk can't be clicked."
			if guest:
				_tape._as_guest()
			# A second press while Ansel's words are up leaves them; later the trunk is empty.
			for words: String in [ElevatorLasts.trunk_words(), ElevatorLasts.trunk_words(), ElevatorLasts.line("empty")]:
				if words == ElevatorLasts.line("empty"):
					scene._update_hint(scene._toast_left)
				scene.use_nearest()
				await _tape._world._frames(6)
				if scene._hint.text != words or GameState.elevator_state["seeds"] != 12:
					return "E says '%s', %d seeds." % [scene._hint.text, GameState.elevator_state["seeds"]]
			return "")
		if why != "":
			return "Guest %s: %s" % [guest, why]
	return ""


# --- 5. Music at dusk ---------------------------------------------------------------

func _trio_count(scene: WalkAreaScene) -> int:
	var count: int = 0
	for title: String in TRIO:
		count += scene.find_children(title, "Node3D", true, false).size()
	return count


func test_music_from_six_to_eight() -> String:
	var players: Array[int] = []
	for guest: bool in [false, true]:
		var why: String = await _tape._in_room(CAR, "top", func(scene: WalkAreaScene) -> String:
			FarmCommands.guest = guest
			var music: ElevatorMusic = scene._elevator._music
			players.append(music.player.get_instance_id())
			if music.player.bus != &"Master" or (music.player.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED:
				return "The music must follow the volume setting and loop."
			# [stage, hour, whether it plays]: the clock runs on while somebody stands here.
			for row: Array in [["counted", 19.0, false], ["top", 17.0 + 59.0 * MINUTE, false], ["top", 18.0, true],
					["top", 19.0 + 59.0 * MINUTE, true], ["top", 20.0, false]]:
				GameState.elevator_state = _b._books._state(row[0])
				_clock(7, row[1])
				await _tape._world._frames(2)
				music._process(1.0)
				if _trio_count(scene) != (TRIO.size() if row[2] else 0):
					return "%s at %.2f: %d of the trio's things." % [row[0], row[1], _trio_count(scene)]
				if music.player.playing != row[2]:
					return "%s at %.2f: playing is %s." % [row[0], row[1], music.player.playing]
				var once: String = _once(scene, CAR_FOUND_ONCE)
				if once != "":
					return once
			return "")
		if why != "":
			return "Guest %s: %s" % [guest, why]
	await _tape._world._frames(2)
	for id: int in players:
		if is_instance_id_valid(id):
			return "The player outlived the room."
	return ""


func test_music_waits_for_the_bell_and_works_without_volume() -> String:
	var volume: float = AudioServer.get_bus_volume_db(0)
	var why: String = await _tape._in_room(CAR, "top", func(scene: WalkAreaScene) -> String:
		GameState.elevator_state = _b._books._state("top")
		_clock(7, 19.0)
		await _tape._world._frames(2)
		var music: ElevatorMusic = scene._elevator._music
		music._process(1.0)
		var loud: float = music.player.volume_linear
		if loud <= 0.0 or music.player.volume_db > -24.0:
			return "It should play, more quietly than in the Quiet House."
		music.hushed = true
		music._process(1.0)
		if music.player.volume_linear > 0.0001:
			return "It plays over the bell."
		music.hushed = false
		music._process(1.0)
		if music.player.stream_paused or not is_equal_approx(music.player.volume_linear, loud):
			return "It does not come back after the bell."
		AudioServer.set_bus_volume_db(0, -80.0)
		await _tape._world._frames(2)
		music._process(1.0)
		if not music.player.playing or _trio_count(scene) != TRIO.size():
			return "With the volume at 0 it should go on, unheard."
		return "")
	AudioServer.set_bus_volume_db(0, volume)
	return why


func _car_page(scene: WalkAreaScene) -> ElevatorCarUI:
	for child: Node in scene.get_children():
		if child is ElevatorCarUI and not child.is_queued_for_deletion():
			return child
	return null


func test_the_stool_says_where_they_are_and_the_page_fits() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		for hour: float in [12.0, 19.0]:
			var why: String = await _tape._text._at(size, func() -> String:
				return await _tape._in_room(CAR, "top", func(scene: WalkAreaScene) -> String:
					GameState.elevator_state = _b._books._state("top")
					_clock(7, hour)
					scene.walker.position = scene.area.cell_to_world(ElevatorRooms.CELLS[CAR]["stool"])
					await _tape._world._frames(3)
					scene.use_nearest()
					await _tape._world._frames(3)
					var page: ElevatorCarUI = _car_page(scene)
					if page == null:
						return "No page at the stool."
					var words: String = ElevatorLasts.line("stool") if hour == 19.0 else ElevatorTop.line("lever")
					if page._lever_line.text != PlayerText.glue(words):
						return "It says '%s'." % page._lever_line.text
					return _tape._text._outside(page)))
			if why != "":
				return "At %s, %s h: %s" % [size, hour, why]
	return ""


# --- The rooms can still be walked ----------------------------------------------------

## Every spot a walker can get to from the spawn, on a grid of STEP_M.
func _walked(scene: WalkAreaScene) -> Dictionary[Vector2i, bool]:
	var ball := SphereShape3D.new()
	ball.radius = BODY_M
	var spawn: Vector3 = scene.area.cell_to_world(scene.area.spawn_cell)
	var start := Vector2i(roundi(spawn.x / STEP_M), roundi(spawn.z / STEP_M))
	var seen: Dictionary[Vector2i, bool] = {}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var at: Vector2i = open.pop_back()
		if seen.has(at) or absi(at.x) > 150 or absi(at.y) > 150 or not _clear(scene, ball, Vector3(at.x * STEP_M, FOOT_Y, at.y * STEP_M)):
			continue
		seen[at] = true
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			open.append(at + way)
	return seen


func _clear(scene: WalkAreaScene, shape: Shape3D, at: Vector3) -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	ask.collision_mask = 1
	ask.exclude = [scene.walker.get_rid()]
	ask.transform = Transform3D(Basis.IDENTITY, at)
	return scene.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


func test_nobody_walks_through_trunk_or_cases_and_all_is_reached() -> String:
	for id: String in [F1, CAR]:
		var why: String = await _tape._in_room(id, "top", func(scene: WalkAreaScene) -> String:
			var solid: Array[String] = ["SeedTrunk"]
			if id == CAR:
				solid = TRIO
			# The things come where somebody stands: no wall until they are out of it.
			GameState.elevator_state = _b._books._state("counted")
			_clock(7, 19.0)
			var spawn: Vector3 = scene.walker.position
			await _tape._world._frames(2)
			var spot: Vector3 = Vector3(ElevatorFurniture.TRUNK_AT.x, spawn.y, ElevatorFurniture.TRUNK_AT.y) if id == F1 else Vector3(ElevatorRoom.TRIO[1][1], spawn.y, ElevatorRoom.TRIO[1][2])
			scene.walker.position = spot
			GameState.elevator_state = _b._books._state("top")
			scene._update_elevator(0.0)
			var under: String = "SeedTrunk" if id == F1 else "Case2"
			var body := scene._elevator.get_node("%s/%sBody" % [under, under]) as StaticBody3D
			if body.collision_layer != 0:
				return "%s shuts somebody in." % under
			scene.walker.position = spawn
			await _tape._world._frames(2)
			for _i: int in 3:
				await _tape._world._tree().physics_frame
			var seen: Dictionary[Vector2i, bool] = _walked(scene)
			for title: String in solid:
				var thing := scene._elevator.get_node(title) as Node3D
				if (thing.get_node(title + "Body") as StaticBody3D).collision_layer != 1:
					return "%s is no wall." % title
				if seen.has(Vector2i(roundi(thing.global_position.x / STEP_M), roundi(thing.global_position.z / STEP_M))):
					return "A walker goes through %s." % title
			var cells: Dictionary = (ElevatorRooms.CELLS[id] as Dictionary).duplicate()
			cells["spawn"] = scene.area.spawn_cell
			cells["stairs"] = scene.area.stairs[0]["cell"]
			for title: String in cells:
				var middle: Vector3 = scene.area.cell_to_world(cells[title])
				var near: bool = false
				for at: Vector2i in seen:
					if Vector2(at.x * STEP_M - middle.x, at.y * STEP_M - middle.z).length() <= NEAR_M:
						near = true
						break
				if not near:
					return "The %s can't be walked to." % title
			# Whoever arrives stands on a cell's middle.
			for title: String in ["spawn", "port", "trunk"]:
				if cells.has(title) and not _clear(scene, Walker.capsule(), scene.area.cell_to_world(cells[title]) + Vector3.UP * (Walker.TALL_M / 2.0 + 0.02)):
					return "A walker at the %s is inside something." % title
			return "")
		if why != "":
			return "%s: %s" % [id, why]
	return ""


# --- 6. Saves -------------------------------------------------------------------------

func test_each_number_is_saved_and_older_books_load() -> String:
	return _lasting(func() -> String:
		for seeds: int in range(-1, 13):
			GameState.elevator_state = _b._books._with("top", ["seeds"], seeds)
			GameState.elevator_state["tea_day"] = 7
			var why: String = _b._quests._load(GameState.farm_to_dict())
			if why != "" or GameState.elevator_state["seeds"] != seeds or GameState.elevator_state["tea_day"] != 7:
				return "%d seeds came back as %s. %s" % [seeds, GameState.elevator_state["seeds"], why]
			if GameState.seed_cost(CROP) != (0 if seeds > 0 else 17):
				return "With %d seeds loaded a planting costs %d." % [seeds, GameState.seed_cost(CROP)]
		for keys: Array in _b._books.NEWER:
			var farm: Dictionary = GameState.farm_to_dict().duplicate()
			farm["elevator_state"] = _b._books._without(_b._books._state("top"), keys)
			var why: String = _b._quests._load(farm)
			if why != "" or GameState.elevator_state["seeds"] != -1:
				return "The book without %s did not load. %s" % [keys, why]
		return "")


func test_bad_numbers_are_refused_and_tomorrows_tea_comes_back() -> String:
	return _lasting(func() -> String:
		for bad: Variant in [-2, 13, true, "1", 1.0, 1e300, INF, NAN, null]:
			if ElevatorCase.problem(_b._books._with("top", ["seeds"], bad)) == "":
				return "Accepted %s seeds." % bad
		for seeds: int in [0, 12]:
			if ElevatorCase.problem(_b._books._with("counted", ["seeds"], seeds)) == "":
				return "Accepted %d seeds before the last stop." % seeds
		GameState.elevator_state["tea_day"] = GameClock.get_day_index() + 1
		var why: String = _b._quests._load(GameState.farm_to_dict())
		if why != "" or not (GameState.elevator_state["tea_day"] == GameClock.get_day_index() or ElevatorCase.mend(GameState)):
			return "Tomorrow's tea was not brought back. " + why
		return "" if GameState.elevator_state["tea_day"] == GameClock.get_day_index() else "tea_day is still ahead.")
