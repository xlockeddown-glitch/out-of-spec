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
