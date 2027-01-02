extends RefCounted
## Closing and reopening a farm offers nothing early (slice 450): hygro_quests, old_std_quests,
## chet_quests, hut_quests and claim_quests used to run inside farm_from_dict and offered their quest
## ahead of the morning queue. A load now moves known quests on and offers only what the save never knew.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Hygro: GDScript = preload("res://tests/test_hygrometer_case.gd")
const OldStd: GDScript = preload("res://tests/test_old_standards.gd")
const Vote: GDScript = preload("res://tests/test_vote_case.gd")


static func _done(farm: Node, id: String) -> void:
	farm.quest_state[id] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [farm.local_player_id], "done": 2 }


## The farm just before the offer: what the quest waits for is done, and the quest was never offered.
static func _before_hygro(farm: Node) -> void:
	Hygro.moved_in(farm)


static func _before_chet(farm: Node) -> void:
	for id: String in ChetCase.AFTER:
		_done(farm, id)


static func _before_hut(farm: Node) -> void:
	_done(farm, HutCase.AFTER)


static func _before_second(farm: Node) -> void:
	_done(farm, SurveyCase.QUEST_ID)


static func _before_star(farm: Node) -> void:
	_done(farm, SecondCase.QUEST_ID)


static func _before_rings(farm: Node) -> void:
	_done(farm, StarCase.QUEST_ID)


static func _before_liar(farm: Node) -> void:
	_done(farm, PingCase.QUEST_ID)


static func _before_line(farm: Node) -> void:
	# The clutch hatched on day 1 and has had time to grow; _with() puts the clock back.
	GameClock.elapsed_days = 1.0
	SpiderLine.hatched(farm, "curlyhair", 1.0)
	GameClock.elapsed_days = 1.0 + 2.0 * SpiderLine.num("grow_days")


static func _before_nana(farm: Node) -> void:
	_done(farm, LiarCase.QUEST_ID)


static func _before_old_std(farm: Node) -> void:
	OldStd.found(farm, ["mass"], ["lab_terminal"])


static func _before_cave(farm: Node) -> void:
	_done(farm, NanaCase.QUEST_ID)


static func _before_somewhere(farm: Node) -> void:
	_done(farm, EchoCase.QUEST_ID)


static func _before_hullabaloo(farm: Node) -> void:
	farm.shuttle_licensed = true
	farm._count_quest_action(farm.local_player_id, farm.REACHED_PREFIX + Shuttle.PHOBOS)
	farm._deliver_leaflet()


static func _before_loud(farm: Node) -> void:
	farm.hullabaloo_state = { "stage": "shelved", "clock_done": true }
	# This is a returning farm. Clear the earlier calendar offers from the morning queue.
	for quest: Dictionary in QuestEngine.quests():
		if quest["id"] == LoudCase.QUEST_ID:
			break
		if QuestQueue.is_queued(quest):
			_done(farm, quest["id"])


static func _before_knob(farm: Node) -> void:
	_before_loud(farm)
	_done(farm, LoudCase.QUEST_ID)
	farm.quest_state[LoudCase.QUEST_ID].steps_done = LoudCase.STAGES.slice(1)
	farm.hullabaloo_state.loud = {"stage": "shrunk"}


static func _before_birthday(farm: Node) -> void:
	# A returning farm has already had the earlier calendar offers.
	for quest: Dictionary in QuestEngine.quests():
		if quest.id == "free_trip":
			break
		if QuestQueue.is_queued(quest):
			_done(farm, quest.id)
	_done(farm, BridgeCase.CHOICE_QUEST)
	farm.sticks_state = preload("res://tests/test_bridge.gd").GREETED.duplicate()
	farm.sticks_state.bridge = {"step": 12, "gaps": 3, "matched": true, "temps": true, "cause": true, "cut": 24000,
		"bridged": true, "heard_b": true, "heard_s": true, "choice": "bar", "by": farm.local_player_id, "day": 1, "signed": 2}


static func _before_tower(farm: Node) -> void:
	_before_knob(farm)
	_done(farm, KnobCase.QUEST_ID)
	farm.quest_state[KnobCase.QUEST_ID].steps_done = KnobCase.STAGES.slice(1)
	farm.hullabaloo_state.knob = {"stage": "chosen", "read": [1, 2, 3, 4, 5], "until": 2.0, "edition": "festival"}


static func _before_goat(farm: Node) -> void:
	_before_tower(farm)
	_done(farm, "twelve_hundred_tall")
	farm.quest_state.twelve_hundred_tall.steps_done = ["asked", "solved", "found", "chosen"]
	farm.side_state.twelve_hundred_tall = {"stage": "chosen", "found": 15, "value": 12.0,
		"pick": "paint", "by": farm.local_player_id, "wait_until": 2.0}


static func _before_survey(farm: Node) -> void:
	_before_goat(farm)
	_done(farm, GoatPrint.ID)
	farm.quest_state[GoatPrint.ID].steps_done = GoatPrint.STAGES.duplicate()
	farm.side_state[GoatPrint.ID] = SideCase.EMPTY.merged({"stage": "mended", "value": 63.0, "by": farm.local_player_id}, true)


static func _before_pucker(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(4)


static func _before_ten(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(9)
	_done(farm, "pucker_up")
	farm.pucker_state = {"mark": "q1", "day": 1}


static func _before_stone(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(16)
	_done(farm, "pucker_up")
	_done(farm, "ten_times_sourer")
	farm.pucker_state = {"mark": "q2", "day": 1}


static func _before_lake(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(22)
	_done(farm, "pucker_up")
	_done(farm, "ten_times_sourer")
	_done(farm, "the_stone_that_quit")
	farm.pucker_state = {"mark": "q3", "day": 1}


static func _before_drop(farm: Node) -> void:
	_before_lake(farm)
	farm.lab_xp = farm.xp_for_level(28)
	_done(farm, "how_much_lake")
	farm.pucker_state = {"mark": "q4", "day": 1}


static func _before_fan(farm: Node) -> void:
	_before_drop(farm)
	farm.lab_xp = farm.xp_for_level(34)
	_done(farm, "one_drop_at_a_time")
	farm.pucker_state = {"mark": "q5", "day": 1}


## The quests in front of `id` in the morning queue are done, so its turn comes within days.
static func _turn_of(farm: Node, id: String) -> void:
	# Rick's next job comes at once after his last, also on a load.
	for job: String in DownstreamCase.QUESTS:
		_done(farm, job)
	for quest: Dictionary in QuestEngine.quests():
		if quest["id"] == id:
			return
		# One that waits for another quest can't come here at all.
		if QuestQueue.is_queued(quest) and not quest.get("gates", {}).has("quest_done") \
				and quest.get("offer", {}).get("when", "always") in ["always", "day_at_least"]:
			_done(farm, quest["id"])


static func _before_poncho(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(15)
	_turn_of(farm, "bring_a_poncho")


static func _before_blink(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(18)
	_done(farm, "bring_a_poncho")
	farm.umbra_state["stage"] = "viewed"


static func _before_stand_in_a_line(farm: Node) -> void:
	_before_blink(farm)
	farm.lab_xp = farm.xp_for_level(23)
	_done(farm, "blink")
	farm.umbra_state["stage"] = "blinked"


static func _before_the_shadows_edge(farm: Node) -> void:
	_before_stand_in_a_line(farm)
	farm.lab_xp = farm.xp_for_level(30)
	_done(farm, "stand_in_a_line")
	farm.umbra_state["stage"] = "timed"


static func _before_widest(farm: Node) -> void:
	_before_the_shadows_edge(farm)
	farm.lab_xp = farm.xp_for_level(36)
	_done(farm, "the_shadows_edge")
	_done(farm, "shuttle_exam")
	farm.shuttle_licensed = true
	farm.umbra_state.stage = "centered"


static func _before_dark(farm: Node) -> void:
	_before_widest(farm)
	farm.lab_xp = farm.xp_for_level(42)
	_done(farm, "the_wrong_side_of_the_moon")
	farm.umbra_state.stage = "sided"


static func _before_going_up(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(12)
	_turn_of(farm, ElevatorQuests.QUEST_ID)


static func _before_floor(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(16)
	_done(farm, ElevatorQuests.QUEST_ID)
	farm.elevator_state = ElevatorCase.clean()
	farm.elevator_state.merge({ "stage": "running", "weights": ElevatorCase.WEIGHT_RIGHT }, true)


static func _before_someone(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(20)
	_turn_of(farm, ElevatorBottom.QUEST_ID)
	_done(farm, ElevatorQuests.QUEST_ID)
	_done(farm, "floor_by_floor")
	farm.elevator_state = ElevatorCase.clean()
	farm.elevator_state.merge({ "stage": "ordered", "weights": ElevatorCase.WEIGHT_RIGHT }, true)


static func _before_tenants(farm: Node) -> void:
	_before_someone(farm)
	farm.lab_xp = farm.xp_for_level(26)
	_done(farm, ElevatorBottom.QUEST_ID)
	farm.elevator_state.merge({ "stage": "measured", "matched": true, "second_at": "lobby",
		"sheet": { "f1": 800, "f2": 2600, "f3": 1900, "f4": 3700, "f5": 4660 } }, true)


static func _before_missing(farm: Node) -> void:
	_before_tenants(farm)
	farm.lab_xp = farm.xp_for_level(32)
	_done(farm, ElevatorSwap.QUEST_ID)
	farm.elevator_state.merge({ "stage": "agreed", "told": { "f1": 0, "f3": 1, "f4": 2 }, "swap": 2570, "molt_day": 4 }, true)


static func _before_top(farm: Node) -> void:
	_before_missing(farm)
	farm.lab_xp = farm.xp_for_level(38)
	_done(farm, ElevatorMissing.QUEST_ID)
	farm.elevator_state.merge({"stage": "counted", "left": 340, "why": true}, true)


static func _before_double_nine(farm: Node) -> void:
	_before_top(farm)
	farm.lab_xp = farm.xp_for_level(33)
	farm.elevator_state.stops = ElevatorCase.STOPS.duplicate()


static func _before_window_jam(farm: Node) -> void:
	_before_double_nine(farm)
	farm.lab_xp = farm.xp_for_level(35)
	_done(farm, PenhallowDoubleNine.ID)
	farm.side_state[PenhallowDoubleNine.ID].stage = "together"


static func _before_stool_mark(farm: Node) -> void:
	_before_top(farm)
	farm.lab_xp = farm.xp_for_level(39)
	_done(farm, ElevatorTop.QUEST_ID)
	farm.elevator_state.merge({"stage": "top", "tea_day": 1, "plates": ["top"], "stops": ElevatorCase.STOPS.duplicate()}, true)


static func _before_opening(farm: Node) -> void:
	_before_fan(farm)
	farm.lab_xp = farm.xp_for_level(40)
	_done(farm, "fan_nine")
	farm.pucker_state = {"mark": "q6", "day": 1}


## The quest waits in the morning queue, so the calendar's quests ahead of it are done here.
static func _before_blanket(farm: Node) -> void:
	_before_posy_wave(farm)
	_done(farm, CloudQuest.ID)


static func _before_tug(farm: Node) -> void:
	_before_blanket(farm)
	_done(farm, BlanketQuest.ID)


static func _before_slide(farm: Node) -> void:
	_before_tug(farm)
	_done(farm, RopeScaleQuest.ID)


static func _before_snail(farm: Node) -> void:
	_before_slide(farm)
	_done(farm, SlideQuest.ID)


static func _before_stick(farm: Node) -> void:
	_before_snail(farm)
	_done(farm, SnailTrailQuest.ID)


static func _before_posy_wave(farm: Node) -> void:
	_before_peg(farm)
	_done(farm, BeanbagQuest.ID)


static func _before_peg(farm: Node) -> void:
	_before_hill(farm)
	_done(farm, Bed114Quest.ID)


static func _before_hill(farm: Node) -> void:
	for id: String in ["thirsty_probe", "warmly_dispatch", "masa_public_lease", "masa_sticky_catch",
			"masa_pulling_to_starboard", "masa_silk_in_the_uplink"]:
		_done(farm, id)
	_done(farm, VoteCase.QUEST)
	farm.groundfall_state = Vote.LANDED.duplicate(true)
	farm.groundfall_state.day = 1
	farm.groundfall_state.ring.told = 1
	farm.groundfall_state.vote = {"step": 4, "quade": true, "dov": true, "choice": "stay", "who": GameState.HOST_PLAYER_ID, "day": 2, "met": 3}


static func _before_peas(farm: Node) -> void:
	_before_hill(farm)
	_done(farm, HillQuests.ID)
	farm.quest_state[HillQuests.ID].steps_done = HillQuests.STAGES.duplicate()
	farm.side_state[HillQuests.ID].stage = "told"


## Slice 605: the Test Yard is open, and Tibby has not asked about the oven yet.
static func _before_cloud(farm: Node) -> void:
	farm.maybe_state = MaybeCase.clean()
	farm.maybe_state.solved.assign(["air_mail", "second_nose", "hiccuping_heater", "seed_cannon"])
	farm.maybe_state.sign = "yes"
	# It is queued: clear the calendar's earlier quests, or they fill the mornings.
	for quest: Dictionary in QuestEngine.quests():
		if quest["id"] == "a_small_cloud":
			break
		# A gated one stays shut anyway, and some keep a book that "done" alone would break.
		if QuestQueue.is_queued(quest) and (quest.get("gates", {}) as Dictionary).is_empty():
			_done(farm, quest["id"])


## Slice 765: lab level 5, and the calendar's earlier queued quests out of the way.
static func _before_west(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(5)
	for quest: Dictionary in QuestEngine.quests():
		if quest["id"] == "west_lot":
			break
		if QuestQueue.is_queued(quest) and (quest.get("gates", {}) as Dictionary).is_empty():
			_done(farm, quest["id"])


static func _before_south(farm: Node) -> void:
	_before_west(farm)
	_done(farm, "west_lot")
	farm.side_state.west_lot.merge({"stage": "home", "pick": "juna", "wait_until": 1.0}, true)


static func _before_east(farm: Node) -> void:
	_before_south(farm)
	_done(farm, "south_lot")
	farm.side_state.south_lot.merge({"stage": "home", "pick": "ida", "wait_until": 1.0}, true)


static func _before_far_south(farm: Node) -> void:
	_before_east(farm)
	_done(farm, "east_lot")
	farm.side_state.east_lot.merge({"stage": "home", "pick": "wren", "value": 1.0, "wait_until": 1.0}, true)


static func _before_tray(farm: Node) -> void:
	_before_cloud(farm)
	_done(farm, "a_small_cloud")
	farm.side_state.a_small_cloud.merge({"stage": "settled", "found": 3, "pick": "yard"}, true)


static func _before_soup(farm: Node) -> void:
	_before_tray(farm)
	_done(farm, "the_tray_that_stood_still")
	farm.side_state.the_tray_that_stood_still.merge({"stage": "braked", "found": 3}, true)


static func _before_watches(farm: Node) -> void:
	# Leave room in the morning queue, as for the tower.
	for quest: Dictionary in QuestEngine.quests():
		if quest.id == "seven_watches":
			break
		if QuestQueue.is_queued(quest) and quest.get("gates", {}).is_empty():
			_done(farm, quest.id)
	_done(farm, BedsCase.QUEST)
	farm.quiet_state = {"step": 26, "met": true, "fed": true, "letters": true, "asks": 2, "watch": true,
		"m4": true, "m2": true, "m1": true, "dead": 200, "most": 5000, "alarm": 4000,
		"beds": {"places": 34, "philippa": true, "bertram": true, "hush": true, "plan": "one", "b_shift": false, "night": 6, "given": true}}


static func _before_supper(farm: Node) -> void:
	# As for the watches, leave room on the calendar.
	for quest: Dictionary in QuestEngine.quests():
		if quest.id == "soup_for_two":
			break
		if QuestQueue.is_queued(quest) and quest.get("gates", {}).is_empty():
			_done(farm, quest.id)
	const Shifts := preload("res://tests/test_hut_case.gd")
	Shifts.open_hut(farm)
	Shifts.play_to(farm, "done")
	farm.player_places.clear()


static func _before_colder(farm: Node) -> void:
	_before_tower(farm)
	_done(farm, SomewhereCase.QUEST_ID)
	farm.second_state[SomewhereCase.KEY] = {"talked": true, "heard": SomewhereCase.PARTS.duplicate(),
		"answer": SomewhereCase.total_m(), "improve": "stars", "stone": true, "choice": "stay", "day": 1, "done": true, "delivered": 0}


static func _before_tune(farm: Node) -> void:
	_before_colder(farm)
	_done(farm, "colder_said_the_robot")
	farm.side_state.colder_said_the_robot.merge({"stage": "found", "found": 255}, true)


static func _before_patch(farm: Node) -> void:
	for id: String in ["thirsty_probe", "warmly_dispatch", "masa_public_lease", "masa_sticky_catch",
			"masa_pulling_to_starboard", "masa_silk_in_the_uplink"]:
		_done(farm, id)
	_done(farm, "door_grease")
	farm.well_state = preload("res://tests/test_well_site.gd")._state("done", 3, 3)


static func _before_dipstick(farm: Node) -> void:
	_before_patch(farm)
	_done(farm, "the_well_that_wandered")
	farm.side_state["the_well_that_wandered"].merge({"stage": "settled", "pick": "share"}, true)


static func _before_ruler(farm: Node) -> void:
	_before_birthday(farm)
	_done(farm, "eight_months_late")
	farm.side_state["eight_months_late"].merge({"stage": "rung"}, true)


static func _before_beetles(farm: Node) -> void:
	farm.lab_xp = maxi(farm.lab_xp, farm.xp_for_level(4))


## Slice 1197: Juniper has been measured.
static func _before_bird(farm: Node) -> void:
	_before_ruler(farm)
	_done(farm, RulerQuest.ID)
	farm.quest_state[RulerQuest.ID].steps_done = RulerQuest.STAGES.duplicate()
	farm.side_state[RulerQuest.ID].merge({"stage": "kept", "pick": "hang"}, true)


static func _before_umbrellas(farm: Node) -> void:
	_before_beetles(farm)
	_done(farm, BeetleQuest.ID)


static func _before_washer(farm: Node) -> void:
	_before_umbrellas(farm)
	_done(farm, UmbrellaQuest.ID)


static func _before_hats(farm: Node) -> void:
	_before_survey(farm)
	_done(farm, "nine_out_of_ten")
	farm.side_state.nine_out_of_ten = SideCase.EMPTY.merged({"stage": "chosen", "pick": "four", "by": farm.local_player_id}, true)
	farm.zones_unlocked.append(PolarDepth.ZONE)


static func _before_hooks(farm: Node) -> void:
	_before_survey(farm)
	farm.lab_xp = farm.xp_for_level(23)
	farm.zones_unlocked.append(ZoneDepth.ZONE)
	_turn_of(farm, "eleven_hooks")


static func _before_button(farm: Node) -> void:
	_before_washer(farm)
	_done(farm, WasherQuest.ID)


static func _before_sunshine(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(24)
	farm.zones_unlocked.append("valles_marineris")


static func _before_trolley(farm: Node) -> void:
	_before_sunshine(farm)
	_done(farm, SunshineQuest.ID)


static func _before_teacups(farm: Node) -> void:
	_before_trolley(farm)
	_done(farm, TrolleyQuest.ID)


static func _before_night_visitor(farm: Node) -> void:
	_before_teacups(farm)
	_done(farm, TeacupsQuest.ID)


## The first brick on the tower.
static func _before_bricks(farm: Node) -> void:
	farm.walk_areas[Hairbreadth.ID] = {"tower": {"laid": 1, "day": 5, "today": 1}}


static func _before_pictures(farm: Node) -> void:
	_before_bricks(farm)
	_done(farm, "twenty_bricks")
	farm.side_state["twenty_bricks"].merge({"stage": "kept", "pick": "mixed"}, true)


static func _before_frostline(farm: Node) -> void:
	_before_ruler(farm)
	if not farm.lab_gates_kept.has("expedition_permit"):
		farm.lab_gates_kept.append("expedition_permit")


static func _before_wrong_stone(farm: Node) -> void:
	for id: String in ["thirsty_probe", "warmly_dispatch", "masa_public_lease", "masa_sticky_catch",
			"masa_pulling_to_starboard", "masa_silk_in_the_uplink"]:
		_done(farm, id)
	_before_chet(farm)
	_done(farm, "calibrating_chet")


static func _before_pim_map(farm: Node) -> void:
	_before_tune(farm)
	farm.zones_unlocked.append(OlympusDepth.ZONE)
static func _before_rope(farm: Node) -> void:
	_before_tune(farm)
	_done(farm, TuneQuest.ID)
	farm.side_state[TuneQuest.ID].merge({"stage": "played", "found": 15}, true)
	farm.zones_unlocked.append(PolarDepth.ZONE)


static func _before_glow(farm: Node) -> void:
	_before_survey(farm)
	_done(farm, FizzSurvey.ID)
	farm.quest_state[FizzSurvey.ID].steps_done = FizzSurvey.STAGES.duplicate()
	farm.side_state[FizzSurvey.ID].merge({"stage": "chosen", "pick": "four"}, true)
	if not farm.lab_gate_open("expedition_permit"):
		farm.lab_gates_kept.append("expedition_permit")


static func _before_gerald(farm: Node) -> void:
	_before_peas(farm)
	_done(farm, PeasQuest.ID)
	farm.quest_state[PeasQuest.ID].steps_done = PeasQuest.new().stages()
	farm.side_state[PeasQuest.ID].merge({"stage": "sown", "pick": "some"}, true)
	farm.zones_unlocked.append(OlympusDepth.ZONE)


static func _before_bolt(farm: Node) -> void:
	_before_peas(farm)
	farm.zones_unlocked.append(OlympusDepth.ZONE)


static func _before_winter(farm: Node) -> void:
	_before_silver(farm)
	farm.zones_unlocked.append(PolarDepth.ZONE)


static func _before_silver(farm: Node) -> void:
	_before_watches(farm)
	_done(farm, WatchesQuest.ID)
	farm.side_state[WatchesQuest.ID].merge({"stage": "chosen", "pick": "card", "wait_until": 2.0}, true)


static func _before_warmer(farm: Node) -> void:
	_before_glow(farm)
	_done(farm, GlowQuest.ID)
	farm.quest_state[GlowQuest.ID].steps_done = GlowQuest.STAGES.duplicate()
	farm.side_state[GlowQuest.ID].merge({"stage": "boxed", "pick": "years"}, true)
	farm.zones_unlocked.append(PolarDepth.ZONE)


static func _before_ice_echo(farm: Node) -> void:
	_before_pim_map(farm)
	_done(farm, PimMapQuest.ID)
	farm.quest_state[PimMapQuest.ID].steps_done = PimMapQuest.STAGES.duplicate()
	farm.side_state[PimMapQuest.ID].merge({"stage": "named", "found": 15, "pick": "rock"}, true)
	if not farm.lab_gate_open("expedition_permit"):
		farm.lab_gates_kept.append("expedition_permit")


static func _before_lamp(farm: Node) -> void:
	_before_gerald(farm)
	if not farm.lab_gate_open("expedition_permit"):
		farm.lab_gates_kept.append("expedition_permit")


static func _before_ticket(farm: Node) -> void:
	_before_tune(farm)
	_done(farm, EchoCase.QUEST_ID)
	_done(farm, TuneQuest.ID)
	farm.side_state[TuneQuest.ID].merge({"stage": "played", "found": 15}, true)
	var pings := [[100, 50], [200, 40]]
	farm.second_state[EchoCase.KEY] = EchoCase.clean().merged({"entered": true, "heard": [pings, pings, pings],
		"marks": [0, 0, 0], "round": 0, "found": 0, "met": true, "home": true}, true)


static func _before_circus(farm: Node) -> void:
	farm.lab_xp = maxi(farm.lab_xp, farm.xp_for_level(CircusTank.LAB_LEVEL))


## Slice 1031: the net is tested, and the lab is far enough to time things.
static func _before_ten_swings(farm: Node) -> void:
	_before_circus(farm)
	_done(farm, MindTheNetQuest.ID)
	farm.quest_state[MindTheNetQuest.ID].steps_done = MindTheNetQuest.new().stages()
	farm.side_state[MindTheNetQuest.ID].merge({"stage": "done", "found": MindTheNetQuest.SEEN}, true)
	farm.lab_xp = maxi(farm.lab_xp, farm.xp_for_level(14))


## Slice 1196: Fizz has his new poster.
static func _before_weighing(farm: Node) -> void:
	_before_survey(farm)
	_done(farm, FizzSurvey.ID)
	farm.quest_state[FizzSurvey.ID].steps_done = FizzSurvey.new().stages()
	farm.side_state[FizzSurvey.ID].merge({"stage": "chosen", "pick": "four"}, true)


## Slice 1032: Dell and Bruno have been timed.
static func _before_stand_up(farm: Node) -> void:
	_before_ten_swings(farm)
	_done(farm, TenSwingsQuest.ID)
	farm.quest_state[TenSwingsQuest.ID].steps_done = TenSwingsQuest.new().stages()
	farm.side_state[TenSwingsQuest.ID].merge({"stage": "done"}, true)
	farm.lab_xp = maxi(farm.lab_xp, farm.xp_for_level(18))


static func _before_gus_waits(farm: Node) -> void:
	_before_stand_up(farm)
	_done(farm, StandUpQuest.ID)
	farm.quest_state[StandUpQuest.ID].steps_done = StandUpQuest.new().stages()
	farm.side_state[StandUpQuest.ID].merge({"stage": "done", "value": 9.0}, true)
	farm.lab_xp = maxi(farm.lab_xp, farm.xp_for_level(24))


static func _before_fifteen_swings(farm: Node) -> void:
	_before_gus_waits(farm)
	_done(farm, GusWaitsQuest.ID)
	farm.quest_state[GusWaitsQuest.ID].steps_done = GusWaitsQuest.new().stages()
	farm.side_state[GusWaitsQuest.ID].merge({"stage": "done"}, true)
	farm.lab_xp = maxi(farm.lab_xp, farm.xp_for_level(30))


static func _before_opening_night(farm: Node) -> void:
	_before_fifteen_swings(farm)
	_done(farm, FifteenSwingsQuest.ID)
	farm.quest_state[FifteenSwingsQuest.ID].steps_done = FifteenSwingsQuest.new().stages()
	farm.side_state[FifteenSwingsQuest.ID].merge({"stage": "done"}, true)
	farm.lab_xp = maxi(farm.lab_xp, farm.xp_for_level(34))


static func _before_river_speed(farm: Node) -> void:
	_done(farm, "in_equals_out")
	farm.lab_xp = maxi(farm.lab_xp, farm.xp_for_level(22))


static func _before_rick_level(farm: Node) -> void:
	_done(farm, "bucket_and_stopwatch")
	farm.lab_xp = farm.xp_for_level(14)


static func _before_bertram_beans(farm: Node) -> void:
	_done(farm, "everything_is_lovely")
	_done(farm, "the_meter_that_cant_shout")
	farm.lab_xp = farm.xp_for_level(27)


static func _before_desmond_tokens(farm: Node) -> void:
	_before_the_shadows_edge(farm)
	_done(farm, "the_shadows_edge")
	farm.umbra_state.stage = "centered"
	farm.lab_xp = farm.xp_for_level(38)


func _cases() -> Array:
	return [
		["west_lot", _before_west, "vote_stage", ""],
		["south_lot", _before_south, "vote_stage", ""],
		["east_lot", _before_east, "vote_stage", ""],
		["far_south_lot", _before_far_south, "vote_stage", ""],
		["geralds_thirty", _before_peas, "vote_stage", "settled"],
		["the_hill_breathes", _before_hill, "vote_stage", "settled"],
		["free_trip", _before_hullabaloo, "hullabaloo_stage", "offered"],
		["eight_months_late", _before_birthday, "bridge_stage", "relieved"],
		["twelve_hundred_tall", _before_tower, "knob_stage", "chosen"],
		["nine_out_of_ten", _before_survey, "knob_stage", "chosen"],
		["weighing_asterisk", _before_weighing, "knob_stage", "chosen"],
		["the_goat_ate_the_small_print", _before_goat, "knob_stage", "chosen"],
		[KnobCase.QUEST_ID, _before_knob, "knob_stage", ""],
		[LoudCase.QUEST_ID, _before_loud, "loud_stage", ""],
		["what_the_hygrometer_said", _before_hygro, "hygro_stage"],
		["calibrating_chet", _before_chet, "chet_stage"],
		["three_shifts_as_chet", _before_hut, "hut_stage"],
		["r1_reads_light", _before_old_std, "old_std_stage"],
		# Slice 408 has no *_quests() of its own: the quest engine offers it, and its stage is "" until hello.
		[SecondCase.QUEST_ID, _before_second, "second_stage", ""],
		# Slice 453 the same: its stage is "" until the scope is lent.
		[BreakfastCase.QUEST_ID, _before_star, "breakfast_stage", ""],
		[StarCase.QUEST_ID, _before_star, "star_stage", ""],
		[PingCase.QUEST_ID, _before_rings, "ping_stage", ""],
		# Slice 456 the same: its stage is "" until Ballast hands over a page.
		[LiarCase.QUEST_ID, _before_liar, "liar_stage", ""],
		# Slice 459: one of the clutch has grown up, and the morning has not come yet.
		["standard_bearer", _before_line, "line_stage", "raised"],
		# Slice 460 the same: its stage is "" until somebody answers the radio.
		[NanaCase.QUEST_ID, _before_nana, "nana_stage", ""],
		# Slice 462: asked for the first time, nobody has been in the cave.
		[EchoCase.QUEST_ID, _before_cave, "echo_stage", "door"],
		# Slice 473 is the last quest from Ondine, offered after the cave is complete.
		[SomewhereCase.QUEST_ID, _before_somewhere, "somewhere_stage", ""],
		# Slice 483: the lake's first two, by lab level. The lake may be at any mark when they come.
		["pucker_up", _before_pucker, "pucker_stage", "none"],
		["ten_times_sourer", _before_ten, "pucker_stage", "q1"],
		["the_stone_that_quit", _before_stone, "pucker_stage", "q2"],
		["how_much_lake", _before_lake, "pucker_stage", "q3"],
		["one_drop_at_a_time", _before_drop, "pucker_stage", "q4"],
		["fan_nine", _before_fan, "pucker_stage", "q5"],
		# Slice 534: by lab level, and then by the first of the two.
		["bring_a_poncho", _before_poncho, "umbra_stage", ""],
		["blink", _before_blink, "umbra_stage", "viewed"],
		["stand_in_a_line", _before_stand_in_a_line, "umbra_stage", "blinked"],
		["the_shadows_edge", _before_the_shadows_edge, "umbra_stage", "timed"],
		["the_wrong_side_of_the_moon", _before_widest, "umbra_stage", "centered"],
		["dark", _before_dark, "umbra_stage", "sided"],
		[ElevatorQuests.QUEST_ID, _before_going_up, "elevator_stage", ""],
		["floor_by_floor", _before_floor, "elevator_stage", "running"],
		[ElevatorBottom.QUEST_ID, _before_someone, "elevator_stage", "ordered"],
		[ElevatorSwap.QUEST_ID, _before_tenants, "elevator_stage", "measured"],
		# Slice 537
		[ElevatorMissing.QUEST_ID, _before_missing, "elevator_stage", "agreed"],
		[ElevatorTop.QUEST_ID, _before_top, "elevator_stage", "counted"],
		[PenhallowDoubleNine.ID, _before_double_nine, "elevator_stage", "counted"],
		[PenhallowWindowJam.ID, _before_window_jam, "elevator_stage", "counted"],
		[UpshawStoolMark.ID, _before_stool_mark, "elevator_stage", "top"],
		["opening_day", _before_opening, "pucker_stage", "q6"],
		["a_small_cloud", _before_cloud, "maybe_yard_stage", "open"],
		["the_tray_that_stood_still", _before_tray, "maybe_yard_stage", "open"],
		["soup_for_a_spider", _before_soup, "maybe_yard_stage", "open"],
		["seven_watches", _before_watches, "beds_stage", "settled"],
		["soup_for_two", _before_supper, "hut_stage", "done"],
		["colder_said_the_robot", _before_colder, "somewhere_stage", "done"],
		["the_honest_dipstick", _before_dipstick, "barrel_stage", "capped"],
		["nana_says_its_in_tune", _before_tune, "somewhere_stage", "done"],
		["the_well_that_wandered", _before_patch, "barrel_stage", "capped"],
		["the_wrong_green_stone", _before_wrong_stone, "chet_stage"],
		["pims_big_tunnel", _before_pim_map, "somewhere_stage", "done"],
		["the_frostline_clock", _before_frostline, "bridge_stage", "relieved"],
		["a_hands_width", _before_rope, "somewhere_stage", "done"],
		["thousand_year_glow", _before_glow, "knob_stage", "chosen"],
		["gerald_underground", _before_gerald, "vote_stage", "settled"],
		["sorry_bolt", _before_bolt, "vote_stage", "settled"],
		["which_winter", _before_winter, "beds_stage", "settled"],
		["warm_for_six_hours", _before_warmer, "knob_stage", "chosen"],
		["how_thick_is_the_ice", _before_ice_echo, "somewhere_stage", "done"],
		["a_lamp_for_one_pea", _before_lamp, "vote_stage", "settled"],
		["nana_was_not_speeding", _before_ticket, "echo_stage", "done"],
		["mind_the_net", _before_circus, "vote_stage", ""],
		["thank_you_bed_114", _before_hill, "groundfall_stage", "landed"],
		["nearest_the_peg", _before_peg, "groundfall_stage", "landed"],
		["posy_waved_at_a_cloud", _before_posy_wave, "groundfall_stage", "landed"],
		["room_for_everyone", _before_blanket, "groundfall_stage", "landed"],
		["who_pulls_harder", _before_tug, "groundfall_stage", "landed"],
		["nobody_slides", _before_slide, "groundfall_stage", "landed"],
		["how_far_the_snail_went", _before_snail, "groundfall_stage", "landed"],
		["catch_the_stick", _before_stick, "groundfall_stage", "landed"],
		["eleven_hooks", _before_hooks, "vote_stage", ""],
		["green_hats", _before_hats, "vote_stage", ""],
		["the_tank_that_wasnt_leaking", _before_peas, "groundfall_stage", "landed"],
		["the_soup_is_never_hot", _before_silver, "quiet_stage", "alarm_set"],
		["six_minutes_for_the_mail", _before_silver, "quiet_stage", "alarm_set"],
		["wendells_ruler", _before_ruler, "sticks_stage", "greeted"],
		["bird_in_the_wall", _before_bird, "sticks_stage", "greeted"],
		["twenty_bricks", _before_bricks, "lab_xp", 0],
		["dados_picture_wall", _before_pictures, "lab_xp", 0],
		["ten_swings", _before_ten_swings, "vote_stage", ""],
		["stand_up", _before_stand_up, "vote_stage", ""],
		["gus_learns_to_wait", _before_gus_waits, "vote_stage", ""],
		["fifteen_swings", _before_fifteen_swings, "vote_stage", ""],
		["opening_night", _before_opening_night, "vote_stage", ""],
		["how_many_beetles", _before_beetles, "vote_stage", ""],
		["the_flapping_umbrellas", _before_umbrellas, "vote_stage", ""],
		["four_times_the_boot_washer", _before_washer, "vote_stage", ""],
		["how_fast_is_the_river", _before_river_speed, "vote_stage", ""],
		["one_button_for_everything", _before_button, "vote_stage", ""],
		["sunshine_for_lunch", _before_sunshine, "vote_stage", ""],
		["tea_trolley_falls_over", _before_trolley, "vote_stage", ""],
		["dancing_teacups", _before_teacups, "vote_stage", ""],
		["who_was_here_last_night", _before_night_visitor, "vote_stage", ""],
		[RickLevelQuest.ID, _before_rick_level, "vote_stage", ""],
		[BertramBeansQuest.ID, _before_bertram_beans, "vote_stage", ""],
		[DesmondTokensQuest.ID, _before_desmond_tokens, "umbra_stage", "centered"],
	]


func _farm() -> Node:
	var farm: Node = GameStateScript.new()
	farm._set_up_farm(77)
	return farm


func _open(farm: Node) -> Array[String]:
	var out: Array[String] = []
	for id: String in farm.quest_state:
		if int(farm.quest_state[id]["done"]) < 0:
			out.append(id)
	out.sort()
	return out


## A save of `farm`, as the file holds it.
func _saved(farm: Node) -> Dictionary:
	return bytes_to_var(var_to_bytes(farm.farm_to_dict()))


func _with(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var guest: bool = FarmCommands.guest
	GameClock.elapsed_days = 5.0
	FarmCommands.guest = false
	var out: String = body.call()
	FarmCommands.guest = guest
	GameClock.elapsed_days = elapsed
	return out


func test_a_reload_just_before_the_offer_offers_nothing_early() -> String:
	return _with(func() -> String:
		for entry: Array in _cases():
			var id: String = entry[0]
			var farm: Node = _farm()
			entry[1].call(farm)
			if farm.get(entry[2]) != (entry[3] if entry.size() > 3 else "ready") or farm.quest_state.has(id):
				farm.free()
				return "%s: the setup should be ready and not yet offered (stage %s)." % [id, farm.get(entry[2])]
			farm.quests_known.assign(QuestEngine.all_ids())
			var open_before: Array[String] = _open(farm)
			var loaded: Node = _farm()
			var why: String = loaded.farm_from_dict(_saved(farm))
			if why == "":
				loaded.update_quests_on_load()
			var out: String = why
			if out == "" and (loaded.quest_state.has(id) or _open(loaded) != open_before):
				out = "%s: the load offered something. Open now: %s, before: %s." % [id, _open(loaded), open_before]
			farm.free()
			loaded.free()
			if out != "":
				return out
		return "")


func test_the_quest_still_comes_at_its_morning_after_a_reload() -> String:
	return _with(func() -> String:
		for entry: Array in _cases():
			var id: String = entry[0]
			var farm: Node = _farm()
			entry[1].call(farm)
			farm.quests_known.assign(QuestEngine.all_ids())
			var loaded: Node = _farm()
			var why: String = loaded.farm_from_dict(_saved(farm))
			if why == "":
				loaded.update_quests_on_load()
			# A farm in its first week gets its new quests one a morning (slice 1270), and this one has a lot waiting.
			for _day: int in 60:
				if loaded.quest_state.has(id):
					break
				GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
				loaded._on_day_started(GameClock.get_day_index())
			var out: String = why
			if out == "" and not loaded.quest_state.has(id):
				out = "%s never came after the reload." % id
			farm.free()
			loaded.free()
			GameClock.elapsed_days = 5.0
			if out != "":
				return out
		return "")


func test_a_save_that_never_knew_the_quest_is_offered_it_on_load() -> String:
	return _with(func() -> String:
		for entry: Array in _cases():
			var id: String = entry[0]
			var farm: Node = _farm()
			entry[1].call(farm)
			farm.quests_known.assign(QuestEngine.all_ids())
			var saved: Dictionary = _saved(farm)
			(saved["quests_known"] as Array).erase(id)
			var loaded: Node = _farm()
			var why: String = loaded.farm_from_dict(saved)
			if why == "":
				loaded.update_quests_on_load()
			var out: String = why
			if out == "" and not loaded.quest_state.has(id):
				out = "%s should be offered to a save that never knew it." % id
			farm.free()
			loaded.free()
			if out != "":
				return out
		return "")


func test_a_guest_taking_the_shared_farm_is_offered_and_changes_nothing() -> String:
	return _with(func() -> String:
		for entry: Array in _cases():
			var id: String = entry[0]
			var host: Node = _farm()
			entry[1].call(host)
			host.quests_known.assign(QuestEngine.all_ids())
			var saved: Dictionary = _saved(host)
			FarmCommands.guest = true
			var guest: Node = _farm()
			var why: String = guest.farm_from_dict(saved)
			var out: String = why
			if out == "" and (guest.quest_state != saved["quest_state"] or guest.quest_state.has(id)):
				out = "%s: a guest's copy is the host's, not its own look." % id
			FarmCommands.guest = false
			host.free()
			guest.free()
			if out != "":
				return out
		return "")
