extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID
const World: GDScript = preload("res://tests/test_claim_world.gd")
const ForageTests: GDScript = preload("res://tests/test_forage.gd")


# A host whose answers come when the test says so.
class SlowHost extends RefCounted:
	signal said(number: int, answer: Variant)
	var asked: int = 0

	func ask(_action: StringName, _args: Array) -> Variant:
		asked += 1
		var mine: int = asked
		while true:
			var got: Array = await said
			if got[0] == mine:
				return got[1]
		return null


# A farm that counts how often the quests look at it.
class QuestFarm extends "res://scripts/autoload/GameState.gd":
	var looks: int = 0

	func update_quests(_present: Array[String] = [], _offers: bool = true, _played: Dictionary = {}) -> void:
		looks += 1


func test_three_each_day_on_open_and_crowded_farms() -> String:
	return ForageTests.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		var ground := FarmBorders.open_ground(farm.world_seed)
		for crowded: bool in [false, true]:
			if crowded:
				for x: int in range(-36, 37, 6):
					for z: int in range(-36, 37, 6):
						farm.structures[Vector2i(x, z)] = {"kind": "shed", "rot": 0}
						farm.plantings[Vector3i(x + 3, 0, z)] = {}
						farm.stone_pieces[Vector2i(x, z + 4)] = StonePieces.WALL
			for day: int in 60:
				var sites := SurveyNails.spots(farm, day)
				if sites.size() != 3 or sites != SurveyNails.spots(farm, day):
					return "Day %d crowded %s gave %s with %d reachable cells." % [day, crowded, sites, SurveyNails.paths(farm).size()]
				var finds := Forage.for_day(farm.world_seed, day)
				for at: Vector2 in sites:
					var cell := Terrain.cell_at(at)
					if not SurveyNails.paths(farm).has(cell) or not ground.is_free(at, 0.65, {cell: true}) or farm.forage_covered(at):
						return "Blocked site at %s day %d crowded %s." % [at, day, crowded]
					if Terrain.water_depth_m(at, true) > 0 or OuterFill.on_drawn_path(at, 0.65) or BiomeData.on_road(at):
						return "Wet or paved site at %s." % at
					for other: Vector2 in sites:
						if at != other and at.distance_to(other) < 14.0:
							return "Too close."
					for find: Dictionary in finds:
						if at.distance_to(find.at) < 6.0:
							return "Crowded a forage spot."
		return "")


## The hill rocks shift with the seed, so a farm's routes can't lean on the rocks of the one before it.
func test_routes_keep_off_this_farms_rocks_after_another_farm() -> String:
	var held: int = GameState.world_seed
	GameState.world_seed = 0
	LayoutSweep.fixed_cells()  # Another farm was here first.
	GameState.world_seed = held
	var farm: GameStateScript = GameStateScript.new()
	farm.world_seed = 1953
	var paths := SurveyNails.paths(farm)
	farm.free()
	for rock: Vector2i in HillDressing.rocks(1953):
		var cell := Terrain.cell_at(Vector2(rock))
		if paths.has(cell):
			return "A route crosses the rock at %s." % rock
	return ""


func test_todays_finds_are_the_same_after_another_farm() -> String:
	# Finds are drawn from the seed and the day, never saved: loading must not move them.
	var finds := func(world: int) -> Array:
		GameState.set_world_seed(world)
		var day: int = 3
		return [SurveyNails.paths(GameState).keys(), SurveyNails.spots(GameState, day).duplicate(),
			range(EggRuns.COUNT).map(func(i: int) -> Vector2: return EggRuns.place(GameState, i, day)),
			range(WashLine.COUNT).map(func(i: int) -> Vector2: return WashLine.place(GameState, i, day))]
	var held: int = GameState.world_seed
	var circus := preload("res://tests/helpers/before_circus.gd")
	circus.place(CircusFront._foot)  # Forgets every drawn layout, as a fresh run would.
	var alone: Array = finds.call(1953)
	circus.place(CircusFront._foot)
	finds.call(0)
	var after: Array = finds.call(1953)
	GameState.set_world_seed(held)
	circus.place(CircusFront._foot)
	for i: int in alone.size():
		if alone[i] != after[i]:
			return "Loading another farm first moved list %d." % i
	return ""


func test_building_moves_a_nail() -> String:
	return ForageTests.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		var first := SurveyNails.spots(farm, 3)
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			farm.structures[Terrain.cell_at(first[0]) + side] = {"kind": "path", "rot": 0}
		if SurveyNails.spots(farm, 3) != first:
			return "A ring of paths moved a nail."
		farm.structures.clear()
		farm.structures[Terrain.cell_at(first[0])] = {"kind": "shed", "rot": 0}
		var moved := SurveyNails.spots(farm, 3)
		if first[0] in moved or moved.size() != 3 or moved != SurveyNails.spots(farm, 3):
			return "A covered nail needs a stable replacement."
		return "")


func test_host_dig_reach_and_bad_claims() -> String:
	return ForageTests.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		var sites := SurveyNails.spots(farm, 3)
		if sites.size() != 3:
			return "Expected three nails."
		var before := farm.farm_to_dict()
		var walking: Node = farm._walkers()
		if farm.dig_survey_nail(0, 3) == "":
			return "Dug from the rover."
		ForageTests.new()._stand(farm, sites[0])
		if farm.dig_survey_nail(0, 3) == "":
			return "Dug without a finder."
		walking.finders[HOST] = true
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		if farm.dig_survey_nail(0, 3) == "":
			return "Dug indoors."
		farm.player_places.clear()
		for args: Array in [[NAN, 3], [0, INF], ["x".repeat(500), 3], [0], [0, {}], [0, 3, 1]]:
			if FarmCommands.problem(&"dig_survey_nail", args) == "":
				return "Accepted malformed arguments."
		for at: Vector2 in [Vector2(NAN, 0), sites[0] + Vector2.RIGHT * 1.201]:
			ForageTests.new()._stand(farm, at)
			if farm.dig_survey_nail(0, 3) == "":
				return "Host accepted a dig beyond reach."
		if farm.dig_survey_nail(-1, 3) == "" or farm.dig_survey_nail(3, 3) == "" or farm.dig_survey_nail(0, 2) == "" or before != farm.farm_to_dict():
			return "A refusal changed the farm."
		for i: int in 3:
			ForageTests.new()._stand(farm, sites[i] + Vector2.RIGHT * 1.199)
			if farm.dig_survey_nail(i, 3) != "":
				return "Refused just within reach."
		before = farm.farm_to_dict()
		if farm.dig_survey_nail(2, 3) != SurveyNails.ALREADY or before != farm.farm_to_dict():
			return "A fourth payment."
		if farm.survey_total != 3 or farm.skill_xp("field_ops") != 3 or farm.skill_xp("field_ops") >= Forage.KINDS.stone.xp:
			return "A day's pay must be below one ordinary stone at every level."
		GameClock.elapsed_days += 1
		var next := SurveyNails.spots(farm, 4)
		for i: int in 2:
			ForageTests.new()._stand(farm, next[i])
			if farm.dig_survey_nail(i, 4) != "":
				return "Could not dig the next day."
		var row: Dictionary = farm.survey_rows[HOST]
		if row.days != {3: "012", 4: "01"} or row.sites != {4: {0: next[0], 1: next[1]}}:
			return "The survey lost its history or kept the wrong markers."
		return "")


func test_guest_retry_late_join_and_forgetting() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var sites := SurveyNails.spots(farm, 7)
		if SurveyNails.spots(copy, 7) != sites:
			return "Different guest sites."
		_walk(HOST, sites[0])
		_host_end.commands.walkers.finders[HOST] = true
		_host_end.tell_walkers({HOST: _host_end.commands.walkers.out[HOST] + [CoopWalkers.FINDER]})
		if not _both(func() -> bool: return copy._walkers().finders.has(HOST) and copy._walkers().is_out_on_farm(HOST)):
			return "The host's finder vanished on the guest."
		_walk(who, sites[0] + Vector2.RIGHT * 2.21)
		for expected: String in ["Stand over the nail.", "", SurveyNails.ALREADY]:
			for link: Dictionary in _host_end._links.values():
				link.tokens = float(SessionScript.BURST)
			var sent := _request(guest, &"dig_survey_nail", [0, 7])
			if expected == "" and farm.dig_survey_nail(0, 7, HOST) != "":
				return "Host lost their nail."
			if not _both(func() -> bool: return not sent.is_empty()) or sent[0] != expected:
				return "Guest got %s instead of %s." % [sent, expected]
			_walk(who, sites[0] + Vector2.RIGHT * 2.19)
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.survey_total == 2):
			return "Guest missed the second nail."
		var late := _join()
		if late == null or late.commands.state.survey_rows != farm.survey_rows or copy.skill_xp("field_ops", who) != 1:
			return "Missing or double guest payment."
		farm._forget_a_guest([HOST, late.commands.state.local_player_id])
		var bytes := FarmSync.capture(farm)
		FarmCommands.guest = true
		var problem := FarmSync.join(bytes, copy)
		FarmCommands.guest = false
		if farm.survey_rows.has(who) or farm.survey_total != 2 or problem != "" or copy.survey_rows != farm.survey_rows:
			return "Forgetting a guest broke the board or the save. " + problem
		return "")


func test_bytes_bad_books_and_clock_rewind() -> String:
	return ForageTests.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		farm._walkers().finders[HOST] = true
		for day: int in [3, 8, 2, 1]:
			GameClock.elapsed_days = float(day - 1)
			ForageTests.new()._stand(farm, SurveyNails.spots(farm, day)[0])
			if farm.dig_survey_nail(0, day) != "" or farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict()))) != "":
				return "Clock rewind broke day %d." % day
		GameClock.elapsed_days = 2.0
		if farm.dig_survey_nail(0, 3) != SurveyNails.ALREADY or farm.survey_total != 4:
			return "Rewinding paid again."
		var old := farm.farm_to_dict()
		old.erase("survey_total")
		old.erase("survey_rows")
		if farm.farm_from_dict(old) != "" or farm.survey_total != 0 or not farm.survey_rows.is_empty():
			return "Old farm retained survey records."
		for bad: Variant in [null, -1, NAN, 1000000001, {}, "1"]:
			old.survey_total = bad
			if farm.farm_from_dict(old) == "":
				return "Bad shared total."
		old.survey_total = 1
		for bad: Variant in [1, [], null, {HOST: false}, {"stranger": {}}, {HOST: {"days": 5, "total": 1, "complete": 0}}]:
			old.survey_rows = bad
			if farm.farm_from_dict(old) == "":
				return "Bad surveyor."
		for days: Dictionary in [{0: "00"}, {1: "3"}, {1: "1".repeat(500)}, {-1: "0"}, {1: 0}, {"1": "0"}, {2: "01"}, {0: "2"}]:
			old.survey_rows = {HOST: {"days": days, "total": 1, "complete": 0}}
			if (farm.farm_from_dict(old) == "") != (days == {0: "2"}):
				return "Bad day check %s." % [days]
		return "")


func test_notes_and_thread_steps() -> String:
	var seen: Array[int] = []
	for i: int in 15:
		var n := SurveyNails.number(384, i)
		if n in seen or n != SurveyNails.number(384, i + 15) or ("Nail %d. " % n + SurveyNails.NOTES[n - 1]).length() > 90:
			return "Bad note %d." % n
		seen.append(n)
	for i: int in 5:
		var at: int = [1, 6, 15, 30, 60][i]
		if SurveyNails.stage(at - 1) != i or SurveyNails.stage(at) != i + 1:
			return "Wrong picture at %d." % at
	return ""


func test_lamp_steps_exclude_finds_and_cost() -> String:
	var view := SurveyNailsView.new()
	view.sites = [Vector2.ZERO, Vector2(99, 99), Vector2(99, -99)]
	var problem: String = ""
	for i: int in 5:
		var distance: float = [50.0, 30.0, 10.0, 2.0, 1.19][i]
		if view.sample(Vector2(distance, 0)) != i + 1:
			problem = "Wrong lamp count."
	var start := Time.get_ticks_usec()
	for i: int in 10000:
		view.sample(Vector2(i % 50, 0))
	var elapsed := Time.get_ticks_usec() - start
	print("  Survey sample %.2f microseconds, five times a second." % (elapsed / 10000.0))
	view.ids = "0"
	if view.sample(Vector2.ZERO) != 1 or view.nearest != -1 or elapsed > 1000000:
		problem = "The finder follows a found nail or costs over 100 microseconds."
	view.ids = "012"
	if view.sample(Vector2.ZERO) != 0:
		problem = "All three should silence it."
	for node: Node in [view.sound, view.thread, view.names, view.lamps, view]:
		node.free()
	return problem


func test_post_camera_inputs_and_sound() -> String:
	var world: World = World.new()
	var saved: Dictionary = world._saved()
	var paused := GameClock.paused
	GameClock.paused = true
	GameState.set_world_seed(1234)
	var farm: Node = await world._open_farm()
	var problem: String = await _field(world, farm, farm._nails)
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.paused = paused
	return problem


func _field(world: World, farm: Node, view: SurveyNailsView) -> String:
	var floors: RefCounted = preload("res://tests/test_cute_floors.gd").new()
	var actual: Array = floors._solids(farm)
	var written: Array = floors._written_solids()
	for i: int in written.size():
		if "LostNails" in written[i][0] and written[i] != actual[i]:
			return "Wrong survey solid %d: %s." % [i, actual[i]]
	for body: StaticBody3D in [view.get_node("Post"), view.get_node("Board")]:
		var box: BoxShape3D = body.get_child(0).shape
		for x: int in [-1, 0, 1]:
			for z: int in [-1, 0, 1]:
				var at := Vector2(body.position.x + box.size.x * x / 2, body.position.z + box.size.z * z / 2)
				if DrawnPaths.on_drawn_path(at) or BiomeData.on_road(at) or GameState.forage_covered(at) or Terrain.height(at, GameState.dug) != 0:
					return "Bad foot at %s." % at
				for sign_data: Dictionary in ExitSignposts.signs():
					if at.distance_to(DrawnPosts.exit_sign(sign_data)) < ExitSignposts.FOOTPRINT_HALF_M:
						return "The survey covers an exit sign."
				for spot: Vector4 in BiomeData.spots(GameState.world_seed):
					if absf(at.x - spot.x) < spot.z and absf(at.y - spot.y) < spot.w:
						return "Overlap at %s." % at
				if GameState.dig_problem(Terrain.cell_at(at)) != SurveyNails.KEEP:
					return "Can undermine the post or board."
	await world._stand(SurveyNails.POST + Vector2.DOWN * 1.6)
	await world._frames(4)
	if farm.verb_target().get("verb") != "Take the finder" or not farm._verb_prompt.visible:
		return "Missing post prompt. Got %s." % [farm.verb_target()]
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames()
	# The glove is dressed on the next physics step.
	await world._tree().physics_frame
	await world._tree().physics_frame
	if farm.verb_target().get("verb") != "Hang up the finder" or farm._walkers._own.model._finder == null or not farm._walkers._own.model._finder.visible:
		return "The finder did not reach the glove."
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = farm._verb_prompt.get_global_rect().get_center()
	farm._input(mouse)
	if not view.hook.visible:
		return "Click did not return the finder."
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	farm._unhandled_input(pad)
	if view.hook.visible:
		return "Pad did not take the finder."
	view._process(0.25)
	if not view.sound.playing:
		return "No tick."
	var menu := Control.new()
	view.add_child(menu)
	for group: StringName in [QuestsUI.MODAL_GROUP, ConversationUI.GROUP]:
		menu.add_to_group(group)
		view._process(0)
		if view.sound.playing or not view.target().is_empty():
			return "Tick or prompt behind %s." % group
		menu.remove_from_group(group)
		view._process(0.25)
	menu.free()
	var lines: Array[String] = []
	view.message.connect(func(line: String) -> void: lines.append(line))
	if view.sites.size() != 3:
		return "Missing sites."
	for slot: int in 3:
		if slot == 0:
			# A claim whose answer was lost never holds up the other nails.
			view.pending = {2: [view.day, false]}
		await world._stand(view.sites[slot])
		view._process(0.25)
		if view.sound.stream != view.HUM or farm.verb_target().get("verb") != view.DIG:
			return "Missing hum or dig at %s, got %s." % [view.sites[slot], farm.verb_target()]
		CoopWalkers.stand(HOST, ForageView._ground(view.sites[slot] + Vector2.RIGHT * 1.3))
		if not view.target().is_empty():
			return "A cached dig stayed beyond reach."
		CoopWalkers.stand(HOST, ForageView._ground(view.sites[slot]))
		farm._unhandled_input(world._press(KEY_E))
		if not view.nails[slot].visible or not lines[-1].begins_with("Nail ") and slot != 2:
			return "No standing nail or note."
	view._process(0.25)
	if view.sound.playing or view.lamps.visible or lines[-1] != SurveyNails.DONE:
		return "No quiet all-found message."
	for way: String in ["bed", "inside", "away", "rover"]:
		CoopWalkers.finders[HOST] = true
		view.hook.hide()
		match way:
			"bed": FarmCommands.answered.emit(&"go_to_bed", [], "")
			"inside": CoopWalkers.enter_area(HOST, QuietHouse.ID)
			"away": GameState.player_places[HOST] = [ZonePresence.DOME, 0]
			"rover": CoopWalkers.out.erase(HOST)
		view._process(0)
		if not view.hook.visible or CoopWalkers.finders.has(HOST):
			return "Still holding on %s." % way
		GameState.player_places.erase(HOST)
		CoopWalkers.in_area.erase(HOST)
		await world._stand(SurveyNails.POST + Vector2.DOWN)
	return ""


func test_triangle_and_surface_budget() -> String:
	var meshes: Array[Mesh] = []
	var art: GDScript = preload("res://scripts/world/survey_nails_art.gd")
	for draw: Callable in [art.post, art.board, art.thread.bind(5), art.lamps.bind(5), art.nail, art.nail, art.nail, art.finder, art.finder, art.finder, art.finder, art.dust]:
		var kit := RoundKit.new()
		draw.call(kit)
		meshes.append(kit.mesh())
	var triangles: int = 0
	var surfaces: int = 0
	for mesh: Mesh in meshes:
		triangles += mesh.get_faces().size() / 3
		surfaces += mesh.get_surface_count()
	print("  Survey uses %d triangles and %d surfaces with four finders." % [triangles, surfaces])
	return "" if triangles <= 4000 and surfaces <= 21 else "Over budget."


func _view_with_row(row: Dictionary) -> Array:
	var view := SurveyNailsView.new()
	var lines: Array[String] = []
	view.message.connect(func(line: String) -> void: lines.append(line))
	view.day = GameClock.get_day_index()
	view.sites = [Vector2.INF, Vector2.INF, Vector2.INF]
	GameState.survey_rows = {GameState.local_player_id: row} if not row.is_empty() else {}
	return [view, lines]


func _row(day: int, ids: String, total: int) -> Dictionary:
	return {"days": {day: ids}, "total": total, "complete": 0}


func _drop(view: SurveyNailsView) -> void:
	GameState.survey_rows = {}
	for node: Node in [view.sound, view.thread, view.names, view.lamps, view]:
		node.free()


func test_lost_answers_real_refusal_and_morning() -> String:
	var start := GameClock.elapsed_days
	var made := _view_with_row({})
	var view: SurveyNailsView = made[0]
	var lines: Array[String] = made[1]
	var today: int = view.day
	var problem: String = ""
	for lost: String in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		view.pending = {0: [today, false]}
		view._settle(0, today, lost)
		if view.pending != {0: [today, false]} or lines[-1].contains("not saved"):
			problem = "An unanswered claim was thrown away."
		# A refusal after a lost answer may be the host seeing its own earlier save.
		view._settle(0, today, "Too far.")
		if not view.pending.has(0) or lines[-1].contains("not saved"):
			problem = "A refusal after a lost answer said not saved."
		GameState.survey_rows = {GameState.local_player_id: _row(today, "0", 1)}
		view._settle(0, today, SurveyNails.ALREADY)
		if not view.pending.is_empty() or not lines[-1].begins_with("Nail "):
			problem = "A saved retry looked like a failure."
		GameState.survey_rows = {}
	view.pending = {}
	view._settle(0, today, FarmCommands.WAITING_TEXT)
	if not view.pending.is_empty() or lines[-1].contains("not saved"):
		problem = "A request never sent became pending."
	view._settle(0, today, SurveyNails.ALREADY)
	if view.pending != {0: [today, true]} or lines[-1] != view.COUNTED:
		problem = "Already found is a success to keep until the rows show it."
	view.pending = {}
	view._settle(0, today, "Too far.")
	if not view.pending.is_empty() or not lines[-1].contains("not saved"):
		problem = "Real refusal was unclear."
	# Across 06:00: say counted only when the rows or an answer say so.
	GameClock.elapsed_days = float(today)
	for case: Array in [["", "", true], [ZonePresence.NO_ANSWER, "", false], ["", "0", true]]:
		view.pending = {0: [today, false]}
		GameState.survey_rows = {GameState.local_player_id: _row(today, case[1], 1)} if case[1] != "" else {}
		view._settle(0, today, case[0])
		if not view.pending.is_empty() or not lines[-1].contains("Yesterday") or lines[-1].contains("counted") != case[2]:
			problem = "No clear answer across 06:00: %s." % [lines[-1]]
	view.pending = {0: [today, false]}
	GameState.survey_rows = {GameState.local_player_id: _row(today, "0", 1)}
	view.refresh()
	if not view.pending.is_empty() or not lines[-1].contains("counted"):
		problem = "A new day did not check the saved row."
	GameClock.elapsed_days = start
	_drop(view)
	return problem


func test_late_saves_in_any_order_give_the_right_notes_once() -> String:
	var made := _view_with_row(_row(GameClock.get_day_index(), "201", 3))
	var view: SurveyNailsView = made[0]
	var lines: Array[String] = made[1]
	var today: int = view.day
	var problem: String = ""
	for order: Array in [[0, 1, 2], [2, 1, 0], [1, 2, 0]]:
		lines.clear()
		view.pending = {0: [today, true], 1: [today, true], 2: [today, true]}
		for slot: int in order:
			view._settle(slot, today, ZonePresence.NO_ANSWER)
		if lines.size() != 4 or lines.count(SurveyNails.DONE) != 1 or lines[-1] != SurveyNails.DONE or not view.pending.is_empty():
			problem = "Wrong messages for order %s: %s." % [order, lines]
		for slot: int in order:
			var n := SurveyNails.number(GameState.world_seed, "201".find(str(slot)))
			if not lines.any(func(line: String) -> bool: return line.begins_with("Nail %d. " % n)):
				problem = "Wrong note number for slot %d in order %s." % [slot, order]
	_drop(view)
	return problem


func test_hum_names_and_unseen_spots() -> String:
	var held: int = GameState.survey_total
	var made := _view_with_row({})
	var view: SurveyNailsView = made[0]
	var problem: String = _hum_and_names(view)
	GameState.survey_total = held
	_drop(view)
	return problem


func _hum_and_names(view: SurveyNailsView) -> String:
	view.sites = [Vector2.ZERO, Vector2(99, 99), Vector2(99, -99)]
	view.sound.stream = view.HUM
	view.sound.play()
	view.level = 3
	GameState.survey_rows = {GameState.local_player_id: _row(view.day, "0", 1)}
	view.refresh()
	if view.level != 0 or view.sound.playing:
		return "The hum went on after the nail was found."
	view.sites = [Vector2.INF, Vector2.INF, Vector2.INF]
	view.ids = ""
	if view.sample(Vector2.ZERO) != 0 or view.nearest != -1:
		return "A nail with no spot hummed."
	# Equal totals go by id, a higher total goes first, and only three names fit.
	GameState.survey_rows = {}
	for who: String in ["player_d", "player_b_with_a_long_name", "player_c", "player_a", "player_z"]:
		GameState.survey_rows[who] = {"days": {}, "total": 62 if who == "player_z" else 61, "complete": 0}
	GameState.survey_total = 306
	view.refresh()
	if CoopUI.player_name("player_b_with_a_long_name").length() <= Cosmetics.MAX_NAMEPLATE:
		return "The long name is not long."
	var expected: String = "\n".join(["PLAYER Z", "PLAYER A", "PLAYER B WITH A LONG NAME".left(Cosmetics.MAX_NAMEPLATE)])
	return "" if view.names.text == expected else "Wrong names on the board: %s." % [view.names.text.split("\n")]


func test_one_covered_slot_moves_alone_and_every_slot_finds_a_spot() -> String:
	return ForageTests.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		for crowded: bool in [false, true]:
			if crowded:
				for x: int in range(-60, 61, 4):
					for z: int in range(-60, 61, 4):
						farm.structures[Vector2i(x, z)] = {"kind": "shed", "rot": 0}
						farm.plantings[Vector3i(x + 2, 0, z)] = {}
			for seed_value: int in [1, 5, 99, 384, 1234, 77777]:
				farm.set_world_seed(seed_value)
				for day: int in 12:
					var sites := SurveyNails.spots(farm, day)
					for i: int in 3:
						if not sites[i].is_finite():
							return "No spot for slot %d on day %d seed %d crowded %s." % [i, day, seed_value, crowded]
						for j: int in i:
							if sites[i].distance_to(sites[j]) < 14.0:
								return "Slots %d and %d only %.1f m apart." % [i, j, sites[i].distance_to(sites[j])]
		farm.set_world_seed(384)
		farm.structures.clear()
		farm.plantings.clear()
		for day: int in 10:
			var before := SurveyNails.spots(farm, day)
			for slot: int in 3:
				farm.structures[Terrain.cell_at(before[slot])] = {"kind": "shed", "rot": 0}
				var after := SurveyNails.spots(farm, day)
				for other: int in 3:
					if other != slot and after[other] != before[other]:
						return "Covering slot %d moved slot %d on day %d." % [slot, other, day]
				if not after[slot].is_finite() or after[slot] == before[slot]:
					return "A covered slot stayed put or lost its spot."
				farm.structures.erase(Terrain.cell_at(before[slot]))
		return "")


func test_well_pad_and_snow_bank_are_never_a_nail_site() -> String:
	return ForageTests.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		var open := SurveyNails.paths(farm)
		for cell: Vector2i in SnowBank.cells():
			if open.has(cell):
				return "A snow bank cell is open ground."
		var sites := SurveyNails.spots(farm, 3)
		var cell := Terrain.cell_at(sites[1])
		farm.well_state = {"cell0": [cell.x - 1, cell.y - 1]}
		var moved := SurveyNails.spots(farm, 3)
		if not sites[1].is_finite() or not moved[1].is_finite() or moved[1] == sites[1] or moved[0] != sites[0] or moved[2] != sites[2] or WellRig.on_pad(farm.well_state, Terrain.cell_at(moved[1])):
			return "A well pad on a nail did not move only that nail."
		farm.well_state = WellRig.clean()
		return "")


func test_a_found_nail_hides_instead_of_jumping() -> String:
	var view := SurveyNailsView.new()
	Engine.get_main_loop().root.add_child(view)
	var saved_rows: Dictionary = GameState.survey_rows
	var problem: String = ""
	var sites: Array[Vector2] = view.sites.duplicate()
	GameState.survey_rows = {GameState.local_player_id: _row(view.day, "1", 1)}
	view.refresh()
	var cell := Terrain.cell_at(sites[1])
	var stood: Vector3 = view.nails[1].position
	if not view.nails[1].visible:
		problem = "A found nail was not standing."
	GameState.structures[cell] = {"kind": "shed", "rot": 0}
	view.refresh()
	if view.nails[1].visible or view.nails[1].position != stood:
		problem = "A covered found nail moved or stayed."
	if view.sites[0] != sites[0] or view.sites[2] != sites[2]:
		problem = "Covering one nail moved another."
	GameState.structures.erase(cell)
	view.refresh()
	if not view.nails[1].visible or view.nails[1].position != stood:
		problem = "The nail did not come back where it stood."
	GameState.survey_rows = saved_rows
	view.free()
	return problem


func test_reloaded_nail_stays_at_the_spare_after_the_land_clears() -> String:
	return ForageTests.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		var cell := Terrain.cell_at(SurveyNails.spots(farm, 3)[0])
		farm.dug[cell] = 1
		var spare := SurveyNails.spots(farm, 3)[0]
		ForageTests.new()._stand(farm, spare)
		farm._walkers().finders[HOST] = true
		if farm.dig_survey_nail(0, 3) != "":
			return "Could not dig the spare."
		farm.dug.clear()
		if farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict()))) != "":
			return "Could not load the spare."
		var rows := GameState.survey_rows
		var seed_before := GameState.world_seed
		GameState.world_seed = farm.world_seed
		GameState.survey_rows = farm.survey_rows
		var view := SurveyNailsView.new()
		Engine.get_main_loop().root.add_child(view)
		view._loaded()
		var stayed := view.nails[0].visible and view.nails[0].position == ForageView._ground(spare)
		view.free()
		GameState.survey_rows = rows
		GameState.world_seed = seed_before
		return "" if stayed else "A dug nail jumped back to the first site.")


func test_bounded_history_keeps_totals_and_will_not_pay_old_days() -> String:
	return ForageTests.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		var days: Dictionary = {}
		for day: int in SurveyNails.HISTORY:
			days[day] = "012"
		farm.survey_total = days.size() * 3
		farm.survey_rows[HOST] = {"total": farm.survey_total, "complete": days.size(), "days": days}
		GameClock.elapsed_days = SurveyNails.HISTORY
		ForageTests.new()._stand(farm, SurveyNails.spots(farm, GameClock.get_day_index())[0])
		farm._walkers().finders[HOST] = true
		if farm.dig_survey_nail(0, GameClock.get_day_index()) != "" or days.size() != SurveyNails.HISTORY or days.has(0):
			return "Old receipts stopped new finds."
		GameClock.elapsed_days = 0
		if farm.farm_from_dict(farm.farm_to_dict()) != "" or farm.survey_total != SurveyNails.HISTORY * 3 + 1:
			return "Archived totals failed after a rewind."
		days[0] = "012"
		return "" if SurveyNails.problem({HOST: {"total": 1, "complete": 0, "days": days}}, 1, [HOST]) != "" else "Accepted oversized history.")


# A real view asking a host that answers late. `check` gets the view, its lines and the host.
func _with_slow_host(check: Callable) -> String:
	var world: World = World.new()
	var saved: Dictionary = world._saved()
	var finders: Dictionary = CoopWalkers.finders.duplicate()
	var remote: Callable = FarmCommands.remote
	var host := SlowHost.new()
	GameState.player_places.clear()
	CoopWalkers.in_area.clear()
	CoopWalkers.riding.clear()
	GameState.set_world_seed(1234)
	GameState.survey_rows = {}
	GameState.survey_total = 0
	FarmCommands.guest = true
	FarmCommands.remote = host.ask
	FarmCommands.cancel_wait()
	var view := SurveyNailsView.new()
	Engine.get_main_loop().root.add_child(view)
	var lines: Array[String] = []
	view.message.connect(func(line: String) -> void: lines.append(line))
	var problem: String = check.call(view, lines, host)
	view.free()
	FarmCommands.cancel_wait()
	FarmCommands.remote = remote
	world._put_back(saved)
	CoopWalkers.finders.assign(finders)
	return problem


# Presses E over the nail. "" or why the press did not reach the host.
func _press_on(view: SurveyNailsView, slot: int, host: SlowHost) -> String:
	var at: Vector2 = view.sites[slot]
	if not at.is_finite():
		return "No spot for slot %d." % slot
	CoopWalkers.out[HOST] = [at.x, 0.0, at.y, 0.0, 0.0]
	CoopWalkers.finders[HOST] = true
	view.sample(at)
	var before: int = host.asked
	view.use()
	return "" if host.asked == before + 1 and view.asking and view.asked == slot else "The press on slot %d was not sent." % slot


# What FarmSync does with the host's rows: set them, then signal.
func _sync(ids: String) -> void:
	GameState.survey_rows = {HOST: {"days": {GameClock.get_day_index(): ids}, "total": ids.length(), "complete": int(ids.length() == 3)}}
	GameState.survey_total = ids.length()
	GameState.nails_changed.emit()


func _load(world_seed: int, ids: String, day: int) -> String:
	var data: Dictionary = GameState.farm_to_dict()
	data.world_seed = world_seed
	data.survey_rows = {HOST: {"days": {day: ids}, "total": ids.length(), "complete": int(ids.length() == 3)}} if ids != "" else {}
	data.survey_total = ids.length()
	GameClock.elapsed_days += day - GameClock.get_day_index()
	return GameState.farm_from_dict(data)


func test_a_load_forgets_where_the_last_farms_nails_stood() -> String:
	return _with_slow_host(func(view: SurveyNailsView, _lines: Array[String], _host: SlowHost) -> String:
		_sync("1")
		var first: Vector2 = view.sites[1]
		if not first.is_finite() or not view.nails[1].visible:
			return "The first farm's nail is not standing."
		var problem := _load(5, "1", view.day)
		if problem != "" or not view.sites[1].is_finite() or view.sites[1] == first:
			return "The second farm needs its own spot. " + problem
		if not view.nails[1].visible or view.nails[1].position != ForageView._ground(view.sites[1]):
			return "A found nail is missing after a load on the same day."
		return "")


func test_an_answer_from_before_a_load_is_dropped() -> String:
	return _with_slow_host(func(view: SurveyNailsView, lines: Array[String], host: SlowHost) -> String:
		var problem := _press_on(view, 0, host)
		if problem != "":
			return problem
		view.pending = {1: [view.day, true]}
		problem = _load(5, "", view.day + 1)
		if problem != "" or view.asking or view.asked != -1 or not view.pending.is_empty() or not lines.is_empty():
			return "The load kept an old press: %s %s %s. %s" % [view.asked, view.pending, lines, problem]
		FarmCommands.cancel_wait()
		problem = _press_on(view, 2, host)
		if problem != "":
			return "After a load: " + problem
		host.said.emit(1, "")
		if not lines.is_empty() or not view.pending.is_empty() or not view.asking or view.asked != 2:
			return "An old answer settled on the new farm: %s %s." % [view.pending, lines]
		_sync("2")
		host.said.emit(2, "")
		if view.asking or view.asked != -1 or lines.size() != 1 or not lines[0].begins_with("Nail "):
			return "The new farm's own answer was lost: %s." % [lines]
		return "")


func test_all_found_is_said_once_while_the_third_answer_is_awaited() -> String:
	# Rows as they arrive, and "!" for the answer: yes, or lost (null).
	for steps: Array in [["012", "!"], ["!", "012"], ["01", "!", "012"], ["2", "!", "201"], ["0", "012", "!"], ["01", "012", "!"]]:
		for answer: Variant in ["", null]:
			var problem := _with_slow_host(func(view: SurveyNailsView, lines: Array[String], host: SlowHost) -> String:
				var sent := _press_on(view, 2, host)
				if sent != "":
					return sent
				view.pending = {0: [view.day, true], 1: [view.day, true]}
				for step: String in steps:
					if step == "!":
						host.said.emit(1, answer)
					else:
						_sync(step)
				var notes: Array = lines.filter(func(line: String) -> bool: return line.begins_with("Nail "))
				if lines.count(SurveyNails.DONE) != 1 or lines[-1] != SurveyNails.DONE or notes.size() != 3 or not view.pending.is_empty():
					return "Got %s." % [lines]
				for place: int in 3:
					if not notes.any(func(line: String) -> bool: return line.begins_with("Nail %d. " % SurveyNails.number(GameState.world_seed, place))):
						return "Missing note %d in %s." % [place, lines]
				return "")
			if problem != "":
				return "Order %s, answer %s: %s" % [steps, answer, problem]
	return ""


func test_a_counted_dig_speaks_before_its_row_arrives() -> String:
	return _with_slow_host(func(view: SurveyNailsView, lines: Array[String], host: SlowHost) -> String:
		var problem := _press_on(view, 0, host)
		if problem != "":
			return problem
		host.said.emit(1, "")
		if lines != [view.COUNTED]:
			return "A counted dig said %s." % [lines]
		view.refresh()
		if lines.size() != 1:
			return "Waiting for the row repeated the line: %s." % [lines]
		_sync("0")
		view.refresh()
		if lines.size() != 2 or not lines[1].begins_with("Nail %d. " % SurveyNails.number(GameState.world_seed, 0)):
			return "The row should bring the note once: %s." % [lines]
		return "")


func test_spots_are_read_only_and_leave_forage_alone() -> String:
	return ForageTests.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		farm.set_world_seed(4321)
		Forage.current(farm.world_seed)
		var pearls: Array[Dictionary] = Forage._pearls
		var sites: Dictionary = Forage._sites.duplicate()
		var spots := SurveyNails.spots(farm, 40)
		if not spots.is_read_only() or not SurveyNails.spots(farm, 40).is_read_only():
			return "A caller could change every caller's spots."
		if not is_same(Forage._pearls, pearls) or Forage._sites.keys() != sites.keys():
			return "Asking for another day threw away today's finds."
		for day: int in sites:
			if not is_same(Forage._sites[day], sites[day]):
				return "Today's finds were worked out again."
		return "")


func test_a_dig_lets_the_quests_look_and_a_refusal_does_not() -> String:
	return ForageTests.new()._with_farm(func(base: GameStateScript, _today: Array[Dictionary]) -> String:
		var farm := QuestFarm.new()
		farm.build_registry()
		farm.set_world_seed(base.world_seed)
		farm.walkers_node = base.walkers_node
		farm.walkers_node.finders[HOST] = true
		var commands: Node = FarmCommands.get_script().new()
		commands.state = farm
		commands.walkers = base.walkers_node
		var day: int = GameClock.get_day_index()
		var at := SurveyNails.spots(farm, day)[0]
		ForageTests.new()._stand(farm, at + Vector2.RIGHT * 9)
		farm.looks = 0
		var problem: String = ""
		if commands.execute(HOST, &"dig_survey_nail", [0, day]) == "" or farm.looks != 0:
			problem = "A refused dig made the quests look."
		ForageTests.new()._stand(farm, at)
		var answer: String = commands.execute(HOST, &"dig_survey_nail", [0, day])
		if answer != "" or farm.looks != 1:
			problem = "A dig gave '%s' and %d quest looks." % [answer, farm.looks]
		commands.free()
		farm.free()
		return problem)


func test_prompt_order_at_the_post() -> String:
	var world: World = World.new()
	var saved: Dictionary = world._saved()
	var paused := GameClock.paused
	GameClock.paused = true
	GameState.set_world_seed(1234)
	var farm: Node = await world._open_farm()
	var problem: String = await _post_order(world, farm)
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.paused = paused
	return problem


func _post_order(world: World, farm: Node) -> String:
	const POST_VERB: String = "Take the finder"
	var me: Vector2 = SurveyNails.POST + Vector2.DOWN * 2.4
	var finds: ForageView = farm._forage
	var pack: ForageTests = ForageTests.new()
	for full: bool in [false, true]:
		GameState.walk_collectibles.seed_stock = WalkAreaState.COUNT_MAX if full else 0
		# The rover out of reach, farther off than the post, then nearer.
		for rover: float in [40.0, 4.5, 1.8]:
			await world._stand(me)
			await world._park(farm, me + Vector2.DOWN * rover)
			for tick: int in 2:
				await world._tree().physics_frame
			for packet: bool in [false, true]:
				finds.left.clear()
				finds._last_at = Vector2.INF
				if packet:
					pack._packet(finds, me + Vector2.LEFT)
				var chosen: Dictionary = farm.verb_target()
				var wanted: String = "forage" if packet and not full else farm.VERB_ROVER if rover < 2.4 else POST_VERB
				var got: String = "forage" if chosen.has("forage") else str(chosen.get("verb", "nothing"))
				if got != wanted:
					return "Full pack %s, rover %.1f m, packet %s: got %s, not %s." % [full, rover, packet, got, wanted]
	return ""
