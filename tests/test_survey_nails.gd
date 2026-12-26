extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID
const World: GDScript = preload("res://tests/test_claim_world.gd")
const ForageTests: GDScript = preload("res://tests/test_forage.gd")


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
						return "Blocked site at %s." % at
					if Terrain.water_depth_m(at, true) > 0 or OuterFill.on_drawn_path(at, 0.65) or BiomeData.on_road(at):
						return "Wet or paved site at %s." % at
					for other: Vector2 in sites:
						if at != other and at.distance_to(other) < 14.0:
							return "Too close."
					for find: Dictionary in finds:
						if at.distance_to(find.at) < 6.0:
							return "Crowded a forage spot."
		return "")


func test_building_moves_a_nail() -> String:
	return ForageTests.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		var first := SurveyNails.spots(farm, 3)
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
			view.pending = [2, view.day, 0, 0]
		await world._stand(view.sites[slot])
		view._process(0.25)
		if view.sound.stream != view.HUM or farm.verb_target().get("verb") != view.DIG:
			return "Missing hum or dig at %s, got %s." % [view.sites[slot], farm.verb_target()]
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


func test_lost_answers_real_refusal_and_morning() -> String:
	var start := GameClock.elapsed_days
	var view := SurveyNailsView.new()
	var lines: Array[String] = []
	view.message.connect(func(line: String) -> void: lines.append(line))
	view.day = GameClock.get_day_index()
	var problem: String = ""
	for lost: String in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
		view.pending = [0, view.day, 0, 0]
		view._finish(lost)
		if view.pending != [0, view.day, 0, 0] or lines[-1].contains("not saved"):
			problem = "An unanswered claim was thrown away."
		view._finish(SurveyNails.ALREADY)
		if not view.pending.is_empty() or not lines[-1].begins_with("Nail "):
			problem = "A saved retry looked like a failure."
	view.pending = [0, view.day, 0, 0]
	view._finish("Too far.")
	if not view.pending.is_empty() or not lines[-1].contains("not saved"):
		problem = "Real refusal was unclear."
	for reply: String in ["", FarmCommands.WAITING_TEXT]:
		view.pending = [0, view.day, 0, 0]
		GameClock.elapsed_days = float(view.day)
		view._finish(reply)
		if not view.pending.is_empty() or not lines[-1].contains("Yesterday") or lines[-1].contains("counted") != reply.is_empty():
			problem = "No clear answer across 06:00."
	GameClock.elapsed_days = start
	for node: Node in [view.sound, view.thread, view.names, view.lamps, view]:
		node.free()
	return problem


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
