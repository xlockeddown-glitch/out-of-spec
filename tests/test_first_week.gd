extends RefCounted
## Slice 1270: the calmer first week (FirstWeek). One new quest a morning, one thank-you for what was done
## before, nothing lost, nothing asked twice and nothing held for good.

const Pace: GDScript = preload("res://tests/test_quest_pace.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"

var _pace: RefCounted = Pace.new()


func _table() -> Dictionary:
	return DataManager.get_value(QuestEngine.TABLE, QuestQueue.PACE, {})


## Every quest of the farm's and of the players' own: [whose or "", id, its entry].
func _all(farm: GameStateScript) -> Array[Array]:
	var out: Array[Array] = []
	for id: String in farm.quest_state:
		out.append(["", id, farm.quest_state[id]])
	for who: String in farm.player_quest_state:
		for id: String in farm.player_quest_state[who]:
			out.append([who, id, farm.player_quest_state[who][id]])
	return out


## What came this morning of the kind that waits its turn, and is still open.
func _came(farm: GameStateScript, whose: Array = ["", HOST]) -> Array[String]:
	var out: Array[String] = []
	for row: Array in _all(farm):
		if row[0] in whose and FirstWeek.is_held(DataManager.get_record(&"quests", row[1], "quests")) \
				and int(row[2].accepted) == GameClock.get_day_index() and int(row[2].done) < 0:
			out.append(row[1])
	return out


func _open_count(farm: GameStateScript) -> int:
	return _all(farm).filter(func(row: Array) -> bool: return int(row[2].done) < 0).size()


## A busy player: does every job the day it comes, and the lab goes up a level a day.
func _busy_day(farm: GameStateScript, asked: Dictionary) -> void:
	_pace._work(farm, asked)
	farm.lab_xp = maxi(farm.lab_xp, farm.xp_for_level(mini(GameClock.get_day_index() + 1, 7)))


func test_a_busy_first_week_brings_its_quests_in_turns() -> String:
	return _pace._farm(func(farm: GameStateScript) -> String:
		var asked: Dictionary = {}
		_busy_day(farm, asked)
		for day: int in range(2, 11):
			_pace._morning(farm)
			if day > 7:
				continue
			var came: Array[String] = _came(farm)
			if came.size() > 2 or (came.size() > 1 and _open_count(farm) > 5):
				return "Day %d brought %s with %d open." % [day, came, _open_count(farm)]
			var thanked: Array = _all(farm).filter(func(row: Array) -> bool: return int(row[2].accepted) == day and int(row[2].done) == day)
			if thanked.size() > 1:
				return "Day %d thanked for %d old jobs at once." % [day, thanked.size()]
			if _open_count(farm) > 7:
				return "Day %d has %d quests open." % [day, _open_count(farm)]
			_busy_day(farm, asked)
		return "")


func test_nothing_is_lost_offered_twice_or_held_for_good() -> String:
	return _pace._farm(func(farm: GameStateScript) -> String:
		var asked: Dictionary = {}
		var first: Dictionary = {}
		_busy_day(farm, asked)
		for day: int in range(2, 41):
			_pace._morning(farm)
			var now: Dictionary = {}
			for row: Array in _all(farm):
				if not QuestEngine.is_daily(DataManager.get_record(&"quests", row[1], "quests")):
					now[row[0] + "/" + row[1]] = int(row[2].accepted)
			for key: String in first:
				if now.get(key) != first[key]:
					return "%s came on day %s and on day %d says %s." % [key, first[key], day, now.get(key)]
			first = now
			_busy_day(farm, asked)
		if farm.action_count(FirstWeek.MARK, HOST) > 0:
			return "The farm is still catching up on day 40."
		var here: Array[String] = [HOST]
		for quest: Dictionary in QuestEngine.quests():
			var own: bool = quest.get("scope") == QuestEngine.SCOPE_PLAYER
			if FirstWeek.is_held(quest) and not QuestQueue.is_queued(quest) and not FirstWeek._state(farm, quest, HOST).has(quest.id) \
					and QuestEngine.is_offered(farm, quest, here, HOST if own else ""):
				return "%s could come and never did." % quest.id
		return "")


func test_the_word_about_the_audit_comes_in_time() -> String:
	return _pace._farm(func(farm: GameStateScript) -> String:
		for id: String in ["beacon_run", "to_the_click", "a_clean_line", "gossamer_link"]:
			farm.quest_state[id] = QuestEngine._accepted(farm, DataManager.get_record(&"quests", id, "quests"), [HOST] as Array[String])
		_pace._to_day(farm, 2)
		if farm.quest_state.has("warmly_dispatch"):
			return "The test needs a farm too full for it on day 2."
		_pace._to_day(farm, 3)
		for id: String in ["warmly_dispatch", "masa_audit_eve"]:
			if not farm.quest_state.has(id):
				return "%s did not come by day 3, and the audit is on day 5." % id
		return "")


func test_a_farm_saved_mid_week_goes_on_as_if_it_had_not_been() -> String:
	return _pace._farm(func(farm: GameStateScript) -> String:
		var asked: Dictionary = {}
		for day: int in range(2, 5):
			_busy_day(farm, asked)
			_pace._morning(farm)
		_busy_day(farm, asked)
		farm.cal_log.clear()  # The test's own rows are too short for a save.
		var loaded: GameStateScript = GameStateScript.new()
		loaded._set_up_farm(77)
		var problem: String = loaded.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		loaded.update_quests_on_load()
		if problem == "" and loaded.action_count(FirstWeek.MARK, HOST) != 4:
			problem = "The save forgot that the farm is in its first week."
		if problem == "" and loaded.quest_state.keys() != farm.quest_state.keys():
			problem = "The load brought %s." % [loaded.quest_state.keys().filter(func(id: String) -> bool: return not farm.quest_state.has(id))]
		for day: int in range(5, 15):
			if problem != "":
				break
			_pace._morning(farm)
			loaded._on_day_started(GameClock.get_day_index())
			for pair: Array in [[farm.quest_state, loaded.quest_state], [farm.player_quest_state, loaded.player_quest_state]]:
				if pair[0].keys() != pair[1].keys():
					problem = "On day %d the loaded farm has %s, the other %s." % [day, pair[1].keys(), pair[0].keys()]
			if problem == "" and _came(farm) != _came(loaded):
				problem = "Day %d brought %s, and after the load %s." % [day, _came(farm), _came(loaded)]
		loaded.free()
		return problem)


## What ten mornings bring to a farm from before this slice, day by day.
func _older(level: int) -> Variant:
	var days: Array = []
	var problem: String = _pace._farm(func(farm: GameStateScript) -> String:
		GameClock.elapsed_days = 20.0
		farm.action_counts.clear()
		farm.lab_xp = farm.xp_for_level(level)
		for _day: int in 10:
			_pace._morning(farm)
			days.append(_came(farm))
		return "The older farm got the first week's mark." if farm.action_count(FirstWeek.MARK, HOST) > 0 else "")
	return days if problem == "" else problem


func test_an_older_farm_is_paced_as_before() -> String:
	var pace: Dictionary = _table()
	for level: int in [3, 7]:
		var now: Variant = _older(level)
		var row: Dictionary = pace[FirstWeek.KEY]
		pace.erase(FirstWeek.KEY)
		var before: Variant = _older(level)
		pace[FirstWeek.KEY] = row
		if not now is Array or now != before:
			return "At lab level %d an older farm got %s, and before it got %s." % [level, now, before]
		if level == 7 and (now[0] as Array).size() < 3:
			return "The test needs a level that opens several quests at once: %s" % [now]
	return ""


func test_a_friend_has_the_same_calm_for_their_own_quests() -> String:
	return _pace._farm(func(farm: GameStateScript) -> String:
		# The host's farm is old and has caught up. The guest is new to it.
		GameClock.elapsed_days = 20.0
		farm.action_counts.clear()
		farm.lab_xp = farm.xp_for_level(7)
		for _day: int in 10:
			_pace._morning(farm)
		var both: Array[String] = [HOST, GUEST]
		FirstDays.note_joined(farm, GUEST)
		var got: Array[String] = []
		for day: int in 12:
			GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
			farm.update_quests(both)
			var came: Array[String] = _came(farm, [GUEST])
			if came.size() > 2 or (came.size() > 1 and day > 1):
				return "Day %d brought the guest %s." % [day, came]
			got.append_array(came)
		for id: String in ["brams_ore_run", "two_sunsets"]:
			if id not in got:
				return "%s never came to the guest: %s" % [id, got]
		if farm.action_count(FirstWeek.MARK, HOST) > 0 or farm.action_count(FirstWeek.MARK, GUEST) > 0:
			return "Someone is still held after twelve days."
		return "")


## Even a lab at level 56 in the first week only waits for its turn: with no more done than the first calibration,
## Masa's trap and the Larder's crate still come, and the crate can be sealed.
func test_the_trap_and_the_larder_only_wait_their_turn() -> String:
	return _pace._farm(func(farm: GameStateScript) -> String:
		farm.local_player_id = HOST
		_pace._morning(farm)
		farm.lab_xp = farm.xp_for_level(56)
		farm.quest_state["first_calibration"]["done"] = GameClock.get_day_index()  # Masa waits for it.
		farm.update_quests()
		if farm.larder_crate_open():
			return "The test needs the Larder to wait at first."
		for _day: int in 30:
			if farm.larder_crate_open() and farm.quest_state.has("masa_sticky_catch"):
				break
			_pace._morning(farm)
		if not farm.larder_crate_open() or not farm.quest_state.has("masa_sticky_catch"):
			return "By day %d one of them never came: %s" % [GameClock.get_day_index(), farm.quest_state.keys()]
		for _i: int in GameState.LARDER_COLONY_SIZE:
			farm._add_spool(GameState.LARDER_SPECIES, false)
		farm.hygrometer.error = 0.0
		if farm.is_in_service(GameState.THERMOMETER_ID):
			farm.get_sensor(GameState.THERMOMETER_ID).error = 0.0
		var why: String = farm.larder_crate(HOST)
		return "" if why == "" else "On day %d the crate doesn't seal: %s" % [GameClock.get_day_index(), why])


func test_wrong_numbers_are_refused() -> String:
	var good: Dictionary = _table()[FirstWeek.KEY]
	if FirstWeek.problem(good) != "":
		return "The file's own numbers are refused: " + FirstWeek.problem(good)
	for key: String in FirstWeek.NUMBERS + ([FirstWeek.IN_TIME] as Array[String]):
		var bad: Dictionary = good.duplicate(true)
		bad[key] = 0
		if FirstWeek.problem(bad) == "":
			return "%s may be 0." % key
	for id: String in good[FirstWeek.IN_TIME]:
		if DataManager.get_record(&"quests", id, "quests").is_empty():
			return "in_time names %s, which is no quest." % id
	return ""


func test_the_first_message_says_who_is_calling() -> String:
	return _pace._farm(func(farm: GameStateScript) -> String:
		var first: Array = Array(farm.phone_log).filter(func(line: String) -> bool: return line.begins_with("DAY 1  ["))
		if first.size() != 1 or "This is Dispatch" not in first[0]:
			return "Day 1 opened with %s." % [first]
		_pace._morning(farm)
		if not farm.phone_log.any(func(line: String) -> bool: return line.begins_with("DAY 2  [") and "This is Dispatch" not in line):
			return "The daily cards must start on day 2."
		return "")
