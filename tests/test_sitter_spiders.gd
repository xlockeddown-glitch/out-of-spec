extends RefCounted
## Dana feeds the animals that are due (slice 39): in the morning of her booked
## day each group not yet fed gets one feed from the shared bin, by feed_animals
## (the players' rule and cost). A fed group is left alone, a day she is not booked
## changes nothing, and the free booking is a held reward placed once. Real dawns
## (_on_day_started) prove the order. Every GameState is freed and the clock is put back.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const SITTER: String = "lab_sitter"


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.local_player_id = HOST
	gs.credits = 500
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	GameClock.elapsed_days = 2.0  # day 3
	gs.player_places[HOST] = [ZonePresence.DOME, 0]
	return gs


func _done(gs: GameStateScript) -> void:
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	gs.free()


func _fed(gs: GameStateScript) -> int:
	var count: int = 0
	for group_id: String in gs.animal_group_ids():
		if gs.animal_fed_today(group_id):
			count += 1
	return count


func test_dana_feeds_every_due_group_on_her_day_at_the_players_cost() -> String:
	var gs: GameStateScript = _state()
	var groups: int = gs.animal_group_ids().size()
	gs.feed_bin = { "reed_mulch": groups + 2 }
	gs.book_lab_sitter(4)
	var problems: Array[String] = []
	var lines: int = gs.phone_count
	gs._open_lab_sitter(4)
	if gs.phone_count != lines + 1:
		problems.append("Expected one new phone line, got %d." % (gs.phone_count - lines))
	if groups < 1 or _fed(gs) != groups:
		problems.append("%d of %d groups were fed." % [_fed(gs), groups])
	if gs.feed_bin_total() != 2:
		problems.append("Each group costs one feed: %d left of %d." % [gs.feed_bin_total(), groups + 2])
	if gs.phone_log.size() == 0 or not str(gs.phone_log[gs.phone_log.size() - 1]).contains(LabSitter.sitter_name()):
		problems.append("Her feeding was not said on the phone.")
	lines = gs.phone_count
	gs._open_lab_sitter(4)
	if gs.feed_bin_total() != 2 or gs.phone_count != lines:
		problems.append("A second round fed or spoke again.")
	_done(gs)
	return "\n".join(problems)


func test_she_skips_groups_already_fed_and_stops_when_the_bin_is_empty() -> String:
	var gs: GameStateScript = _state()
	var ids: Array[String] = gs.animal_group_ids()
	if ids.is_empty():
		_done(gs)
		return "There are no animal groups."
	gs.feed_bin = { "reed_mulch": ids.size() + 3 }
	var problems: Array[String] = []
	if gs.feed_animals(ids[0], HOST) != "":
		problems.append("The player's own feed was refused.")
	gs.book_lab_sitter(4)
	gs._open_lab_sitter(4)
	if gs.feed_bin_total() != 3:
		problems.append("The fed group was fed twice: %d left." % gs.feed_bin_total())
	var empty: GameStateScript = _state()
	empty.feed_bin = {}
	empty.book_lab_sitter(4)
	var empty_lines: int = empty.phone_count
	empty._open_lab_sitter(4)
	if _fed(empty) != 0 or empty.feed_bin_total() != 0:
		problems.append("With an empty bin she fed something.")
	if empty.phone_count != empty_lines + 1 or not str(empty.phone_log[empty.phone_log.size() - 1]).contains("could not feed"):
		problems.append("An empty bin must give exactly one could-not-feed line.")
	var short: GameStateScript = _state()
	short.feed_bin = { "reed_mulch": 1 }
	short.book_lab_sitter(4)
	var short_lines: int = short.phone_count
	short._open_lab_sitter(4)
	if _fed(short) != 1 or short.feed_bin_total() != 0:
		problems.append("One feed must feed exactly one group.")
	if ids.size() > 1 and short.phone_count != short_lines + 2:
		problems.append("A short bin says who was fed and who was not: %d lines." % (short.phone_count - short_lines))
	empty.free()
	short.free()
	_done(gs)
	return "\n".join(problems)


func test_she_feeds_nothing_on_days_she_is_not_booked() -> String:
	var gs: GameStateScript = _state()
	gs.feed_bin = { "reed_mulch": 9 }
	var problems: Array[String] = []
	gs._open_lab_sitter(4)
	if _fed(gs) != 0 or gs.feed_bin_total() != 9:
		problems.append("Unbooked, she fed.")
	gs.book_lab_sitter(4)
	gs._open_lab_sitter(3)
	gs._open_lab_sitter(5)
	if _fed(gs) != 0 or gs.feed_bin_total() != 9:
		problems.append("She fed on a day outside her booking.")
	gs._open_lab_sitter(4)
	for group_id: String in gs.animal_group_ids():
		gs.animal_groups[group_id]["fed_today"] = false
	gs.feed_bin = { "reed_mulch": 9 }
	if not LabSitter.is_booked(gs.lab_sitter):
		problems.append("Setup: she should still be booked before the close.")
	gs._close_lab_sitter(5)
	if LabSitter.is_booked(gs.lab_sitter):
		problems.append("The closing round did not run (she is still booked).")
	if _fed(gs) != 0 or gs.feed_bin_total() != 9:
		problems.append("The closing round fed a day she is not booked.")
	_done(gs)
	return "\n".join(problems)


func test_the_quest_reward_is_a_held_booking_placed_once() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var rewards: Dictionary = {}
	for quest: Dictionary in QuestEngine.quests():
		if str(quest.get("id", "")) == "old_props":
			rewards = quest.get("rewards", {})
	if str(rewards.get("one_use", "")) != SITTER or not QuestEngine.one_use_of_farm(SITTER):
		problems.append("Old Props must pay the farm's lab_sitter reward.")
	if not gs.give_one_use(SITTER, GameStateScript.FARM_HOLDER) or gs.one_use_count(SITTER) != 1:
		problems.append("The reward was not held.")
	if gs.credits != 500 or not gs.lab_sitter.is_empty():
		problems.append("Holding it must book nothing and cost nothing.")
	if gs.book_lab_sitter(4) != "" or gs.credits != 500 or gs.one_use_count(SITTER) != 0:
		problems.append("Placing it must book her free and spend it.")
	gs.lab_sitter = {}
	if gs.book_lab_sitter(4) != "" or gs.credits != 500 - LabSitter.fee():
		problems.append("The second booking must be paid: %d CR." % gs.credits)
	_done(gs)
	return "\n".join(problems)


func test_an_old_save_with_no_new_fields_still_loads() -> String:
	var gs: GameStateScript = _state()
	gs.book_lab_sitter(4)
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var problems: Array[String] = []
	data["lab_sitter"] = { "day": 4, "watered": 1, "spools": 0 }  # the first save format
	var old: GameStateScript = _state()
	if old.farm_from_dict(data) != "":
		problems.append("An old booking was refused.")
	old.feed_bin = { "reed_mulch": 3 }
	old._open_lab_sitter(4)
	if _fed(old) != mini(3, old.animal_group_ids().size()):
		problems.append("An old booking did not feed.")
	old.free()
	_done(gs)
	return "\n".join(problems)


## A real dawn on day `day`: the clock is on that day and the day roll runs.
func _dawn(gs: GameStateScript, day: int) -> void:
	GameClock.elapsed_days = float(day - 1)
	gs._on_day_started(day)


## How many of the phone lines since `since` (a phone_count) are her fed line.
func _fed_lines(gs: GameStateScript, since: int) -> int:
	var count: int = 0
	var start: int = maxi(0, gs.phone_log.size() - (gs.phone_count - since))
	for i: int in range(start, gs.phone_log.size()):
		if str(gs.phone_log[i]).contains("fed the animals that were due"):
			count += 1
	return count


func test_a_real_dawn_clears_the_flags_first_then_she_feeds_each_group_once() -> String:
	var gs: GameStateScript = _state()
	var groups: int = gs.animal_group_ids().size()
	var problems: Array[String] = []
	gs.feed_bin = { "reed_mulch": groups + 3 }
	gs.book_lab_sitter(4)
	for group_id: String in gs.animal_group_ids():
		gs._ensure_animal_state(group_id)["fed_today"] = true  # yesterday's feeding, cleared at dawn
	var lines: int = gs.phone_count
	_dawn(gs, 4)
	if groups < 1 or _fed(gs) != groups:
		problems.append("After dawn %d of %d groups were fed." % [_fed(gs), groups])
	if gs.feed_bin_total() != 3:
		problems.append("Each group costs exactly one feed: %d left of %d." % [gs.feed_bin_total(), groups + 3])
	if _fed_lines(gs, lines) != 1:
		problems.append("Expected one fed line at dawn.")
	for group_id: String in gs.animal_group_ids():
		if gs.feed_animals(group_id, HOST) == "":
			problems.append("A player's feed the same day was not refused.")
	if gs.feed_bin_total() != 3:
		problems.append("A refused player feed still took from the bin.")
	_done(gs)
	return "\n".join(problems)


func test_three_booked_days_each_feed_once_and_the_day_after_feeds_nothing() -> String:
	var gs: GameStateScript = _state()
	var groups: int = gs.animal_group_ids().size()
	var problems: Array[String] = []
	gs.feed_bin = { "reed_mulch": groups * 4 + 2 }
	if gs.book_lab_sitter(4, 3) != "":
		_done(gs)
		return "Three days were not booked."
	for day: int in [4, 5, 6]:
		var before: int = gs.feed_bin_total()
		var lines: int = gs.phone_count
		_dawn(gs, day)
		if before - gs.feed_bin_total() != groups or _fed(gs) != groups:
			problems.append("Day %d: the bin fell by %d and %d groups were fed (want %d)." % [day, before - gs.feed_bin_total(), _fed(gs), groups])
		if _fed_lines(gs, lines) != 1:
			problems.append("Day %d: expected one fed line." % day)
	var left: int = gs.feed_bin_total()
	_dawn(gs, 7)
	if gs.feed_bin_total() != left or _fed(gs) != 0 or LabSitter.is_booked(gs.lab_sitter):
		problems.append("Day 7 fed, or the booking was not closed.")
	_done(gs)
	return "\n".join(problems)


func test_the_closing_dawn_leaves_a_refilled_bin_alone() -> String:
	var gs: GameStateScript = _state()
	var groups: int = gs.animal_group_ids().size()
	var problems: Array[String] = []
	gs.feed_bin = { "reed_mulch": groups }
	gs.book_lab_sitter(4)
	_dawn(gs, 4)
	gs.feed_bin = { "reed_mulch": groups + 4 }
	var lines: int = gs.phone_count
	_dawn(gs, 5)
	if LabSitter.is_booked(gs.lab_sitter) or gs.phone_count <= lines:
		problems.append("The close did not run (still booked or no report line).")
	if gs.feed_bin_total() != groups + 4 or _fed(gs) != 0:
		problems.append("The closing dawn fed from the refilled bin.")
	_done(gs)
	return "\n".join(problems)


func test_a_guest_never_feeds_and_a_manager_feed_raises_the_synced_signal() -> String:
	var gs: GameStateScript = _state()
	var groups: int = gs.animal_group_ids().size()
	var problems: Array[String] = []
	gs.feed_bin = { "reed_mulch": groups + 2 }
	gs.book_lab_sitter(4)
	var lines: int = gs.phone_count
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	gs._open_lab_sitter(4)
	_dawn(gs, 4)
	FarmCommands.guest = was_guest
	if _fed(gs) != 0 or gs.feed_bin_total() != groups + 2 or _fed_lines(gs, lines) != 0:
		problems.append("A guest's dawn fed.")
	# The host's feed, by the sitter's id, raises the signal FarmSync sends for a player's feed.
	var heard: Array[int] = [0]
	gs.animals_changed.connect(func() -> void: heard[0] += 1)
	gs.feed_animals(gs.animal_group_ids()[0], GameStateScript.MANAGER_ID)
	if heard[0] != 1:
		problems.append("A manager feed did not raise animals_changed.")
	_done(gs)
	return "\n".join(problems)


func test_a_save_and_load_on_a_booked_day_does_not_feed_again() -> String:
	var gs: GameStateScript = _state()
	var groups: int = gs.animal_group_ids().size()
	var problems: Array[String] = []
	gs.feed_bin = { "reed_mulch": groups + 2 }
	gs.book_lab_sitter(4)
	_dawn(gs, 4)
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var loaded: GameStateScript = _state()
	loaded.feed_bin = { "reed_mulch": 99 }
	if loaded.farm_from_dict(data) != "":
		problems.append("The save was refused.")
	# The saved phone log comes back with its one fed line; a re-run would add a second.
	if loaded.feed_bin_total() != 2 or _fed(loaded) != groups or _fed_lines(loaded, loaded.phone_count - loaded.phone_log.size()) != 1:
		problems.append("Loading re-ran her open: bin %d, fed %d of %d, fed lines %d." % [loaded.feed_bin_total(), _fed(loaded), groups, _fed_lines(loaded, loaded.phone_count - loaded.phone_log.size())])
	loaded.free()
	_done(gs)
	return "\n".join(problems)
