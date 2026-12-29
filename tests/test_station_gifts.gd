extends RefCounted
## Gifts to the station: giving one, the scaffold and the morning after, the plates, the save, a
## guest, what people say, and the ground each one stands on.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const SEEDS: Array[int] = [0, 7, 99, 424242]
const ME: String = "player_1"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _make() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.local_player_id = ME
	gs.credits = 100000
	return gs


## Runs `body` with a fresh farm, and frees it.
func _with(body: Callable) -> String:
	var gs: Node = _make()
	var said: String = body.call(gs)
	gs.free()
	return said


## Runs `body` with the live farm, clock and walkers put back after it. All gifts are given on day 3.
func _live(day: int, hour: float, body: Callable) -> String:
	var kept: Array = [GameState.station_gifts, GameClock.elapsed_days, GameClock.paused]
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)
	GameState.station_gifts = _all(3)
	var said: Variant = await body.call()
	GameState.station_gifts = kept[0]
	GameClock.elapsed_days = kept[1]
	GameClock.paused = kept[2]
	return said if said is String else "The test stopped early."


func _all(day: int) -> Dictionary:
	var out: Dictionary = {}
	for id: String in StationGifts.ids():
		out[id] = { "by": ME, "day": day, "farm": "Dust" }
	return out


# --- Giving --------------------------------------------------------------------

func test_the_list_is_five_gifts_one_to_a_plaza() -> String:
	var problems: PackedStringArray = []
	var sum: int = 0
	var plazas: Array[String] = []
	for id: String in StationGifts.ids():
		var row: Dictionary = StationGifts.row(id)
		sum += StationGifts.price(id)
		if StationGifts.place(id) == "" or row["plaza"] in plazas:
			problems.append("%s needs a plaza of its own." % id)
		plazas.append(row["plaza"])
		if StationGifts.price(id) <= 0 or StationGifts.parts(id).is_empty() or row["people"].is_empty() or row["verb"] == "":
			problems.append("%s needs a price, a part, somebody who speaks of it and a word for pressing it." % id)
		for who: String in row["people"]:
			if who != StationGifts.POSY and not who in NpcMoods.IDS:
				problems.append("%s: nobody is called %s." % [id, who])
	if plazas.size() != StationLayout.plazas().size() or sum != 18000:
		problems.append("One gift for each plaza, 18000 CR in all: %d gifts, %d CR." % [plazas.size(), sum])
	return "\n".join(problems)


func test_money_gives_one_once() -> String:
	return _with(func(gs: Node) -> String:
		var id: String = StationGifts.CLOCK
		var price: int = StationGifts.price(id)
		gs.credits = price - 1
		if gs.give_to_station(id, ME) == "" or gs.credits != price - 1 or not gs.station_gifts.is_empty():
			return "One credit short gives nothing and takes nothing."
		gs.credits = price + 7
		if gs.give_to_station(id, ME) != "" or gs.credits != 7 or gs.station_gifts[id]["by"] != ME or gs.station_gifts[id]["day"] != GameClock.get_day_index():
			return "The exact price gives it, and keeps who and when: %s, %d CR." % [gs.station_gifts, gs.credits]
		gs.credits = 100000
		if gs.give_to_station(id, "player_2") != StationGifts.word("given") or gs.give_to_station("a_moon", ME) != StationGifts.word("none") or gs.credits != 100000:
			return "Given once is enough, and what isn't on the list can't be given."
		return "")


func test_it_is_a_scaffold_today_and_stands_tomorrow() -> String:
	return _with(func(gs: Node) -> String:
		var id: String = "east_shelter"
		gs.give_to_station(id, ME)
		var day: int = gs.station_gifts[id]["day"]
		if StationGifts.is_up(gs.station_gifts, id, day) or not StationGifts.is_up(gs.station_gifts, id, day + 1) or StationGifts.is_up({}, id, day + 1):
			return "Up from the next day on."
		var text: String = StationGifts.press_text(gs.station_gifts, id, day)
		if not text.contains("A shelter with a kettle") or not text.contains("morning"):
			return "The scaffold says what it will be: '%s'." % text
		if not StationGifts.morning_lines(gs.station_gifts, day).is_empty() or not StationGifts.morning_lines(gs.station_gifts, day + 2).is_empty():
			return "No line on the day itself, nor two mornings on."
		var said: Array[String] = StationGifts.morning_lines(gs.station_gifts, day + 1)
		return "" if said.size() == 1 and said[0].contains("East Post") else "One line the next morning: %s." % [said])


## The farm's own morning posts it, once.
func test_the_phone_says_so_in_the_morning() -> String:
	return _with(func(gs: Node) -> String:
		gs.station_gifts = { "science_garden": { "by": ME, "day": 4, "farm": "Dust" } }
		var line: String = StationGifts.morning_lines(gs.station_gifts, 5)[0]
		var heard: Array[String] = []
		gs.phone_message.connect(func(text: String) -> void: heard.append(text))
		gs._on_day_started(5)
		gs._on_day_started(6)
		return "" if heard.count(line) == 1 else "'%s' should come once, came %d times." % [line, heard.count(line)])


func test_the_plates_carry_the_farms_name() -> String:
	return _with(func(gs: Node) -> String:
		gs.name_station_gifts("Dust")
		if not gs.station_gifts.is_empty():
			return "No gift, no plate."
		gs.give_to_station("science_garden", ME)
		if not StationGifts.plate_text(gs.station_gifts, "science_garden").contains(StationGifts.word("nameless")):
			return "A plate without a name still says something."
		var told: Array[int] = [0]
		gs.station_gifts_changed.connect(func() -> void: told[0] += 1)
		gs.name_station_gifts(" Dust [b]Bowl[/b]\n ")
		gs.name_station_gifts(" Dust [b]Bowl[/b]\n ")
		var name: String = gs.station_gifts["science_garden"]["farm"]
		if told[0] != 1 or not name.begins_with("Dust") or name.contains("\n") or name.contains("["):
			return "Cleaned, and told once: '%s', %d." % [name, told[0]]
		gs.give_to_station("east_shelter", ME)
		var plate: String = StationGifts.press_text(gs.station_gifts, "east_shelter", 99)
		return "" if plate.contains(name) and gs.showpieces.is_empty() else "The next gift has the name at once, and it needs no farm sign: '%s'." % plate)


func test_pressing_one_says_something_plain() -> String:
	var problems: PackedStringArray = []
	for id: String in StationGifts.ids():
		var said: String = StationGifts.press_text(_all(62), id, 70)
		if said.length() < 30 or said.contains("[") or said.contains("%") or not said.contains("Given by Dust, day 62"):
			problems.append("%s: '%s'" % [id, said])
	return "\n".join(problems)


# --- Saves and friends ---------------------------------------------------------

func test_a_farm_goes_through_a_file_with_its_gifts() -> String:
	var gs: Node = _make()
	var next: Node = _make()
	gs.give_to_station("market_clock", "player_2")
	gs.name_station_gifts("Second Sunrise")
	var data: Dictionary = gs.farm_to_dict()
	var problem: String = next.farm_dict_problem(data)
	if problem == "":
		next.farm_from_dict(data)
		if next.station_gifts != gs.station_gifts or gs.station_gifts.is_empty():
			problem = "Got %s, wanted %s." % [next.station_gifts, gs.station_gifts]
		elif not StationGifts.is_up(next.station_gifts, "market_clock", int(gs.station_gifts["market_clock"]["day"]) + 1):
			problem = "A save in between, and it still stands the next morning."
		data["station_gifts"]["a_moon"] = { "by": "", "day": 3, "farm": "" }
		next.farm_from_dict(data)
		if next.station_gifts.has("a_moon"):
			problem = "One this game doesn't know goes."
		data["station_gifts"] = { "market_clock": 3 }
		if next.farm_dict_problem(data) == "":
			problem = "A damaged save must be refused."
		data.erase("station_gifts")
		if problem == "":
			problem = next.farm_dict_problem(data)
			next.farm_from_dict(data)
			if problem == "" and not next.station_gifts.is_empty():
				problem = "An older save has none: %s." % next.station_gifts
	gs.free()
	next.free()
	return problem


func test_only_a_sound_save_is_taken() -> String:
	for bad: Variant in [[], "x", { 3: {} }, { "a": 1 }, { "a": { "by": 2, "day": 1 } }, { "a": { "by": "a", "day": "b" } }, { "a": { "by": "a", "day": 1, "farm": 5 } }]:
		if StationGifts.saved_problem(bad) == "":
			return "This must be refused: %s." % [bad]
	return StationGifts.saved_problem(_all(3))


func test_a_guest_gives_and_a_late_one_sees_it() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	var guest: Node = _make()
	var was_guest: bool = FarmCommands.guest
	var open: bool = SaveGame.farm_open
	var before: int = gs.credits
	var problem: String = ""
	if commands.execute("player_2", &"give_to_station", [7]) == "":
		problem = "A wrong type must be refused."
	elif commands.execute("player_2", &"give_to_station", ["market_clock"]) != "" or gs.credits != before - StationGifts.price("market_clock") or gs.station_gifts["market_clock"]["by"] != "player_2":
		problem = "A guest gives from the shared wallet, in their own name: %s." % gs.station_gifts
	FarmCommands.guest = true
	if problem == "":
		problem = FarmSync.join(FarmSync.capture(gs), guest)
	if problem == "" and guest.station_gifts != gs.station_gifts:
		problem = "Joining brings the host's gifts: %s." % guest.station_gifts
	var told: Array[int] = [0]
	guest.station_gifts_changed.connect(func() -> void: told[0] += 1)
	gs.give_to_station("science_garden", ME)
	if problem == "":
		problem = FarmSync.update(FarmSync.capture(gs), guest)
	if problem == "" and (guest.station_gifts != gs.station_gifts or told[0] != 1):
		problem = "The next one reaches the guest and shows, told %d times: %s." % [told[0], guest.station_gifts]
	guest.name_station_gifts("Mine")
	if problem == "" and guest.station_gifts != gs.station_gifts:
		problem = "The name is the host's."
	FarmCommands.guest = was_guest
	SaveGame.farm_open = open
	guest.free()
	gs.free()
	commands.free()
	for list: Array in [CoopWalkers.ON_FOOT, CoopWalkers.WHILE_RIDING]:
		if problem == "" and not &"give_to_station" in list:
			problem = "Somebody on foot or riding along may give too."
	return problem


# --- What people say -----------------------------------------------------------

func test_people_speak_of_a_new_gift_then_now_and_then() -> String:
	var given: Dictionary = { "bram_second_bay": { "by": ME, "day": 10, "farm": "Dust" } }
	var lines: Array = StationGifts.row("bram_second_bay")["people"]["bram"]
	for day: int in [9, 10]:
		if StationGifts.said_by("bram", given, day, 7) != "":
			return "Nobody thanks you for a scaffold (day %d)." % day
	for i: int in StationGifts.NEW_DAYS:
		if StationGifts.said_by("bram", given, 11 + i, 7) != lines[i % lines.size()]:
			return "In the first days he goes through his lines, day %d: '%s'." % [11 + i, StationGifts.said_by("bram", given, 11 + i, 7)]
	var later: int = 0
	for day: int in range(14, 314):
		later += int(StationGifts.said_by("bram", given, day, 7) != "")
	if later < 20 or later > 90:
		return "Later it is now and then, was %d days of 300." % later
	if StationGifts.said_by("roz", given, 11, 7) != "" or StationGifts.said_by("bram", {}, 11, 7) != "":
		return "Only who has something to say about what was given."
	for newest: String in ["square_benches", "bram_second_bay"]:
		given = { "square_benches": { "by": ME, "day": 10, "farm": "Dust" }, "bram_second_bay": { "by": ME, "day": 10, "farm": "Dust" } }
		given[newest]["day"] = 11
		if not StationGifts.said_by("bram", given, 12, 7) in StationGifts.row(newest)["people"]["bram"]:
			return "The newest one goes first, that is %s." % newest
	return ""


## On the talk screen it takes the place of small talk, and an errand line goes before it.
func test_the_talk_screen_shows_it_but_never_over_an_errand() -> String:
	return await _live(4, 11.0, func() -> String:
		var kept: Array = [GameState.tractor_job, GameState._talked_on.duplicate(true)]
		var problem: String = ""
		for errand: bool in [false, true]:
			GameState.tractor_job = 0 if errand else GameState.TRACTOR_JOB_DONE
			if (NpcMoods.errand_line(GameState, "bram", GameState.local_player_id) != "") != errand:
				problem = "Precondition: an errand %s." % errand
			var holder := Node.new()
			_tree().root.add_child(holder)
			var screen := ConversationUI.new()
			screen.npc_id = "bram"
			screen._character = NpcMoods.definition("bram")
			GameState._talked_on.clear()
			holder.add_child(screen)
			await _tree().process_frame
			screen._refresh()
			var shown: String = ""
			for label: Node in screen.find_children("*", "Label", true, false):
				shown += (label as Label).text + "\n"
			var line: String = StationGifts.said_by("bram", GameState.station_gifts, 4, GameState.world_seed)
			if line == "" or shown.contains(line) == errand:
				problem = "With errand %s: '%s' in\n%s" % [errand, line, shown]
			holder.free()
		GameState.tractor_job = kept[0]
		GameState._talked_on = kept[1]
		return problem)


# --- Where they stand ----------------------------------------------------------

func _grounds() -> Array[Array]:
	var out: Array[Array] = []
	for id: String in StationGifts.ids():
		for part: Dictionary in StationGifts.parts(id):
			out.append([id, StationGifts.footprint(part), part])
	return out


static func _gap(ground: Rect2, at: Vector2) -> float:
	return at.distance_to(at.clamp(ground.position, ground.end))


## Points over the whole of a part's ground, at most 0.25 m apart.
static func _points(ground: Rect2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var steps := Vector2i((ground.size / 0.25).ceil())
	for x: int in steps.x + 1:
		for z: int in steps.y + 1:
			out.append(ground.position + ground.size * Vector2(float(x) / steps.x, float(z) / steps.y))
	return out


## Off every road and drawn path, lamp, sign, timetable post, the truck's way, the colony's props
## and the people's rounds; at home on its plaza. The layout's own spots for lamps and signs stay free too.
func test_nothing_stands_in_anybodys_way() -> String:
	return "\n".join(_in_the_way())


func _in_the_way() -> PackedStringArray:
	var problems: PackedStringArray = []
	var posts: Array[Array] = []
	for plaza: Dictionary in StationLayout.plazas():
		for at: Vector2 in StationPlazas.lamp_spots(plaza) + DrawnPosts.plaza_lamps(plaza):
			posts.append(["a lamp", at, 0.35])
		posts.append(["a sign", StationPlazas.sign_at(plaza), 0.5])
		posts.append(["a sign", DrawnPosts.plaza_sign(plaza), 0.5])
	for lamp_id: StringName in RoadLamps.lamp_ids():
		for at: Vector2 in RoadLamps.spots(lamp_id) + DrawnPosts.lamps(lamp_id):
			posts.append(["a road lamp", at, 0.35])
	for entry: Dictionary in ExitSignposts.signs():
		posts.append(["a signpost", entry["at"], 0.8])
		posts.append(["a signpost", DrawnPosts.exit_sign(entry), 0.8])
	for stop: Dictionary in CoffeeTruck.stops():
		posts.append(["a timetable", stop["post"], 0.5])
		posts.append(["the truck's hatch", stop["hatch"], 1.0])
	posts.append(["the wonky rover", WonkyColony.ROVER_AT, WonkyColony.ROVER_RING_M + WonkyColony.ROVER_HALF_M + 0.3])
	for id: String in NpcRounds.ids():
		for i: int in floori(NpcRounds.route_length(id) / 0.5):
			var spot: Dictionary = NpcRounds.point_at(id, i * 0.5)
			if spot["zone"] == NpcRounds.FARM:
				posts.append([id, spot["at"], 0.5])
	var truck: PackedVector2Array = CoffeeTruck.loop_points()
	for row: Array in _grounds():
		var ground: Rect2 = row[1]
		var plaza: Dictionary = StationLayout.plazas().filter(func(one: Dictionary) -> bool: return one["id"] == StationGifts.row(row[0])["plaza"])[0]
		if _gap(ground, StationLayout.point(plaza["at"])) > StationLayout.plaza_radius(plaza) + 1.0:
			problems.append("%s isn't on its plaza." % row[0])
		for post: Array in posts:
			if _gap(ground, post[1]) < post[2]:
				problems.append("%s is %.2f m from %s at %s." % [row[0], _gap(ground, post[1]), post[0], post[1]])
		for at: Vector2 in _points(ground):
			if BiomeData.on_road(at) or DrawnPaths.on_drawn_path(at, 0.1):
				problems.append("%s stands on a path at %s." % [row[0], at])
				break
		for other: Rect2 in WonkyColony.footprints():
			if other.grow(0.1).intersects(ground):
				problems.append("%s stands in the colony's props." % row[0])
		for at: Vector2 in truck:
			if _gap(ground, at) < Vector2(CoffeeTruck.length_m(), CoffeeTruck.width_m()).length() * 0.5 and _gap(ground, at) < CoffeeTruck.width_m() * 0.5 + 0.2:
				problems.append("The coffee truck drives through %s at %s." % [row[0], at])
				break
	return problems


## Nobody can dig, build or lay stone where one stands or will stand, and no rock or plant is there.
func test_the_ground_is_kept_free_on_every_farm() -> String:
	var problems: PackedStringArray = []
	var cells: Dictionary[Vector2i, String] = {}
	for row: Array in _grounds():
		for at: Vector2 in _points(row[1]):
			cells[Terrain.cell_at(at)] = row[0]
	for world_seed: int in SEEDS:
		for cell: Vector2i in cells:
			if not Structures.bare_ground_problem(cell, world_seed) in [BiomeData.PLAZA_TEXT, BiomeData.ROAD_TEXT]:
				problems.append("Seed %d: something could be built at %s, under %s." % [world_seed, cell, cells[cell]])
		for prop: Dictionary in SurfaceScatter.props(world_seed) + BigScatter.props(world_seed):
			for cell: Vector2i in prop["cells"]:
				if cells.has(cell):
					problems.append("Seed %d: %s stands in %s." % [world_seed, prop["kind"], cells[cell]])
		for prop: Dictionary in EnvScatter.permanent_props(world_seed):
			for row: Array in _grounds():
				if _gap(row[1], prop["at"]) < 0.8 * float(prop["scale"]):
					problems.append("Seed %d: a plant at %s stands in %s." % [world_seed, prop["at"], row[0]])
		for box: Vector4 in BiomeData.spots(world_seed):
			for row: Array in _grounds():
				if Rect2(box.x - box.z, box.y - box.w, box.z * 2.0, box.w * 2.0).intersects(row[1]):
					problems.append("Seed %d: something built or a rock at (%s, %s) is in %s." % [world_seed, box.x, box.y, row[0]])
	return "\n".join(problems.slice(0, 12))


## With every gift standing on the real farm: each road into a plaza can be walked to its middle,
## and each gift can be reached on foot and is solid.
func test_a_walker_crosses_every_plaza() -> String:
	return await _live(5, 23.0, func() -> String:
		var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
		_tree().root.add_child(farm)
		SaveGame.farm_open = false
		for i: int in 3:
			await _tree().physics_frame
		var view: StationGiftsView = farm.find_child("StationGifts", true, false)
		view._look_in_s = 0.0
		view._process(0.01)
		for i: int in 2:
			await _tree().physics_frame
		var space: PhysicsDirectSpaceState3D = view.get_world_3d().direct_space_state
		var problems: PackedStringArray = []
		var walked: int = 0
		for plaza: Dictionary in StationLayout.plazas():
			var middle: Vector2 = StationLayout.point(plaza["at"])
			for line: Array in PathNetwork.lines():
				for i: int in line.size() - 1:
					for step: int in ceili((line[i] as Vector2).distance_to(line[i + 1]) / 0.5):
						var at: Vector2 = (line[i] as Vector2).move_toward(line[i + 1], step * 0.5)
						if at.distance_to(middle) > StationLayout.plaza_radius(plaza) + 3.0:
							continue
						walked += 1
						if not ErrandPath.is_free(space, at):
							problems.append("The road through %s is blocked at %s." % [plaza["name"], at])
		if walked < 100:
			problems.append("Precondition: roads to walk, got %d steps." % walked)
		for row: Array in _grounds():
			var ground: Rect2 = row[1]
			if ErrandPath.is_free(space, ground.get_center()):
				problems.append("%s isn't solid." % row[0])
			var way: Vector2 = Vector2(0.0, 1.0).rotated(-float(row[2]["yaw"]))
			var front: Vector2 = ground.get_center() + way * (absf(ground.size.dot(way)) * 0.5 + 0.7)
			if not ErrandPath.is_free(space, front):
				problems.append("Nobody can stand in front of %s, at %s." % [row[0], front])
			for cell: Vector2i in MapFillNear.laid_out(GameState.world_seed):
				if Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M).intersects(ground):
					problems.append("The dressing at %s stands in %s." % [cell, row[0]])
		farm.free()
		return "\n".join(problems.slice(0, 12)))


# --- What is drawn -------------------------------------------------------------

func test_the_view_goes_from_scaffold_to_gift() -> String:
	return await _live(3, 12.0, func() -> String:
		var view := StationGiftsView.new()
		_tree().root.add_child(view)
		var parts: int = _grounds().size()
		var heard: Array[String] = []
		view.said.connect(func(text: String) -> void: heard.append(text))
		var problem: String = ""
		var models: Array[Node] = view.find_children("Gift", "", true, false)
		if models.size() != parts or not models.all(func(model: StationGiftModel) -> bool: return model.scaffold):
			problem = "Every part under a scaffold on its first day, got %d of %d." % [models.size(), parts]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 7.0)
		view._look_in_s = 0.0
		view._process(0.01)
		models = view.find_children("Gift", "", true, false)
		if problem == "" and (models.size() != parts or models.any(func(model: StationGiftModel) -> bool: return model.scaffold)):
			problem = "The next morning they stand, with no signal but the day."
		for press: Node in view.find_children("Press", "", true, false):
			(press as Inspectable).clicked.emit()
		var pressed: int = _grounds().filter(func(row: Array) -> bool: return row[2]["kind"] != "lamp").size()
		if problem == "" and (heard.size() != pressed or heard.any(func(text: String) -> bool: return not text.contains("Given by Dust, day 3"))):
			problem = "Each reads out its plate: %s." % [heard]
		view.free()
		return problem)


## A farm from before the plazas can have a hole there. A gift stands on the highest ground under it,
## and its footing, which is solid, goes down to the lowest, also when that changes. E is measured to its edge, not to its middle.
func test_it_stands_over_an_old_hole() -> String:
	return await _live(5, 12.0, func() -> String:
		var kept: Dictionary[Vector2i, int] = GameState.dug
		var view := StationGiftsView.new()
		_tree().root.add_child(view)
		var ground: Rect2 = _grounds().filter(func(row: Array) -> bool: return row[0] == "bram_second_bay")[0][1]
		var before: Vector2 = StationGiftsView.low_and_high(ground)
		var dug: Dictionary[Vector2i, int] = kept.duplicate()
		dug[Vector2i(1, -19)] = 2
		GameState.dug = dug
		GameState.terrain_changed.emit()
		var fall: Vector2 = StationGiftsView.low_and_high(ground)
		var problem: String = "" if fall.x < before.x - 0.05 else "Precondition: a hole lowers the ground under it, %s to %s." % [before, fall]
		var holder: Node3D = view.find_children("bram_second_bay_*", "", false, false)[0]
		var body: StaticBody3D = holder.get_node("Body")
		var box: BoxShape3D = (body.get_child(0) as CollisionShape3D).shape
		var foot: float = holder.position.y + body.position.y - box.size.y * 0.5
		if not is_equal_approx(holder.position.y, fall.y) or foot > fall.x + 0.001 or (holder.get_node("Gift") as StationGiftModel).sink_m < fall.y - fall.x - 0.001:
			problem = "It stands on %f with its foot at %f; the ground goes from %f to %f." % [holder.position.y, foot, fall.x, fall.y]
		var press: Inspectable = holder.get_node("Press")
		if absf(press.away_from(Vector2(ground.end.x + 1.0, ground.get_center().y)) - 1.0) > 0.001:
			problem = "One meter from its edge is one meter away."
		view.free()
		GameState.dug = kept
		GameState.terrain_changed.emit()
		return problem)


## A scaffold that goes up round somebody lets them out, and is solid once they have left.
func test_nobody_is_built_in() -> String:
	return await _live(3, 12.0, func() -> String:
		GameState.station_gifts = { "market_clock": { "by": ME, "day": 3, "farm": "Dust" } }
		var ground: Rect2 = _grounds().filter(func(row: Array) -> bool: return row[0] == "market_clock")[0][1]
		var me: Array[Vector3] = [Vector3(ground.get_center().x, ground.get_center().y, 0.3)]
		var view := StationGiftsView.new()
		view.local_spots = func() -> Array[Vector3]: return me
		_tree().root.add_child(view)
		var body: StaticBody3D = view.find_children("Body", "", true, false)[0]
		var problem: String = "" if body.collision_layer == 0 else "It must not close on whoever stands there."
		me[0].x = ground.end.x + 0.32
		view._guard()
		if body.collision_layer != 0:
			problem = "Not solid until they are clear of it."
		me[0].x = ground.end.x + 0.5
		view._guard()
		if body.collision_layer == 0:
			problem = "Solid once they have gone."
		me[0].x = ground.end.x + 0.25
		view._guard()
		if body.collision_layer == 0:
			problem = "Walking up against it doesn't open it."
		view.free()
		return problem)


func test_similar_sized_gifts_keep_their_own_meshes() -> String:
	var clock := StationGiftArt.clock_base_mesh(Vector2(1.6, 1.6), 4.2)
	if clock == StationGiftArt.clock_base_mesh(Vector2(1.604, 1.6), 4.2):
		return "The wider clock reused the narrow foot."
	if StationGiftArt.lamp_body_mesh(1.9) == StationGiftArt.lamp_body_mesh(1.904):
		return "The taller lamp reused the short post."
	if StationGiftArt.lamp_glass_mesh(0.102) == StationGiftArt.lamp_glass_mesh(0.1024):
		return "The wider glass reused the narrow globe."
	return ""


func test_the_shelter_brackets_reach_across_both_gaps() -> String:
	var part: Dictionary = StationGifts.parts("east_shelter")[0]
	var mesh := StationGiftArt.shelter_static_mesh(part["size"], part["height"])
	var arrays: Array = mesh.surface_get_arrays(0)
	var shell := TriangleMesh.new()
	shell.create_from_faces(mesh.get_faces())
	var lamp: Vector3 = Vector3(0.38, part["height"] - 0.19, -part["size"].y * 0.5 + 0.22)
	var flue := Vector3(-0.91, 1.45, -0.21)
	for at: Vector3 in [lamp, flue]:
		if not shell.intersect_segment(at + Vector3.UP * 0.05, at + Vector3.DOWN * 0.05):
			return "Missing shelter support at %s." % at
		# From inside the rod we must enter the wall and fitting before hitting either iron end cap.
		var along := Vector3.BACK if at == lamp else Vector3.RIGHT
		for way: Vector3 in [along, -along]:
			var hit := shell.intersect_ray(at + Vector3.UP * 0.002, way)
			if hit.is_empty() or at.distance_to(hit.position) > 0.16:
				return "Missing attachment at %s toward %s." % [at, way]
			var corner: int = arrays[Mesh.ARRAY_INDEX][3 * hit.face_index]
			if arrays[Mesh.ARRAY_COLOR][corner].to_html() == StationGiftArt.IRON_MID.to_html():
				return "Exposed bracket end at %s." % hit.position
	return ""


func test_the_shelter_stove_pipe_reaches_the_roof() -> String:
	var part: Dictionary = StationGifts.parts("east_shelter")[0]
	var arrays: Array = StationGiftArt.shelter_static_mesh(part["size"], part["height"]).surface_get_arrays(0)
	var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var top: float = 0.0
	for i: int in corners.size():
		if Vector2(corners[i].x + 0.78, corners[i].z + 0.21).length() < 0.07 and arrays[Mesh.ARRAY_COLOR][i].to_html() == StationGiftArt.IRON_LOW.to_html():
			top = maxf(top, corners[i].y)
	return "" if top > float(part["height"]) - 0.02 else "The stove pipe stops short of the roof, at %s." % top


func test_the_bay_lamp_ring_rests_on_the_hook() -> String:
	var part: Dictionary = StationGifts.parts("bram_second_bay")[0]
	var model := StationGiftModel.of(part)
	_tree().root.add_child(model)
	var bay := model.get_node("BayStatic") as MeshInstance3D
	var hook := TriangleMesh.new()
	hook.create_from_faces(bay.transform * bay.mesh.get_faces())
	var frame := model.get_node("LampHook/HookFrame") as MeshInstance3D
	var bend := StationGiftArt.bay_hook_bend(part["size"], part["height"])
	var problem := ""
	for seconds: float in [0.0, 0.22, 0.67]:
		if seconds > 0.0:
			model.press()
			model._move(seconds)
			if absf(frame.global_rotation.z) < 0.1:
				problem = "The lamp did not sway."
				break
		var ring := TriangleMesh.new()
		ring.create_from_faces(model.global_transform.affine_inverse() * frame.global_transform * frame.mesh.get_faces())
		# Follow the hook through the hole, then measure the gap at both corners of its upper face.
		var gap: float = INF
		for side: float in [-1.0, 1.0]:
			if ring.intersect_segment(bend, bend + Vector3(0, 0.012, side * 0.012)):
				problem = "The hook cuts through the lamp ring."
			var at := bend + Vector3(side * 0.0074, 0, -0.00545)
			var top := hook.intersect_ray(at + Vector3.UP * 0.03, Vector3.DOWN)
			var rim := ring.intersect_ray(at, Vector3.UP)
			if top.is_empty() or rim.is_empty():
				problem = "Missing hook or ring at %s." % at
				break
			gap = minf(gap, rim.position.y - top.position.y)
		if problem == "" and (gap < 0.0 or gap > 0.0005):
			problem = "Gap between hook and lamp ring: %f m." % gap
		if problem:
			break
	model.free()
	return problem


## What is drawn stays over the ground it takes, about as tall as the table says, and every number
## in it is a number before and after a press.
func test_each_model_fits_its_ground() -> String:
	var problems: PackedStringArray = []
	for row: Array in _grounds():
		for scaffold: bool in [false, true]:
			var part: Dictionary = row[2]
			var model := StationGiftModel.of(part, scaffold, "A Farm With Quite a Long Name")
			_tree().root.add_child(model)
			var label: String = "%s %s%s" % [row[0], part["kind"], " scaffold" if scaffold else ""]
			for seconds: float in [0.0, 0.6]:
				if seconds > 0.0:
					model.press()
					model._move(seconds)
				for node: Node in model.find_children("*", "Node3D", true, false):
					if not (node as Node3D).transform.is_finite():
						problems.append("%s: %s is nowhere." % [label, node.name])
			var box := AABB()
			var first: bool = true
			for node: Node in model.find_children("*", "MeshInstance3D", true, false):
				var mesh := node as MeshInstance3D
				if mesh.visible:
					var own: AABB = model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
					box = own if first else box.merge(own)
					first = false
			var half: Vector2 = (part["size"] as Vector2) * 0.5 + Vector2.ONE * 0.06
			if box.position.x < -half.x or box.end.x > half.x or box.position.z < -half.y or box.end.z > half.y:
				problems.append("%s is drawn over its edge: %s." % [label, box])
			if absf(box.end.y - float(part["height"])) > 0.3 or box.position.y < -0.05:
				problems.append("%s is %.2f m tall, the table says %.2f." % [label, box.end.y, part["height"]])
			model.free()
	return "\n".join(problems)


## At 14:20 the short hand is past the two and the long one at the four, on all four faces.
func test_the_clock_is_right() -> String:
	return await _live(5, 14.0 + 20.0 / 60.0, func() -> String:
		var model := StationGiftModel.of(StationGifts.parts(StationGifts.CLOCK)[0])
		_tree().root.add_child(model)
		var problem: String = "" if model._hands.size() == 8 else "Two hands on four faces, got %d hands." % model._hands.size()
		for hand: Dictionary in model._hands:
			var turn: float = fposmod(-(hand["node"] as Node3D).rotation.z / TAU, 1.0)
			var due: float = (2.0 + 1.0 / 3.0) / 12.0 if hand["hours"] == 12.0 else 1.0 / 3.0
			if absf(turn - due) > 0.002:
				problem = "The %s hand is at %f of a turn, not %f." % ["short" if hand["hours"] == 12.0 else "long", turn, due]
		var said: String = StationGifts.press_text(GameState.station_gifts, StationGifts.CLOCK, 5)
		model.free()
		return problem if problem != "" or said.contains("14:20") else "It reads out the same: '%s'." % said)


## Its faces are lit when the station's own lamps are, so it can be read at night too.
func test_the_clock_can_be_read_at_night() -> String:
	return await _live(5, 23.0, func() -> String:
		var model := StationGiftModel.of(StationGifts.parts(StationGifts.CLOCK)[0])
		_tree().root.add_child(model)
		var night: bool = model._dials.size() == 4 and model._dials.all(func(dial: MeshInstance3D) -> bool: return (dial.material_override as StandardMaterial3D).emission_enabled)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 12.0)
		model._move(0.1)
		var day: bool = model._dials.any(func(dial: MeshInstance3D) -> bool: return (dial.material_override as StandardMaterial3D).emission_enabled)
		model.free()
		return "" if night and not day else "Lit by night (%s) and not by day (%s)." % [night, day])
