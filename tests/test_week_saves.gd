extends RefCounted
## Slice 1026: a save in the middle of any side quest, a friend who joins after the load, and a
## save from before this week's activities all come back whole.

const PATH: String = "user://test_week_saves.save"
const TAILS: Array[String] = ["", ".bak", ".tmp", ".unreadable", ".unreadable2", ".old", ".old.prev", ".new", ".new.tmp"]
const Offers: GDScript = preload("res://tests/test_load_offers.gd")
const DAY: int = 9
## What a farm saved a week ago did not have yet.
const NEW_FIELDS: Array[String] = ["asterisk_says", "bot_baths", "built_rides", "carts", "cave_cores", "cave_frost",
	"cave_sieve", "core_halves", "dew_trays", "diggers", "dome_on_foot", "egg_runs", "fetch_books", "fish_tired",
	"fishing_poles", "frost_zippers", "gem_state", "grit_sieve", "knock_stones", "lins_display", "marble_days",
	"mug_trays", "old_shapes", "pitch_book", "pollen_puffs", "puff_boats", "rabbit_crossings", "ride_used", "rides",
	"_ride_m_left", "sand_castles", "say_again_chet", "skill_picks", "snow_play", "tortoise_days", "_travel_m_left",
	"wash_lines", "wobble_stacks"]
const NEW_QUESTS: Array[String] = ["the_wrong_green_stone", "penhallow_double_nine", "penhallow_window_jam", "upshaw_stool_mark",
	"pims_big_tunnel", "the_frostline_clock",
	"winifreds_three_minute_egg", "alfs_weightless_parcels", "lowells_birthday_balloon", "a_hands_width",
	"thousand_year_glow", "gerald_underground", "sorry_bolt", "which_winter", "warm_for_six_hours", "how_thick_is_the_ice",
	"a_lamp_for_one_pea", "nana_was_not_speeding", "the_tank_that_wasnt_leaking", "the_soup_is_never_hot", "wendells_ruler",
	"twenty_bricks", "dados_picture_wall", "mind_the_net", "ten_swings", "stand_up", "gus_learns_to_wait", "fifteen_swings",
	"thank_you_bed_114", "opening_night", "how_many_beetles", "nearest_the_peg", "posy_waved_at_a_cloud", "room_for_everyone", "how_fast_is_the_river", "eleven_hooks", "green_hats",
	"who_pulls_harder", "nobody_slides", "how_far_the_snail_went", "catch_the_stick",
	"sunshine_for_lunch", "tea_trolley_falls_over", "dancing_teacups", "who_was_here_last_night"]


func _clean_files() -> void:
	for tail: String in TAILS:
		if FileAccess.file_exists(PATH + tail):
			DirAccess.remove_absolute(PATH + tail)


## Runs `body` on the live autoloads and puts them back.
func _with_live(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot().duplicate(true)
	_clean_files()
	var out: Variant = body.call()
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	_clean_files()
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


## Runs `body` on a farm of its own in the live autoloads, by `DAY` in the middle of the morning.
func _on_farm(body: Callable) -> String:
	return _with_live(func() -> String:
		var farm: Node = Offers.new()._farm()
		var data: Dictionary = SaveGame.snapshot()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 10.0)
		data["clock"] = SaveGame.snapshot()["clock"]
		data["farm"] = farm.farm_to_dict()
		farm.free()
		var problem: String = SaveGame.restore(bytes_to_var(var_to_bytes(data)))
		return "Setup: " + problem if problem != "" else body.call())


## Every row a player can leave behind: each stage with each of its choices.
func _rows(quest: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rule: SideRules = SideCase.rules(quest)
	var today: float = float(GameClock.get_day_index())
	for stage: String in rule.stages():
		for pick: String in [""] + rule.picks(stage):
			var fits: Array[Dictionary] = []
			for found: int in [5, 2, 4, 0, SideCase.MAX_FOUND]:
				for value: float in [161280.0, -3.5, 1.0, 2.0, 3.0, 0.0]:
					for wait: float in [today, GameClock.elapsed_days + SideCase.WRONG_DAYS, 0.0]:
						var row: Dictionary = { "stage": stage, "found": found, "pick": pick, "value": value, "wait_until": wait, "by": "player_2" }
						if SideCase.problem({ quest: row }, GameClock.elapsed_days) == "":
							# A row that only a damaged save can have is put right on load.
							rule.mended(row)
							fits.append(row)
			if not fits.is_empty():
				out.append(fits[out.size() * 7 % fits.size()])
	return out


## The fields of `was` that are different in `now`.
func _moved(was: Dictionary, now: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for field: String in was:
		if not now.has(field) or var_to_str(was[field]) != var_to_str(now[field]):
			out.append("%s: %s -> %s" % [field, str(was[field]).left(150), str(now.get(field)).left(150)])
	return out


func _copy() -> Dictionary:
	return bytes_to_var(var_to_bytes(GameState.farm_to_dict()))


## Saves to the disk, loads it and opens the farm twice. Nothing may change.
func _there_and_back() -> String:
	var was: Dictionary = _copy()
	var problem: String = SaveGame.write(PATH)
	if problem == "":
		problem = SaveGame.read(PATH)
	_clean_files()
	if problem != "":
		return problem
	var moved: Array[String] = _moved(was, _copy())
	if not moved.is_empty():
		return "The load changed %s" % [moved]
	for time: int in 2:
		GameState.update_quests_on_load()
		moved = _moved(was, _copy())
		if not moved.is_empty():
			return "Opening %d changed %s" % [time + 1, moved]
	return ""


func test_every_stage_of_every_side_quest_comes_back() -> String:
	return _on_farm(func() -> String:
		var rows: Dictionary = {}
		var rounds: int = 0
		for quest: String in SideCase.RULES:
			rows[quest] = _rows(quest)
			if rows[quest].size() < SideCase.rules(quest).stages().size():
				return "Setup: %s has a stage that never loads." % quest
			rounds = maxi(rounds, rows[quest].size())
		for number: int in rounds:
			for quest: String in rows:
				GameState.side_state[quest] = rows[quest][mini(number, rows[quest].size() - 1)].duplicate()
				GameState.quest_state[quest] = { "accepted": DAY - 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
			for time: int in 2:
				GameState.update_quests_on_load()
			var held: Dictionary = GameState.side_state.duplicate(true)
			var problem: String = _there_and_back()
			if problem == "" and var_to_str(GameState.side_state) != var_to_str(held):
				problem = "A quest lost its place."
			if problem == "":
				problem = _a_friend_joins(held)
			if problem != "":
				return "Round %d: %s" % [number, problem]
		return "")


## Somebody who comes after the load sees every quest where it was left.
func _a_friend_joins(held: Dictionary) -> String:
	var friend: Node = Offers.new()._farm()
	var bytes: PackedByteArray = FarmSync.capture(GameState)
	var day: float = GameClock.elapsed_days
	FarmCommands.guest = true
	var problem: String = FarmSync.join(bytes, friend)
	FarmCommands.guest = false
	GameClock.elapsed_days = day
	if problem == "" and var_to_str(friend.side_state) != var_to_str(held):
		problem = "The friend sees other stages."
	if problem == "" and var_to_str(friend.quest_state) != var_to_str(GameState.quest_state):
		problem = "The friend sees other steps."
	friend.free()
	return problem


## Takes `fields` and `quests` out of a save, as if it came from before they were made.
func _from_before(whole: Dictionary, fields: Array[String], quests: Array[String]) -> Dictionary:
	var old: Dictionary = whole.duplicate(true)
	for field: String in fields:
		old["farm"].erase(field)
	for quest: String in quests:
		old["farm"]["side_state"].erase(quest)
		old["farm"]["quest_state"].erase(quest)
		old["farm"]["quests_known"].erase(quest)
	return old


func test_a_save_from_before_this_week_opens() -> String:
	return _on_farm(func() -> String:
		GameState.update_quests_on_load()
		var whole: Dictionary = SaveGame.snapshot().duplicate(true)
		for field: String in NEW_FIELDS:
			if not whole["farm"].has(field):
				return "Setup: %s is not saved." % field
		var cases: Array[Dictionary] = []
		for field: String in NEW_FIELDS:
			cases.append(_from_before(whole, [field], []))
		for quest: String in NEW_QUESTS:
			cases.append(_from_before(whole, [], [quest]))
		cases.append(_from_before(whole, NEW_FIELDS, NEW_QUESTS))
		for number: int in cases.size():
			var name: String = (NEW_FIELDS + NEW_QUESTS + (["all"] as Array[String]))[number]
			var problem: String = SaveGame.restore(cases[number])
			if problem != "":
				return "Without %s: %s" % [name, problem]
			var may_move: Array[String] = ["quest_state", "quests_known"]
			if name in ["gem_state", "all"]:
				# The small games the farm knows are worked out below, when the save opens (slice 1238).
				may_move.append("gem_state")
			if name in ["diggers", "all"]:
				# Bram says once that digging is a shovel job now.
				may_move.append_array(["phone_log", "phone_count", "letters"])
				if GameState.phone_count != int(whole["farm"]["phone_count"]) + 1:
					return "Without %s the phone rang %d times." % [name, GameState.phone_count - int(whole["farm"]["phone_count"])]
			var moved: Array[String] = _moved(whole["farm"], _copy()).filter(func(text: String) -> bool:
				return text.get_slice(":", 0) not in may_move)
			if not moved.is_empty():
				return "Without %s the farm has %s" % [name, moved]
			GameState.update_quests_on_load()
			if GameState.gem_state != whole["farm"]["gem_state"]:
				return "Without %s the small games are %s." % [name, GameState.gem_state]
			for quest: String in NEW_QUESTS:
				if GameState.side_state[quest] != SideCase.EMPTY or quest not in GameState.quests_known:
					return "Without %s: %s is not new." % [name, quest]
		return _there_and_back())


## What was grabbed at the belt, at Frostline and at the circus stays grabbed after the load, and comes back overnight.
func test_todays_small_finds_stay_found() -> String:
	return _on_farm(func() -> String:
		GameState.update_quests_on_load()
		var who: String = GameState.local_player_id
		var ids: Array[String] = []
		for place: String in [Shuttle.BELT, Shuttle.OUTER_MOONS, Shuttle.HULLABALOO]:
			ids.append_array([DriftFinds.find_id(place, 0), DriftFinds.find_id(place, 2)])
			var counts: Dictionary = GameState.action_counts.get_or_add(who, {})
			counts[DriftFinds.SOURCE + str(DriftFinds.kinds(place)[0])] = { "count": 1, "xp": 4 }
		GameState.belt_finds_taken = { "day": DAY, "ids": ids }
		var problem: String = _there_and_back()
		if problem != "":
			return problem
		for place: String in [Shuttle.BELT, Shuttle.OUTER_MOONS, Shuttle.HULLABALOO]:
			if DriftFinds.left(GameState, place) != DriftFinds.per_day(place) - 2 or DriftFinds.found(GameState, place, who).size() != 1:
				return "%s forgot what was found." % place
		GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY + 1, 7.0)
		problem = _there_and_back_later()
		for place: String in [Shuttle.BELT, Shuttle.OUTER_MOONS, Shuttle.HULLABALOO]:
			if problem == "" and (DriftFinds.left(GameState, place) != DriftFinds.per_day(place) or DriftFinds.found(GameState, place, who).size() != 1):
				problem = "%s has no new finds the next day." % place
		return problem)


## A save and a load on a later day, when yesterday's books may be let go.
func _there_and_back_later() -> String:
	var problem: String = SaveGame.write(PATH)
	return problem if problem != "" else SaveGame.read(PATH)
