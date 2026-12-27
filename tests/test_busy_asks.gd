extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Ground: GDScript = preload("res://tests/test_forage.gd")
const Jobs: GDScript = preload("res://tests/test_small_daily_jobs.gd")
const Book: GDScript = preload("res://tests/test_burrow_book.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const WILD: String = "daily_kestrel_wild"
const NIGHT: String = "daily_lin_night"
const HEN: String = "daily_roz_hen"
const POCKETS: String = "daily_bram_pockets"
const PEBBLE: String = "daily_odalys_pebble"
const FROST: String = "daily_rill_frost"
const DOORS: String = "daily_orin_doors"
const URN: String = "daily_odalys_urn"
const BOX: String = "daily_tibby_box"
const TRACKS: String = "daily_lin_tracks"
const DEW: String = "daily_rill_dew"
const IDS: Array[String] = [WILD, NIGHT, HEN, POCKETS, PEBBLE, FROST, DOORS, URN, BOX, TRACKS, DEW]
const OWN: Array[String] = [WILD, NIGHT, HEN]
const GATES: Dictionary = {WILD: ["first_flare_night"], HEN: ["something_orange", "the_gate_key"], FROST: ["somethings_biting"]}


static func quest(id: String) -> Dictionary:
	return DataManager.get_record(&"quests", id, "quests")


static func left(farm: Farm, id: String, who: String = HOST) -> int:
	var check: Dictionary = quest(id).offer.duplicate()
	check.check = check.when
	return DailyOffers.value(farm, check, who)


func test_eleven_phone_asks() -> String:
	var pay: Array[int] = [40, 40, 40, 40, 40, 50, 30, 30, 60, 50, 40]
	var need: Array[int] = [2, 1, 1, 5, 3, 2, 1, 1, 1, 1, 2]
	var targets: Array[int] = [2, 1, 1, 3, 2, 1, 1, 1, 1, 1, 2]
	var counters: Array[String] = ["meet_*", "meet_night_rabbits", "meet_mine_hen", "forage_*", "forage_pebble", "forage_frost", "count_doors", "log_urn", "featured_box", "forage_heap", "forage_dew"]
	for i: int in IDS.size():
		var id: String = IDS[i]
		var ask: Dictionary = quest(id)
		if ask.is_empty() or QuestEngine.data_problem(ask) != "" or ask.steps.size() != 1:
			return "Invalid daily ask %s." % id
		if ask.rewards.size() != 3 or ask.rewards.credits != pay[i] or ask.rewards.xp_certificate != 25 or ask.offer.get("at_least", 1) != need[i]:
			return "Wrong rewards or offer threshold for %s." % id
		var step: Dictionary = ask.steps[0]
		if step.counter != counters[i] or QuestEngine.step_need(step) != targets[i] or (step.get("whose", "") == "farm") != (id not in OWN):
			return "Wrong work or player for %s." % id
		for path: String in [ask.offer_line, ask.rewards.phone]:
			if not path.begins_with("npcs/%s/quests/%s_" % [id.get_slice("_", 1), id]) or QuestEngine.phone_line(path) in ["", path]:
				return "Missing line for %s at %s." % [id, path]
	for bad: Dictionary in [{"when": "meetings_left", "kind": "stone"}, {"when": "finds_lying", "kind": "pair"},
			{"when": "job_open", "job": "fish"}, {"when": "job_open"}]:
		if DailyOffers.problem(bad) == "":
			return "Accepted a made-up offer %s." % bad
	return ""


func test_ground_counts_cover_and_night() -> String:
	return Ground.new()._with_farm(func(farm: Farm, finds: Array[Dictionary]) -> String:
		var visits: Array[Dictionary] = Meetings.for_day(farm.world_seed, 3)
		if left(farm, WILD) != 6 or left(farm, NIGHT) != 2 or left(farm, POCKETS) != 20 or left(farm, PEBBLE) != 8 or left(farm, FROST) != 4:
			return "A night or cave kind counted by day, or a named kind was missed."
		farm.structures[Terrain.cell_at(visits[0].at)] = {"kind": "shed", "rot": 0}
		farm.structures[Terrain.cell_at(finds[0].at)] = {"kind": "shed", "rot": 0}
		if left(farm, WILD) != 5 or left(farm, POCKETS) != 19:
			return "Counted a visit or a find under a shed."
		farm.structures.clear()
		finds = finds.filter(func(find: Dictionary) -> bool: return find.kind != "list" and not Forage.KINDS[find.kind].night)
		for i: int in 18:
			if i < 6:
				_stand(farm, HOST, visits[i].at)
				farm.meet_animal(visits[i].id, 3, HOST)
				if left(farm, WILD) != 5 - i or left(farm, WILD, "player_2") != 6:
					return "Visit %d must count for the visitor alone." % (i + 1)
			_stand(farm, HOST, finds[i].at)
			if farm.take_forage(finds[i].id, 3, HOST) != "" or left(farm, POCKETS, "player_2") != 19 - i:
				return "Find %d must be gone for everyone." % (i + 1)
		if left(farm, NIGHT) != 2 or left(farm, FROST) != 4 or left(farm, PEBBLE) != 0:
			return "Expected both night kinds and no pebbles."
		return "")


func test_hen_only_when_in_the_mine() -> String:
	return Ground.new()._with_farm(func(farm: Farm, _finds: Array[Dictionary]) -> String:
		var seen: Array[int] = []
		for day: int in range(1, Meetings.CAVES.size() + 1):
			GameClock.elapsed_days = float(day - 1)
			var there: int = int(Meetings.cave_for_day(farm.world_seed, day).any(func(m: Dictionary) -> bool: return m.kind == "mine_hen"))
			if left(farm, HEN) != there:
				return "Wrong day for a hen on day %d." % day
			seen.append(there)
		return "" if 0 in seen and 1 in seen else "The test needs both days.")


func test_jobs_close_and_reopen() -> String:
	return Ground.new()._with_farm(func(farm: Farm, _finds: Array[Dictionary]) -> String:
		GameClock.elapsed_days = 16.0
		farm.burrow_end_state = Book.new()._book()
		farm.sticks_state = Jobs.GREETED.duplicate()
		farm.sticks_state.said = ""
		if left(farm, URN) + left(farm, DOORS) + left(farm, BOX) != 0:
			return "A job came before its place was ready."
		farm.burrow_end_state = Book.new()._counted()
		farm.shuttle_licensed = true
		farm.credits = Shuttle.fare()
		if left(farm, DOORS) != 0 or left(farm, BOX) != 0:
			return "The story already took this round and we have never reached Phobos."
		farm._count_quest_action(HOST, farm.REACHED_PREFIX + Shuttle.PHOBOS)
		farm.credits = 0
		if left(farm, BOX) != 0:
			return "No fare or voucher."
		farm.hullabaloo_voucher = Hullabaloo.HELD
		if left(farm, BOX) != 1:
			return "The voucher covers the trip."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(17, 14.0)
		if left(farm, BOX) != 0:
			return "The shuttle window has shut."
		farm.sticks_state = Jobs.GREETED.duplicate()
		for id: String in [URN, DOORS, BOX]:
			GameClock.elapsed_days = 20.0
			if left(farm, id) != 1:
				return "Expected %s to be open." % id
			do_ask(farm, id, HOST)
			if left(farm, id) != 0:
				return "%s stayed open after today's job." % id
			GameClock.elapsed_days = 21.0
			if left(farm, id) != 1:
				return "%s stayed closed the next morning." % id
		return "")


static func prepare(farm: Farm, id: String) -> void:
	match id:
		DOORS:
			farm.burrow_end_state = Book.new()._counted()
		URN:
			farm.sticks_state = Jobs.GREETED.duplicate()
		BOX:
			farm.shuttle_licensed = true
			farm._count_quest_action(HOST, farm.REACHED_PREFIX + Shuttle.PHOBOS)
			farm.credits = maxi(farm.credits, Shuttle.fare())


static func _stand(farm: Farm, who: String, at: Vector2) -> void:
	farm.walkers_node.stand(who, Vector3(at.x, 0.0, at.y))


static func _inside(farm: Farm, who: String, room: String, cell: Vector2i) -> void:
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(cell)
	farm.walkers_node.in_area[who] = {"area": room, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


## Use the same commands for the mixed weeks and the single-ask fixtures.
static func do_ask(farm: Farm, id: String, who: String) -> void:
	var day: int = GameClock.get_day_index()
	var walkers: Node = farm.walkers_node
	if id in [NIGHT, FROST, DOORS]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 21.0)
	match id:
		WILD, NIGHT:
			var needed: int = 2 if id == WILD else 1
			for m: Dictionary in Meetings.for_day(farm.world_seed, day):
				if (m.kind == "night_rabbits" if id == NIGHT else not Meetings.KINDS[m.kind].night) and not farm.meeting_covered(m.at):
					_stand(farm, who, m.at)
					farm.meet_animal(m.id, day, who)
					needed -= 1
					if needed == 0:
						break
		HEN:
			for m: Dictionary in Meetings.cave_for_day(farm.world_seed, day):
				if m.kind == "mine_hen":
					farm.player_places[who] = [WalkArea.get_area(m.area).hub_place, 0]
					_inside(farm, who, m.area, m.cell)
					farm.meet_animal(m.id, day, who)
		TRACKS:
			for spot: Dictionary in Forage.for_day(farm.world_seed, day):
				if spot.id in Forage.TRAIL:
					_stand(farm, who, spot.at)
					farm.take_forage(spot.id, day, who)
		POCKETS, PEBBLE, FROST, DEW:
			var needed: int = {POCKETS: 3, PEBBLE: 2, FROST: 1, DEW: 2}[id]
			for find: Dictionary in Forage.for_day(farm.world_seed, day):
				if (find.kind == quest(id).offer.kind if id != POCKETS else not Forage.KINDS[find.kind].night) and not farm.forage_covered(find.at):
					_stand(farm, who, find.at)
					farm.take_forage(find.id, day, who)
					needed -= 1
					if needed == 0:
						break
		DOORS:
			_inside(farm, who, BurrowEnd.ID, BurrowEnd.CELLS.bays)
			farm.burrow_round(Book.KIND, day, BurrowBook.at_home(Book.KIND, 6, day), who)
		URN:
			_inside(farm, who, BShift.ID, BShift.CELLS.book)
			farm.sticks_step("log", day, who)
		BOX:
			var piece: Dictionary = Jobs.piece_for(farm.world_seed, day)
			var at: Vector3 = HullabalooTown.spot(HullabalooHub.READ_AT.Bench)
			farm.player_places[who] = [Shuttle.HULLABALOO, 0]
			walkers.on_moon[who] = {"moon": Shuttle.HULLABALOO, "pose": [at.x, at.y, at.z, 0.0, 0.0]}
			farm.take_hullabaloo_find(piece.id, day, who)
			var answer: float = CurioCase.solve(piece.kind, piece.readings, piece.claim).answer
			farm.test_curio(piece.curio, CurioCase.kind(piece.kind).test, answer, who)
	farm.player_places.erase(who)
	walkers.in_area.erase(who)
	walkers.on_moon.erase(who)
	walkers.out.erase(who)


static func morning(farm: Farm, id: String, start: int) -> void:
	GameClock.elapsed_days = float(start - 1)
	if id == HEN:
		for offset: int in Meetings.CAVES.size():
			GameClock.elapsed_days = float(start - 1 + offset)
			if left(farm, HEN) == 1:
				break


static func finish_gates(farm: Farm, id: String) -> void:
	for gate: String in GATES.get(id, []):
		farm.quest_state[gate] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": 1}


func test_each_given_done_and_paid_once() -> String:
	for id: String in IDS:
		var problem: String = Ground.new()._with_farm(_paid.bind(id))
		if problem != "":
			return "%s. %s" % [id, problem]
	return ""


func _paid(farm: Farm, _finds: Array[Dictionary], id: String) -> String:
	var ask: Dictionary = quest(id)
	var alone: Array[String] = [HOST]
	morning(farm, id, 21)
	prepare(farm, id)
	farm.lab_xp = farm.xp_for_level(3)
	finish_gates(farm, id)
	for gate: String in GATES.get(id, []):
		farm.quest_state.erase(gate)
		if QuestEngine.is_offered(farm, ask, alone, HOST):
			return "Asked before %s." % gate
		finish_gates(farm, id)
	QuestEngine._update_dailies(farm, [ask], alone, true)
	if QuestEngine.daily_ask(farm, HOST) != ask or QuestEngine.daily_done(farm, HOST):
		return "Expected the new ask."
	do_ask(farm, id, HOST)
	var before: int = farm.credits
	for i: int in 2:
		QuestEngine._update_dailies(farm, [ask], alone, true)
		if not QuestEngine.daily_done(farm, HOST) or farm.credits != before + ask.rewards.credits:
			return "Wrong payment on look %d." % (i + 1)
		var held: Dictionary = farm.held_xp_certificates(HOST)
		if held.size() != 1 or held.values()[0] != 25 or farm.xp_certificate_source(held.keys()[0]) != id:
			return "Expected one certificate."
	return ""


func test_save_that_knows_only_the_previous_asks() -> String:
	return Ground.new()._with_farm(func(farm: Farm, _finds: Array[Dictionary]) -> String:
		farm.lab_xp = farm.xp_for_level(3)
		var old: Array[Dictionary] = QuestEngine.daily_quests().filter(func(ask: Dictionary) -> bool: return ask.id not in IDS)
		if old.size() != 22:
			return "Expected the previous 22 asks."
		QuestEngine._update_dailies(farm, old, [HOST], true)
		var held: Dictionary = QuestEngine.daily_ask(farm, HOST)
		if held.is_empty():
			return "No old ask to save."
		var entry: Dictionary = farm.player_quest_state[HOST][held.id].duplicate(true)
		farm.quests_known.assign(QuestEngine.all_ids().filter(func(id: String) -> bool: return id not in IDS))
		var saved: Dictionary = str_to_var(var_to_str(farm.farm_to_dict()))
		farm.player_quest_state.clear()
		var problem: String = farm.farm_from_dict(saved)
		if problem != "":
			return problem
		farm.update_quests_on_load()
		if QuestEngine.daily_ask(farm, HOST) != held or farm.player_quest_state[HOST][held.id] != entry:
			return "Loading the new pool changed the held ask."
		return "")


func _at_hour(day: int, hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)


func test_the_last_night_of_the_day_is_over_at_dawn() -> String:
	return Ground.new()._with_farm(func(farm: Farm, finds: Array[Dictionary]) -> String:
		farm.lab_xp = farm.xp_for_level(3)
		var dawn: float = DataManager.get_number(&"day_night", "dawn_hour", 4.5)
		var dusk: float = DataManager.get_number(&"day_night", "dusk_hour", 19.5)
		# Hour, then what is left of: the wild visit, night rabbits, frost, pockets, pebbles (pockets leave the dew out in the last hour).
		var rows: Array = [[12.0, 6, 2, 4, 20, 8], [dusk + 1.0, 6, 2, 4, 20, 8], [1.0, 6, 2, 4, 20, 8], [dawn - 0.1, 6, 2, 4, 20, 8],
			[dawn + 0.1, 6, 0, 0, 23, 8], [5.0, 6, 0, 0, 23, 8], [5.9, 6, 0, 0, 20, 8]]
		for row: Array in rows:
			_at_hour(3, row[0])
			var got: Array[int] = [left(farm, WILD), left(farm, NIGHT), left(farm, FROST), left(farm, POCKETS), left(farm, PEBBLE)]
			if got != [row[1], row[2], row[3], row[4], row[5]]:
				return "At %s the asks looked at %s." % [row[0], got]
		var visits: Array[Dictionary] = Meetings.for_day(farm.world_seed, 3)
		var rabbits: Dictionary = visits.filter(func(m: Dictionary) -> bool: return m.kind == "night_rabbits" and not farm.meeting_covered(m.at))[0]
		var by_day: Dictionary = visits.filter(func(m: Dictionary) -> bool: return not Meetings.KINDS[m.kind].night and not farm.meeting_covered(m.at))[0]
		var frost: Dictionary = finds.filter(func(f: Dictionary) -> bool: return f.kind == "frost")[0]
		# The game itself agrees: at dawn the night things are gone and the day ones can be met.
		_at_hour(3, 5.0)
		_stand(farm, HOST, rabbits.at)
		farm.meet_animal(rabbits.id, 3, HOST)
		_stand(farm, HOST, frost.at)
		if farm.met_today(rabbits.id, HOST) or farm.take_forage(frost.id, 3, HOST) == "":
			return "Night things could be had at dawn."
		_stand(farm, HOST, by_day.at)
		farm.meet_animal(by_day.id, 3, HOST)
		if not farm.met_today(by_day.id, HOST):
			return "A daytime animal could not be met at dawn."
		_at_hour(3, 1.0)
		var other: Dictionary = visits.filter(func(m: Dictionary) -> bool: return not Meetings.KINDS[m.kind].night and m.id != by_day.id and not farm.meeting_covered(m.at))[0]
		_stand(farm, HOST, other.at)
		farm.meet_animal(other.id, 3, HOST)
		if farm.met_today(other.id, HOST):
			return "A daytime animal was met in the middle of the night."
		return "")


func test_a_guest_who_joins_late_is_asked_only_what_is_left() -> String:
	return Ground.new()._with_farm(func(farm: Farm, _finds: Array[Dictionary]) -> String:
		farm.lab_xp = farm.xp_for_level(3)
		for id: String in [WILD, NIGHT, FROST]:
			finish_gates(farm, id)
		# Hour, then whether the night ask, the frost ask and the wild ask can come.
		var rows: Array = [[12.0, true, true, true], [20.0, true, true, true], [2.0, true, true, true], [4.0, true, true, true],
			[4.6, false, false, true], [5.5, false, false, true]]
		for row: Array in rows:
			_at_hour(3, row[0])
			for i: int in 3:
				var ask: Dictionary = quest([NIGHT, FROST, WILD][i])
				var alone: Array[String] = ["player_2"]
				var given: bool = QuestEngine.pick_daily(farm, [ask] as Array[Dictionary], "player_2", 3) == ask
				QuestEngine._update_dailies(farm, [ask] as Array[Dictionary], alone, true)
				var held: bool = QuestEngine.daily_ask(farm, "player_2") == ask
				farm.player_quest_state.erase("player_2")
				if given != row[1 + i] or held != row[1 + i]:
					return "At %s a guest coming in was %s %s." % [row[0], "not asked" if row[1 + i] else "asked", ask.id]
		return "")


func test_work_used_up_stops_the_ask() -> String:
	for id: String in [WILD, NIGHT, HEN, POCKETS, PEBBLE, FROST]:
		var problem: String = Ground.new()._with_farm(_used_up.bind(id))
		if problem != "":
			return "%s. %s" % [id, problem]
	return ""


func _used_up(farm: Farm, _finds: Array[Dictionary], id: String) -> String:
	var ask: Dictionary = quest(id)
	var alone: Array[String] = [HOST]
	morning(farm, id, 21)
	prepare(farm, id)
	farm.lab_xp = farm.xp_for_level(3)
	finish_gates(farm, id)
	var day: int = GameClock.get_day_index()
	_at_hour(day, 21.0 if id in [NIGHT, FROST] else 12.0)
	if not QuestEngine.is_offered(farm, ask, alone, HOST):
		return "Not asked while the work was there."
	var kind: String = str(ask.offer.get("kind", ""))
	match id:
		WILD, NIGHT:
			for m: Dictionary in Meetings.for_day(farm.world_seed, day):
				if (m.kind == kind if kind != "" else not Meetings.KINDS[m.kind].night) and not farm.meeting_covered(m.at):
					_stand(farm, HOST, m.at)
					farm.meet_animal(m.id, day, HOST)
		HEN:
			do_ask(farm, HEN, HOST)
		_:
			for find: Dictionary in Forage.for_day(farm.world_seed, day):
				if (find.kind == kind if kind != "" else not Forage.KINDS[find.kind].night) and not farm.forage_covered(find.at):
					_stand(farm, HOST, find.at)
					farm.take_forage(find.id, day, HOST)
	farm.player_quest_state.erase(HOST)
	if left(farm, id) != 0 or QuestEngine.is_offered(farm, ask, alone, HOST):
		return "Still asked with all of it used up."
	if not QuestEngine.pick_daily(farm, [ask] as Array[Dictionary], HOST, day).is_empty():
		return "Picked with all of it used up."
	return ""


func test_the_box_ask_by_cash_licence_and_place() -> String:
	return Ground.new()._with_farm(func(farm: Farm, _finds: Array[Dictionary]) -> String:
		GameClock.elapsed_days = 16.0
		farm.shuttle_licensed = true
		farm._count_quest_action(HOST, farm.REACHED_PREFIX + Shuttle.PHOBOS)
		farm.credits = Shuttle.fare()
		if farm.hullabaloo_voucher == Hullabaloo.HELD or left(farm, BOX) != 1:
			return "Cash for the fare should be enough without a voucher."
		farm.credits = Shuttle.fare() - 1
		if left(farm, BOX) != 0:
			return "Asked with less than the fare."
		# Only the asked player's own Piloting makes the seat cheaper.
		farm.credits = 34
		farm.player_skill_xp["player_2"] = {"piloting": farm.xp_for_level(60)}
		if left(farm, BOX) != 0 or left(farm, BOX, "player_2") != 1:
			return "The ask must use the player's own fare."
		farm.credits = 33
		if left(farm, BOX, "player_2") != 0:
			return "Asked with less than the cheaper fare."
		farm.credits = Shuttle.fare()
		farm.shuttle_licensed = false
		if left(farm, BOX) != 0:
			return "Asked of someone with no licence."
		farm.hullabaloo_voucher = Hullabaloo.HELD
		if left(farm, BOX) != 0:
			return "A voucher is no licence."
		# Already there: the flight, the licence and the fare no longer matter, nor does the hour.
		farm.credits = 0
		farm.hullabaloo_voucher = ""
		farm.player_places[HOST] = [Shuttle.HULLABALOO, 0]
		_at_hour(17, 14.0)
		if left(farm, BOX) != 1:
			return "Sent away from Ta-Dah after one."
		farm.player_places.erase(HOST)
		if left(farm, BOX) != 0:
			return "Asked after the window with no one there."
		return "")


func test_a_held_new_ask_survives_a_reload_and_is_paid_once() -> String:
	return Ground.new()._with_farm(func(farm: Farm, _finds: Array[Dictionary]) -> String:
		var ask: Dictionary = quest(POCKETS)
		var alone: Array[String] = [HOST]
		morning(farm, POCKETS, 21)
		farm.lab_xp = farm.xp_for_level(3)
		var day: int = GameClock.get_day_index()
		_at_hour(day, 12.0)
		QuestEngine._update_dailies(farm, [ask] as Array[Dictionary], alone, true)
		var found: Array[Dictionary] = Forage.for_day(farm.world_seed, day).filter(func(f: Dictionary) -> bool: return not Forage.KINDS[f.kind].night and not farm.forage_covered(f.at))
		_stand(farm, HOST, found[0].at)
		if farm.take_forage(found[0].id, day, HOST) != "":
			return "Could not pick up the first one."
		QuestEngine._update_dailies(farm, [ask] as Array[Dictionary], alone, true)
		var entry: Dictionary = farm.player_quest_state[HOST][POCKETS].duplicate(true)
		if QuestEngine.daily_done(farm, HOST) or entry.shown.is_empty():
			return "Expected a started ask."
		var saved: Dictionary = str_to_var(var_to_str(farm.farm_to_dict()))
		farm.player_quest_state.clear()
		var problem: String = farm.farm_from_dict(saved)
		if problem != "":
			return problem
		farm.update_quests_on_load()
		if QuestEngine.daily_ask(farm, HOST) != ask or farm.player_quest_state[HOST][POCKETS] != entry:
			return "The reload lost the half-done ask."
		var before: int = farm.credits
		for i: int in range(1, 3):
			_stand(farm, HOST, found[i].at)
			farm.take_forage(found[i].id, day, HOST)
		for i: int in 2:
			QuestEngine._update_dailies(farm, [ask] as Array[Dictionary], alone, true)
			if not QuestEngine.daily_done(farm, HOST) or farm.credits != before + ask.rewards.credits or farm.held_xp_certificates(HOST).size() != 1:
				return "Wrong payment on look %d after the reload." % (i + 1)
		var paid: int = farm.credits
		_at_hour(day + 1, 7.0)
		QuestEngine._update_dailies(farm, [ask] as Array[Dictionary], alone, true)
		var next: Dictionary = farm.player_quest_state.get(HOST, {}).get(POCKETS, {})
		if next.is_empty() or int(next.accepted) != day + 1 or int(next.done) >= 0 or farm.credits != paid:
			return "The next morning did not roll the ask over without pay."
		return "")
