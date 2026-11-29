extends RefCounted
## Dana feeds the animals that are due (slice 39): in the morning of her booked
## day each group not yet fed gets one feed from the shared bin, by feed_animals
## (the players' rule and cost). A fed group is left alone, a day she is not booked
## changes nothing, and the free booking is a held reward placed once. Every
## GameState is freed and the clock is put back.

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
	gs._open_lab_sitter(4)
	if groups < 1 or _fed(gs) != groups:
		problems.append("%d of %d groups were fed." % [_fed(gs), groups])
	if gs.feed_bin_total() != 2:
		problems.append("Each group costs one feed: %d left of %d." % [gs.feed_bin_total(), groups + 2])
	if gs.phone_log.size() == 0 or not str(gs.phone_log[gs.phone_log.size() - 1]).contains(LabSitter.sitter_name()):
		problems.append("Her feeding was not said on the phone.")
	gs._open_lab_sitter(4)
	if gs.feed_bin_total() != 2:
		problems.append("A second round fed again.")
	_done(gs)
	return "\n".join(problems)


func test_she_skips_groups_already_fed_and_stops_when_the_bin_is_empty() -> String:
	var gs: GameStateScript = _state()
	var ids: Array[String] = gs.animal_group_ids()
	gs.feed_bin = { "reed_mulch": 5 }
	var problems: Array[String] = []
	if gs.feed_animals(ids[0], HOST) != "":
		problems.append("The player's own feed was refused.")
	gs.book_lab_sitter(4)
	gs._open_lab_sitter(4)
	if gs.feed_bin_total() != 5 - ids.size():
		problems.append("The fed group was fed twice: %d left." % gs.feed_bin_total())
	var empty: GameStateScript = _state()
	empty.feed_bin = {}
	empty.book_lab_sitter(4)
	empty._open_lab_sitter(4)
	if _fed(empty) != 0 or empty.feed_bin_total() != 0:
		problems.append("With an empty bin she fed something.")
	var short: GameStateScript = _state()
	short.feed_bin = { "reed_mulch": 1 }
	short.book_lab_sitter(4)
	short._open_lab_sitter(4)
	if _fed(short) != 1 or short.feed_bin_total() != 0:
		problems.append("One feed must feed exactly one group.")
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
	gs._close_lab_sitter(5)
	if _fed(gs) != 0:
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
	if gs.book_lab_sitter(4) != "" or gs.credits != 460:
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
	if CoopSession.PROTOCOL != 60:
		problems.append("The protocol is %d, not 60." % CoopSession.PROTOCOL)
	old.free()
	_done(gs)
	return "\n".join(problems)
