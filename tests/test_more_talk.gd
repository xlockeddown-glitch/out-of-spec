extends RefCounted
## A visitor can come every day without getting yesterday's greeting.

const Offers := preload("res://tests/test_load_offers.gd")
const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Words := preload("res://tests/test_character_words.gd")
const Sizes := preload("res://tests/test_text_size.gd")
const SyncTest := preload("res://tests/test_farm_sync.gd")
const Tower := preload("res://scripts/quest/footnote_quests.gd")
const Opening := preload("res://tests/test_pucker_opening.gd")
const GUEST: String = "player_2"
const MINIMUM: Dictionary[String, Vector2i] = {
	"pru": Vector2i(8, 6), "odile": Vector2i(9, 7), "otto": Vector2i(9, 7), "fizz": Vector2i(10, 7),
}


func test_every_mood_and_bond_over_many_days() -> String:
	for npc: String in NpcMoods.IDS:
		var character: Dictionary = NpcMoods.definition(npc)
		for mood: String in character.moods:
			var words: Dictionary = character.moods[mood]
			for friend: bool in [false, true]:
				var pool: Array = words.friend_lines + words.lines if friend else words.lines
				for world: int in [0, 121, 2147483647]:
					var seen: Array[String] = []
					var last: String = ""
					for day: int in 420:
						var line: String = NpcMoods.daily_line(world, day, npc, mood, words.lines, words.friend_lines if friend else [])
						if line not in pool or line in seen or (pool.size() > 1 and line == last):
							return "%s/%s friend=%s world %d day %d repeated or foreign line: %s" % [npc, mood, friend, world, day, line]
						if line != NpcMoods.daily_line(world, day, npc, mood, words.lines, words.friend_lines if friend else []):
							return "%s changed its mind on day %d" % [npc, day]
						last = line
						seen.append(line)
						if seen.size() == pool.size():
							seen.clear()
	return ""


func test_single_and_empty_lists() -> String:
	for day: int in 420:
		if NpcMoods.daily_line(7, day, "one", "calm", ["Hello"]) != "Hello":
			return "Lost the only greeting."
		if NpcMoods.daily_line(7, day, "none", "calm", []) != "":
			return "An empty pool should be silent."
	return ""


func test_an_unknown_quest_or_stage_is_never_reached() -> String:
	return await State.new()._with_state(func() -> String:
		GameState.side_state.clear()
		GameState.quest_state.clear()
		for entry: Dictionary in [{"quest": "no_such_quest", "stage": "known"}, {"quest": GoatPrint.ID, "stage": "no_such_stage"}]:
			if NpcMoods._reached(GameState, entry, GameState.local_player_id):
				return "%s counted as reached." % [entry]
		return "")


func test_finished_words_and_coverage() -> String:
	var words := Words.new()
	var spoken: Dictionary[String, String] = words._spoken(words._lines())
	var said: Dictionary[String, String] = {}
	for path: String in spoken:
		var text: String = spoken[path].strip_edges()
		if PlayerText.TAG in text or text.to_lower() in said:
			return "%s is unfinished or repeated at %s: %s" % [path, said.get(text.to_lower(), ""), text]
		said[text.to_lower()] = path
	var required: Dictionary[String, Array] = {
		"otto": [Tower.ID, GoatPrint.ID], "fizz": [Tower.ID, GoatPrint.ID],
		"pru": [KnobCase.QUEST_ID, GoatPrint.ID], "bunting": [Tower.ID],
		"tibby": [YardQuests.ID, TrayQuest.ID],
		"odile": ["pucker_up", "ten_times_sourer", "the_stone_that_quit", "how_much_lake",
			"one_drop_at_a_time", "fan_nine", "opening_day"],
	}
	for npc: String in required:
		var character: Dictionary = NpcMoods.definition(npc)
		if character.choices[0].id != "ask_day" or not str(character.choices[1].id).begins_with("ask_about_"):
			return "First choices changed for " + npc
		for entry: Dictionary in character.get("after", []):
			required[npc].erase(entry.quest)
			if entry.lines.size() not in [2, 3]:
				return "%s needs two or three lines about %s" % [npc, entry.quest]
			for line: String in entry.lines:
				if line.length() > 110 or not str(said.get(line.to_lower(), "")).begins_with(npc + "/after/"):
					return "Long or unchecked remark: " + line
		if not required[npc].is_empty():
			return "%s forgot %s" % [npc, required[npc]]
		if npc in MINIMUM:
			var count := Vector2i.ZERO
			for mood: Dictionary in character.moods.values():
				if mood.lines.size() < 3 or mood.friend_lines.size() < 3:
					return "%s has too little to say when %s" % [npc, mood.label]
				count += Vector2i(mood.lines.size(), mood.friend_lines.size())
			if count.x < MINIMUM[npc].x or count.y < MINIMUM[npc].y:
				return "%s only has %s lines" % [npc, count]
	return ""


func test_bad_after_entries_name_the_problem() -> String:
	var good: Dictionary = {"quest": YardQuests.ID, "lines": ["Clouds."]}
	var cases: Array[Array] = [
		[null, "list"], [{}, "list"], [["cloud"], "object"], [[{}], "quest"],
		[[{"quest": YardQuests.ID}], "lines"], [[good.merged({"typo": true})], "typo"],
		[[good.merged({"quest": "no_such_quest"}, true)], "unknown quest"],
		[[good.merged({"quest": 9}, true)], "quest"],
		[[good.merged({"quest": "opening_day", "stage": "asked"}, true)], "stage"],
		[[good.merged({"stage": "braked"})], "stage"], [[good.merged({"stage": ""})], "stage"],
		[[good.merged({"stage": 2})], "stage"],
	]
	for bad: Variant in [[], "", ["ok", "  "], [false]]:
		cases.append([[good.merged({"lines": bad}, true)], "line"])
	var person: Dictionary = NpcMoods.definition("tibby").duplicate(true)
	for pair: Array in cases:
		person.after = pair[0]
		var issue: String = NpcMoods.problem(person)
		if not issue.begins_with("after") or pair[1] not in issue:
			return "Expected an after error about %s for %s, got '%s'" % [pair[1], pair[0], issue]
	person.after = [good, good.merged({"stage": "baked"})]
	return NpcMoods.problem(person)


func test_after_rotation_and_stage_boundaries() -> String:
	var farm: Node = Offers.new()._farm()
	var issue: String = _after_rotation(farm)
	farm.free()
	return issue


func _after_rotation(farm: Node) -> String:
	for npc: String in NpcMoods.IDS:
		var pool: Array = []
		farm.quest_state.clear()
		farm.side_state = SideCase.clean()
		for entry: Dictionary in NpcMoods.definition(npc).get("after", []):
			farm.quest_state[entry.quest] = {"accepted": 1, "done": -1}
			pool.append_array(entry.lines)
		if pool.is_empty():
			continue
		for day: int in 6:
			if NpcMoods.after_line(farm, npc, GUEST, day) != "":
				return npc + " spoke about a quest at offer."
		for entry: Dictionary in NpcMoods.definition(npc).after:
			if entry.has("stage"):
				var eligible: bool = false
				for stage: String in SideCase.rules(entry.quest).stages():
					farm.side_state[entry.quest].stage = stage
					eligible = eligible or stage == entry.stage
					var count: int = 0
					for day: int in 6:
						if NpcMoods.after_line(farm, npc, GUEST, day) in entry.lines:
							count += 1
					if count != (4 if eligible else 0):
						return "%s spoke too soon or too late at %s" % [npc, stage]
				farm.side_state[entry.quest].stage = ""
		for id: String in farm.quest_state:
			farm.quest_state[id].done = 0
		for world: int in [1, 222, 3456]:
			farm.world_seed = world
			var seen: Array[String] = []
			var last: String = ""
			var total: int = 0
			for day: int in 420:
				var line: String = NpcMoods.after_line(farm, npc, GUEST, day)
				if line == "":
					continue
				if line not in pool or line == last or line in seen:
					return "%s repeated or invented a remark on day %d: %s" % [npc, day, line]
				seen.append(line)
				last = line
				total += 1
				if seen.size() == pool.size():
					seen.clear()
			if total != 280 or total < pool.size():
				return "%s gave %d remarks in 420 days." % [npc, total]
	return ""


func _greeting(farm: Node, npc: String, who: String, day: int) -> String:
	var character: Dictionary = NpcMoods.definition(npc)
	var mood: String = NpcMoods.view(farm, npc).mood
	var words: Dictionary = character.moods[mood]
	var friendly: bool = NpcMoods.bond(farm, npc, who).friendship >= character.friend_at
	return NpcMoods.daily_line(farm.world_seed, day, npc, mood, words.lines, words.friend_lines if friendly else [])


func test_guest_joins_before_the_cloud_and_receives_the_result() -> String:
	return SyncTest.new()._as_guest(_check_copies)


func _check_copies(host: Node, guest: Node, _snapshot: PackedByteArray) -> String:
	FarmCommands.guest = false
	guest.local_player_id = GUEST
	Offers._before_cloud(host)
	host.side_quests()
	if not host.quest_state.has(YardQuests.ID) or QuestEngine.is_done(host, YardQuests.ID):
		return "Expected a real cloud offer."
	for npc: String in NpcMoods.IDS:
		NpcMoods.bond(host, npc, GUEST, true).friendship = 20
	var packet: PackedByteArray = FarmSync.capture(host)
	FarmCommands.guest = true
	var issue: String = FarmSync.join(packet, guest)
	if issue != "":
		return issue
	for day: int in 6:
		if NpcMoods.after_line(guest, "tibby", GUEST, day) != "":
			return "A guest heard about the cloud at offer."
	FarmCommands.guest = false
	Offers._before_tray(host)
	packet = FarmSync.capture(host)
	var copy: Node = Offers.new()._farm()
	issue = copy.farm_from_dict(Offers.new()._saved(host))
	FarmCommands.guest = true
	issue += FarmSync.update(packet, guest)
	if issue == "":
		issue = _compare(host, guest, copy)
	copy.free()
	return issue


func _compare(host: Node, guest: Node, copy: Node) -> String:
	var heard: int = 0
	for day: int in 420:
		var line: String = NpcMoods.after_line(host, "tibby", host.local_player_id, day)
		if line != NpcMoods.after_line(guest, "tibby", GUEST, day) or line != NpcMoods.after_line(copy, "tibby", GUEST, day):
			return "Lost Tibby's remark in sync or on load on day %d." % day
		if line != "":
			heard += 1
		for npc: String in NpcMoods.IDS:
			for who: String in [host.local_player_id, GUEST]:
				var greeting: String = _greeting(host, npc, who, day)
				if greeting != _greeting(guest, npc, who, day) or greeting != _greeting(copy, npc, who, day):
					return "%s changed greetings for %s on day %d." % [npc, who, day]
	return "" if heard == 280 else "Tibby spoke about the cloud on %d days." % heard


func test_real_page_with_long_greeting_and_remark_at_each_size() -> String:
	return await State.new()._with_state(_page_sizes)


func _page_sizes() -> String:
	var sizes := Sizes.new()
	for size: float in GameSettings.TEXT_SIZES:
		var issue: String = await sizes._at(size, _page)
		if issue != "":
			return "At text size %s: %s" % [size, issue]
	return ""


func _longest(lines: Array) -> String:
	var longest: String = ""
	for line: String in lines:
		if line.length() > longest.length():
			longest = line
	return longest


func _page() -> String:
	var who: String = GameState.local_player_id
	var tree := Engine.get_main_loop() as SceneTree
	GameState.quest_state.clear()
	Offers._before_goat(GameState)
	GameState.npc_moods.clear()
	GameState.npc_bonds.clear()
	GameState.station_gifts.clear()
	var fizz: Dictionary = NpcMoods.definition("fizz")
	NpcMoods.bond(GameState, "fizz", who, true).friendship = int(fizz.friend_at)
	var sunny: Dictionary = fizz.moods.sunny
	var pool: Array = sunny.friend_lines + sunny.lines
	var greeting: String = _longest(pool)
	var remark: String = _longest(fizz.after[0].lines)
	var day: int = 1
	while day < 420 and (_greeting(GameState, "fizz", who, day) != greeting or NpcMoods.after_line(GameState, "fizz", who, day) != remark):
		day += 1
	if day == 420:
		return "The longest greeting and tower remark never met."
	GameClock.elapsed_days = day - 0.5
	GameState._talked_on[who] = {"fizz": day}
	GameState.shuttle_trips[who] = {"moon": Shuttle.HULLABALOO, "ends_at": GameClock.elapsed_days + 0.25}
	GameState.player_places[who] = [Shuttle.HULLABALOO, 0]
	if not ConversationUI.open_for(tree.root, "fizz"):
		return "Could not talk to Fizz."
	var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	var issue: String = await _inspect_page(screen, greeting, remark, pool)
	screen.close()
	await tree.process_frame
	return issue


func _labels(screen: ConversationUI) -> Array[String]:
	var labels: Array[String] = []
	for row: Node in screen._rows.get_children():
		if row is Label:
			labels.append((row as Label).text)
	return labels


func _inspect_page(screen: ConversationUI, greeting: String, remark: String, pool: Array) -> String:
	var sizes := Sizes.new()
	await sizes._frames()
	var outside: String = sizes._outside(screen)
	if outside != "":
		return outside
	var labels: Array[String] = _labels(screen)
	var index: int = labels.find(PlayerText.glue(greeting))
	if index < 0 or labels.count(PlayerText.glue(remark)) != 1 or labels.find(PlayerText.glue(remark)) != index + 1:
		return "Expected both lines in order, got %s." % [labels]
	var scroll := screen._rows.get_parent() as ScrollContainer
	for row: Node in screen._rows.get_children():
		if row is Label:
			var label := row as Label
			if label.size.x > scroll.size.x or label.size.y < label.get_minimum_size().y:
				return "Clipped: " + label.text
			if label.text in [PlayerText.glue(greeting), PlayerText.glue(remark)] and not scroll.get_global_rect().grow(1).encloses(label.get_global_rect()):
				return "Off the page: " + label.text
	FarmCommands.guest = true
	screen._refresh()
	var guest_labels: Array[String] = _labels(screen)
	FarmCommands.guest = false
	if guest_labels != labels:
		return "A guest saw a different page at the same bond."
	GameState.quest_state[Tower.ID].done = -1
	screen._refresh()
	if PlayerText.glue(remark) in _labels(screen):
		return "Fizz jumped ahead of the tower sign."
	GameState.quest_state[Tower.ID].done = 2
	var state: Dictionary = GameState.hullabaloo_state
	state.stage = "sampled"
	var issue: String = _story_only(screen, remark, HullabalooCase.talk_line(state, "fizz"))
	state.stage = "shelved"
	state.loud.stage = "lent"
	issue += _story_only(screen, remark, LoudCase.talk_line(state, "fizz"))
	state.loud.stage = "shrunk"
	state.knob.edition = "plain"
	GameState.quest_state[KnobCase.QUEST_ID].done = -1
	issue += _story_only(screen, remark, KnobCase.talk_line(state, "fizz"))
	GameState.quest_state[KnobCase.QUEST_ID].done = 1
	state.knob.edition = "festival"
	if issue != "":
		return issue
	screen._refresh()
	if PlayerText.glue(remark) not in _labels(screen):
		return "A past story kept the remark off the page."
	state.knob.edition = "plain"
	screen._refresh()
	await sizes._frames()
	var settled: String = KnobCase.talk_line(state, "fizz")
	issue = _readable(screen, scroll, [greeting, settled, remark])
	state.knob.edition = "festival"
	if issue != "":
		return issue
	for i: int in pool.size():
		screen._refresh()
		var expected: String = _greeting(GameState, "fizz", GameState.local_player_id, GameClock.get_day_index())
		if PlayerText.glue(expected) not in _labels(screen):
			return "A friend missed " + expected
		GameClock.elapsed_days += 1.0
	return ""


## The lines follow each other in this order, none is cut off, and the page scrolls to each of them.
func _readable(screen: ConversationUI, scroll: ScrollContainer, lines: Array) -> String:
	var texts: Array[String] = _labels(screen)
	var before: int = -1
	for line: String in lines:
		var at: int = texts.find(PlayerText.glue(line))
		if line == "" or at <= before:
			return "Expected %s in order, got %s." % [lines, texts]
		before = at
		for row: Node in screen._rows.get_children():
			if row is Label and (row as Label).text == texts[at]:
				var label := row as Label
				scroll.ensure_control_visible(label)
				if label.size.x > scroll.size.x or label.size.y < label.get_minimum_size().y:
					return "Clipped: " + label.text
				if not scroll.get_global_rect().grow(1).encloses(label.get_global_rect()):
					return "Out of reach: " + label.text
	scroll.scroll_vertical = 0
	return ""


func _story_only(screen: ConversationUI, remark: String, story: String) -> String:
	screen._refresh()
	var labels: Array[String] = _labels(screen)
	if PlayerText.glue(remark) in labels or story == "" or PlayerText.glue(story) not in labels:
		return "A remark crowded or replaced the story: " + story
	return ""


## At the top there are still a port to read and tea to drink: the elevator's story ends with the tea.
func test_the_elevator_story_ends_with_the_tea() -> String:
	return await State.new()._with_state(_top_and_tea)


func _top_and_tea() -> String:
	var who: String = GameState.local_player_id
	var tree := Engine.get_main_loop() as SceneTree
	var walkers: Dictionary = CoopWalkers.in_area.duplicate(true)
	GameState.elevator_state = ElevatorCase.clean()
	GameState.elevator_state.stage = ElevatorCase.TOP
	GameState.elevator_state.stops = ElevatorCase.STOPS.duplicate()
	var issue: String = ""
	for id: String in ["merritt", "aurelia"]:
		var place: Dictionary = ElevatorTalk.place_of(GameState.elevator_state, id)
		var spot: Vector3 = ElevatorTalk.talk_spot(place)
		CoopWalkers.in_area[who] = {"area": place["area"], "pose": [spot.x, spot.y, spot.z, 0.0, 0.0]}
		for tea: int in [0, 5]:
			GameState.elevator_state.tea_day = tea
			if not ConversationUI.open_for(tree.root, id):
				issue += "Could not talk to %s. " % id
				continue
			var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			if PlayerText.glue(ElevatorTalk.now_line(GameState.elevator_state, id)) not in _labels(screen):
				issue += "%s's story line is missing. " % id
			if screen._has_story != (tea == 0):
				issue += "%s's story is wrongly %s with tea day %d. " % [id, "under way" if screen._has_story else "over", tea]
			screen.close()
			screen.free()
	CoopWalkers.in_area.assign(walkers)
	return issue


## Some people have a line about a story for ever after it. Their remarks must still be heard next to it.
func test_remarks_are_heard_after_every_story() -> String:
	return await State.new()._with_state(_town_after)


func _town_after() -> String:
	var who: String = GameState.local_player_id
	GameState.quest_state.clear()
	Offers._before_goat(GameState)
	GameState.quest_state[GoatPrint.ID] = {"accepted": 1, "done": 2}
	GameState.hullabaloo_state.stage = "shelved"
	GameState.hullabaloo_state.knob.edition = "plain"
	GameState.station_gifts.clear()
	var state: Dictionary = GameState.hullabaloo_state
	for hour: float in [12.0, 17.5]:  # The Honest Hour, from 17:00 to 18:00, has lines of its own.
		if KnobCase.honest(state, GameClock.elapsed_at_hour(1, hour)) != (hour == 17.5):
			return "Expected the Honest Hour at 17:30 only."
		for npc: String in ["fizz", "otto", "pru", "bunting"]:
			var issue: String = _heard(npc, hour, 4, func(day: int) -> void:
				GameState.shuttle_trips[who] = {"moon": Shuttle.HULLABALOO, "ends_at": day + 0.75}
				GameState.player_places[who] = [Shuttle.HULLABALOO, 0],
				func() -> Array: return [HullabalooCase.talk_line(state, npc), KnobCase.talk_line(state, npc)])
			if issue != "":
				return "At %s: %s" % [hour, issue]
	return ""


func test_odile_remarks_between_jobs_but_not_during_one() -> String:
	return Opening.new()._with_lake(func(lake: PuckerLake) -> String:
		lake.remove_from_group(PuckerLake.GROUP)  # Its opening scene answers the first talk instead of the page.
		var opening := Opening.new()
		for quest: String in ["pucker_up", "ten_times_sourer", "the_stone_that_quit", "how_much_lake", "one_drop_at_a_time", "fan_nine", "opening_day"]:
			GameState.quest_state[quest] = {"accepted": 0, "done": 0}
		for mark: String in ["q1", "q4", "q7"]:
			opening._mark(mark)
			if PuckerCase.job_line(GameState) != "" or PuckerCase.now_line(GameState) == "":
				return "Expected a line about the lake at " + mark
			var issue: String = _heard("odile", 18.0, 4, func(_day: int) -> void: pass, func() -> Array: return [PuckerCase.now_line(GameState)])
			if issue != "":
				return mark + ": " + issue
		for mark: String in ["log", "jars", "stocked"]:
			opening._mark(mark)
			if PuckerCase.job_line(GameState) == "":
				return "Expected a job at " + mark
			var issue: String = _heard("odile", 18.0, 0, func(_day: int) -> void: pass, func() -> Array: return [PuckerCase.now_line(GameState)])
			if issue != "":
				return "During the job at %s: %s" % [mark, issue]
		return "")


## "" when a remark is on the real page on `days` of six days, and what `stories` returns is there every day.
func _heard(npc: String, hour: float, days: int, put: Callable, stories: Callable) -> String:
	var who: String = GameState.local_player_id
	var tree := Engine.get_main_loop() as SceneTree
	var start: float = GameClock.elapsed_days
	var count: int = 0
	var issue: String = ""
	for i: int in 6:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(floori(start) + i + 1, hour)
		var day: int = GameClock.get_day_index()
		put.call(day)
		GameState._talked_on[who] = {npc: day}
		var remark: String = NpcMoods.after_line(GameState, npc, who, day)
		if not ConversationUI.open_for(tree.root, npc):
			issue = "Could not talk to " + npc
			break
		var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		var labels: Array[String] = _labels(screen)
		if remark != "" and PlayerText.glue(remark) in labels:
			count += 1
		for story: String in stories.call():
			if story != "" and PlayerText.glue(story) not in labels:
				issue = "%s's page lost the story line: %s" % [npc, story]
		screen.close()
		screen.free()
	GameClock.elapsed_days = start
	return issue if issue != "" or count == days else "%s's remarks were heard on %d days of 6, not %d." % [npc, count, days]
