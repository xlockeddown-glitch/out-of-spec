extends RefCounted
## Slice 1080: small talk for the people who had the least of it. One line a day from
## data/everyday_talk.json and the person's own page: no repeat for days, no story too soon, and the
## same words for the host, a guest and an old save.

const Offers := preload("res://tests/test_load_offers.gd")
const SyncTest := preload("res://tests/test_farm_sync.gd")
const Sizes := preload("res://tests/test_text_size.gd")
const BridgeScreen := preload("res://tests/test_bridge_ui.gd")
const GUEST: String = "player_2"
## A line said today is not heard again for at least this many days after it.
const QUIET_DAYS: int = 3
const LEAST: int = 6
const LONGEST: int = 160
const SEASONS: Array[String] = ["spring", "summer", "autumn", "winter"]
## How each speaker's lines start. Odalys's are in quotation marks, as on her own page.
const STARTS: Dictionary[String, String] = {
	"tamsin": "TAMSIN: ", "ferro": "FERRO: ", "posy": "POSY: ", "dov": "DOV: ",
	"quade_stay": "QUADE, BY RADIO: ", "quade_down": "QUADE: ",
	"philippa": "PHILIPPA: ", "bertram": "BERTRAM: (whispering) ",
	"hush_one": "A small card slides out: ", "hush_two": "HUSH: ",
	"aggie": "AGGIE: ", "wendell": "WENDELL: ", "juniper": "JUNIPER: ", "odalys": "“",
}


func _raw(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))


## The lines each person's own page has, one list for each way their story can end.
func _own(id: String) -> Array[Array]:
	var out: Array[Array] = []
	if id in GroundfallCase.PEOPLE:
		out = [_raw("groundfall").daily[id], _raw("vote").daily.stay[id], _raw("vote").daily.down[id]]
	elif id.begins_with("quade_"):
		out = [_raw("vote").daily[id.trim_prefix("quade_")].quade]
	elif id in QuietCase.PEOPLE:
		out = [_raw("beds").daily[id + "_one"], _raw("beds").daily[id + "_two"]]
	elif id.begins_with("hush_"):
		out = [_raw("beds").daily[id]]
	elif id in SticksCase.PEOPLE:
		for choice: String in BridgeCase.CHOICES:
			out.append(_raw("bridge").after[choice].filter(func(line: String) -> bool: return line.begins_with(STARTS[id])))
	else:
		out = [TransferCase.lines("talk")]
	return out


## The quests the lines of `id` wait for, all done or none of them.
func _quests(farm: Node, id: String, done: bool) -> void:
	farm.quest_state.clear()
	farm.side_state = SideCase.clean()
	for entry: Dictionary in DataManager.get_value(NpcMoods.EVERYDAY, id, []):
		if entry.has("quest"):
			farm.quest_state[entry.quest] = {"accepted": 1, "done": 3 if done else -1}


func test_the_words_are_whole_and_nobody_repeats_another() -> String:
	var table: Dictionary = _raw("everyday_talk")
	table.erase("_note")
	if table.keys().size() != STARTS.size() or not table.has_all(STARTS.keys()):
		return "These people have small talk: %s" % [table.keys()]
	var said: Dictionary[String, String] = {}
	for id: String in STARTS:
		for own: Array in _own(id):
			if own.is_empty():
				return id + " lost the lines of their own page."
			for line: String in own:
				said[line.to_lower()] = id
	for id: String in table:
		var count: int = 0
		for entry: Dictionary in table[id]:
			var why: String = _entry_problem(entry)
			if why != "":
				return "%s: %s in %s" % [id, why, entry]
			for line: String in entry.lines:
				count += 1
				if not line.begins_with(STARTS[id]) or (id == "odalys" and not line.ends_with("”")):
					return "%s doesn't start or end like that: %s" % [id, line]
				if line.length() > LONGEST or line != line.strip_edges() or PlayerText.TAG in line:
					return "Too long or not finished: " + line
				for mark: String in ["'", "\"", "*", "{", "%", "—"]:
					if mark in line:
						return "'%s' doesn't belong in: %s" % [mark, line]
				if said.has(line.to_lower()):
					return "%s already says: %s" % [said[line.to_lower()], line]
				said[line.to_lower()] = id
		if count < LEAST:
			return "%s has only %d new lines." % [id, count]
	return ""


func _entry_problem(entry: Dictionary) -> String:
	for key: String in entry:
		if key not in ["lines", "season", "quest", "stage"]:
			return "unknown field " + key
	if not entry.get("lines") is Array or entry.lines.is_empty():
		return "no lines"
	if entry.has("season") and entry.season not in SEASONS:
		return "no such season"
	if entry.has("quest") and not NpcMoods._known_quest(entry.quest):
		return "no such quest"
	if entry.has("stage") and (not entry.has("quest") or SideCase.rules(entry.quest) == null or entry.stage not in SideCase.rules(entry.quest).stages()):
		return "no such stage"
	return ""


## Many farms, a year and more, with the quests done from the start, never, or on any day of the round.
func test_no_line_comes_back_within_days_or_too_soon() -> String:
	var farm: Node = Offers.new()._farm()
	var why: String = ""
	for id: String in STARTS:
		for own: Array in _own(id):
			for world: int in range(0, 60):
				farm.world_seed = world * 7919 + 1
				if why == "":
					why = _year(farm, id, own, world)
	farm.free()
	return why


func _year(farm: Node, id: String, own: Array, world: int) -> String:
	var waits: Dictionary[String, Dictionary] = {}
	var all: Array = own.duplicate()
	for entry: Dictionary in DataManager.get_value(NpcMoods.EVERYDAY, id, []):
		for line: String in entry.lines:
			waits[line] = entry
			all.append(line)
	# 0: from the start. 400: never. Else that day.
	var done_on: int = [0, 400, 5 + world % 40][world % 3]
	_quests(farm, id, done_on == 0)
	var last_heard: Dictionary[String, int] = {}
	for day: int in 400:
		if day == done_on:
			_quests(farm, id, true)
		var line: String = NpcMoods.everyday_line(farm, id, day, own)
		if line not in all:
			return "%s says something of nobody's on day %d: '%s'" % [id, day, line]
		if day - last_heard.get(line, -100) <= QUIET_DAYS:
			return "%s, farm %d: day %d has the line of day %d again: %s" % [id, farm.world_seed, day, last_heard[line], line]
		last_heard[line] = day
		var entry: Dictionary = waits.get(line, {})
		if entry.has("quest") and day < done_on:
			return "%s gives %s away on day %d: %s" % [id, entry.quest, day, line]
		if entry.has("season") and entry.season != str(Weather.season_for_day(day)):
			return "%s has the wrong season on day %d: %s" % [id, day, line]
	for line: String in all:
		if not last_heard.has(line) and not (waits.get(line, {}).has("quest") and done_on == 400):
			return "%s never says in 400 days: %s" % [id, line]
	return ""


func test_a_finished_quest_moves_nothing_else() -> String:
	var farm: Node = Offers.new()._farm()
	var why: String = ""
	for id: String in STARTS:
		var own: Array = _own(id)[0]
		var gated: Array = []
		for entry: Dictionary in DataManager.get_value(NpcMoods.EVERYDAY, id, []):
			if entry.has("quest"):
				gated.append_array(entry.lines)
		for day: int in 60:
			_quests(farm, id, false)
			var before: String = NpcMoods.everyday_line(farm, id, day, own)
			_quests(farm, id, true)
			var after: String = NpcMoods.everyday_line(farm, id, day, own)
			if after != before and after not in gated:
				why = "%s changed from '%s' to '%s'." % [id, before, after]
	farm.free()
	return why


func test_a_person_with_one_line_or_none() -> String:
	var farm: Node = Offers.new()._farm()
	var why: String = "" if NpcMoods.everyday_line(farm, "nobody", 3, []) == "" else "A stranger talks."
	for day: int in 9:
		if NpcMoods.everyday_line(farm, "nobody", day, ["Hello."]) != "Hello.":
			why = "The only line got lost."
	farm.free()
	return why


func test_two_farms_do_not_hear_the_same_round() -> String:
	var farm: Node = Offers.new()._farm()
	var rounds: Dictionary[String, bool] = {}
	for world: int in 10:
		farm.world_seed = world
		var heard: PackedStringArray = []
		for day: int in 10:
			heard.append(NpcMoods.everyday_line(farm, "posy", day, _own("posy")[0]))
		rounds["\n".join(heard)] = true
	farm.free()
	return "" if rounds.size() == 10 else "Only %d rounds on ten farms." % rounds.size()


## The pages themselves use it: the same line for the host, a guest and a save from before this slice,
## which has nothing about small talk in it.
func test_host_guest_and_an_old_save_hear_the_same() -> String:
	return SyncTest.new()._as_guest(_copies)


func _copies(host: Node, guest: Node, _snapshot: PackedByteArray) -> String:
	FarmCommands.guest = false
	guest.local_player_id = GUEST
	host.sticks_state = BridgeScreen.new()._at_stage("chosen", "bar")
	host.sticks_state.bridge.merge({"day": 1, "signed": 2}, true)
	for id: String in STARTS:
		for entry: Dictionary in DataManager.get_value(NpcMoods.EVERYDAY, id, []):
			if entry.has("quest"):
				host.quest_state[entry.quest] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": 3}
	var saved: Dictionary = Offers.new()._saved(host)
	for key: String in saved:
		if "everyday" in key:
			return "Small talk should need nothing in the save, not '%s'." % key
	var copy: Node = Offers.new()._farm()
	var why: String = copy.farm_from_dict(saved)
	var packet: PackedByteArray = FarmSync.capture(host)
	FarmCommands.guest = true
	why += FarmSync.join(packet, guest)
	for day: int in 60:
		for other: Node in [guest, copy]:
			if why == "" and (BridgeCase.after_line(host, day) != BridgeCase.after_line(other, day) or BridgeCase.after_line(host, day) == ""):
				why = "The bridge says two things on day %d." % day
			for id: String in STARTS:
				var own: Array = _own(id)[0]
				if why == "" and NpcMoods.everyday_line(host, id, day, own) != NpcMoods.everyday_line(other, id, day, own):
					why = "%s says two things on day %d." % [id, day]
	copy.free()
	return why


## All three at the bridge have a line each day, and the longest day fits at every text size.
func test_the_bridge_page_holds_three_lines() -> String:
	var sizes := Sizes.new()
	for size: float in GameSettings.TEXT_SIZES:
		var why: String = await sizes._at(size, func() -> String:
			return await BridgeScreen.new()._on_the_farm(_longest_day))
		if why != "":
			return "At text size %s: %s" % [size, why]
	return ""


func _longest_day(world: Object, farm: Node) -> String:
	var pages := BridgeScreen.new()
	pages._show_stage("chosen", "bar")
	GameState.sticks_state.bridge.merge({"signed": 2}, true)
	GameState.sticks_changed.emit()
	var longest: int = 0
	var text: String = ""
	for day: int in range(8, 120):
		var said: String = BridgeCase.talk(GameState, day)
		for who: String in ["AGGIE: ", "WENDELL: ", "JUNIPER: "]:
			if said.count(who) != 1:
				return "Day %d has no line from %s'%s'" % [day, who, said]
		if said.length() > text.length():
			text = said
			longest = day
	GameClock.elapsed_days = GameClock.elapsed_at_hour(longest, 9.0)
	var screen: BridgeUI = await pages._open(world, farm)
	if screen == null or screen._said.text != PlayerText.glue(text):
		return "The page should say the line of the day."
	var outside: String = Sizes.new()._outside(screen)
	return outside if outside != "" else pages._fits(screen, "the longest day", pages._live(screen))
