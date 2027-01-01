extends RefCounted
## Slice 1161. The chapter quests, each walked by the host while the other player is always one page behind.

const Late := preload("res://tests/late_walk.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SKIP: int = MinigameScore.SKIPPED


static func _case(named: String) -> RefCounted:
	return load("res://tests/test_%s.gd" % named).new()


static func _rows(action: StringName, each: Array) -> Array:
	return each.map(func(one: Variant) -> Array: return [action, one if one is Array else [one]])


## `named` is the test that knows how to set the quest up, `body` gives the farm, the walkers and that test to play.
func _on(named: String, body: Callable) -> String:
	var case: RefCounted = _case(named)
	if case.has_method("_with_farm"):
		return case._with_farm(body.bind(case) if body.get_argument_count() == 3 else func(farm: Node) -> String: return body.call(farm, case))
	return case._first._with_farm(body.bind(case))


# --- The first chapters ---------------------------------------------------------------

func test_what_the_hygrometer_said() -> String:
	return _on("hygrometer_case", func(farm: Node, case: RefCounted) -> String:
		case.moved_in(farm)
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		return Late.play(farm, case.STEPS))


func test_give_or_take() -> String:
	return _on("chet_case", func(farm: Node, case: RefCounted) -> String:
		case.open_call(farm)
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		return Late.play(farm, case.STEPS.slice(0, 7) + [
			["chet_measure", [], [["chet_measure", []], ["chet_judge", ["unsure"]], ["chet_judge", ["no"]], ["chet_judge", ["yes"]]]],
			["chet_notch", [], [["chet_notch", []], ["chet_judge", ["no"]], ["chet_judge", ["unsure"]], ["chet_judge", ["yes"]]]],
			["chet_judge", ["yes"], [["chet_judge", ["yes"]], ["chet_judge", ["no"]]]]]))


func test_r_one_reads_light() -> String:
	return _on("old_standards", func(farm: Node, case: RefCounted) -> String:
		case.found(farm)
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		var steps: Array = [["old_std_hear", []]]
		for item: String in OldStandards.ITEMS:
			steps += [["old_std_run", [item, "a"]], ["old_std_run", [item, "b"]],
				func() -> Array: return ["old_std_call", [item, case.truth(farm, item)], [["old_std_call", [item, case.truth(farm, item)]], ["old_std_call", [item, case.OTHER[case.truth(farm, item)]]]]]]
		return Late.play(farm, steps))


func test_the_claim() -> String:
	return _on("claim_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		var at := func(where: Vector2) -> Callable: return func() -> void: case._walk(walkers, HOST, where)
		var shoot := func(i: int) -> Callable: return func() -> void: case._park(farm, walkers, HOST, case._spots(case._seam(farm))[i])
		case._walk(walkers, HOST, ClaimCase.ROZ_AT)
		farm.talk_to_npc("roz", HOST)
		return Late.play(farm, [at.call(ClaimCase.PUDDLE_AT), ["claim_scoop", []], at.call(ClaimCase.BOARD_AT),
			["claim_hook", ["empty"]], ["claim_hook", ["tin"]], func() -> Array: return ["claim_weigh", [case._right(farm)]],
			shoot.call(0), ["claim_survey", []], shoot.call(1), ["claim_survey", []],
			func() -> void: case._walk(walkers, HOST, ClaimCase.crossing(farm.claim_state.lines)), ["claim_plant", []]]))


func test_the_drill() -> String:
	return _on("well_rig", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		farm.owned_standards[case.WD1] = 0
		case._walk(walkers, HOST, case._stake(farm))
		var steps: Array = [["well_setup", []], func() -> void: case._walk(walkers, HOST, Vector2(farm.well_state.site[0], farm.well_state.site[1])),
			["well_bolt", []], ["well_reset", [0, 0, 0]], ["well_check", []], ["well_trim", []]]
		var push := func() -> Array:
			var seen: Dictionary = farm.well_state
			return ["well_push", [seen.valve, seen.pipes, seen.depth]]
		steps += [func() -> Array: return ["well_valve", [case._valve_near(farm, 120.0)]], ["well_listen", []], push, ["well_pipe", []]]
		steps += [func() -> Array: return ["well_valve", [case._valve_near(farm, 120.0)]], push, ["well_pipe", []]]
		return Late.play(farm, steps))


func test_first_barrel() -> String:
	return _on("barrel_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		var seen := func() -> Array:
			var state: Dictionary = farm.barrel_state
			return [state.reads, state.span, state.weight, state.pumping]
		var press := func(action: StringName, args: Array) -> Callable: return func() -> Array: return [action, args + seen.call()]
		case._well(farm, walkers)
		farm.well_pipe(HOST)
		return Late.play(farm, [["barrel_setup", []], press.call(&"barrel_weight", [true]),
			func() -> Array: return ["barrel_span", [farm.barrel_state.span + roundi(50.0 - farm.barrel_state.weight_reads)] + seen.call()],
			press.call(&"barrel_weight", [false]), press.call(&"barrel_pump", [true]), ["barrel_wait", []], ["barrel_wait", []], ["barrel_wait", []],
			func() -> void:
				for hour: int in 12:
					if farm.barrel_state.pumping:
						farm.barrel_wait(),
			press.call(&"barrel_sell", [])]))


## The dial climbs between what the guest sees and the press. A lone press counts all the same, its twin does not.
func test_the_pump_runs_on_while_a_guest_presses() -> String:
	return _on("barrel_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._well(farm, walkers)
		farm.well_pipe(HOST)
		farm.barrel_setup()
		farm.barrel_pump(true)
		var faults: PackedStringArray = []
		for action: StringName in [&"barrel_wait", &"barrel_pump"]:
			var state: Dictionary = farm.barrel_state
			var sent: Array = [] if action == &"barrel_wait" else [false, state.reads, state.span, state.weight, state.pumping]
			var held: Node = FarmCommands.state
			FarmCommands.state = farm
			var sheet: Array = FarmCommands.with_stage(action, sent)
			FarmCommands.state = held
			var reads: float = state.reads
			while state.reads == reads and state.pumping:
				BarrelCase.fill(farm, 0.001)
			if not state.pumping or state.reads == reads:
				faults.append("The dial did not climb before %s." % action)
			# The host hands on the guest's press, and then the same one again.
			faults.append(Late.play(farm, [func() -> String:
				Late.stand_with_host(farm)
				var said: Dictionary = FarmCommands.execute(Late.GUEST, action, sheet)
				if not said.ok:
					return "A lone %s was told %s." % [action, said]
				var before: Dictionary = Late.all(farm)
				said = FarmCommands.execute(Late.GUEST, action, sheet)
				return "" if not said.ok and Late.word(said) != "" and Late.change(before, Late.all(farm)) == "" else "A second %s was told %s." % [action, said]]))
		return "\n".join(faults).strip_edges())


func test_short_measure() -> String:
	return _on("short_case", func(farm: Node, _walkers: Node, _short: RefCounted) -> String:
		return Late.play(farm, [["short_hear", []]] + _rows("short_weigh", [["own", "check"], ["own", "half"], ["bnh", "half"], ["own", "full"], ["bnh", "full"]])
			+ [["short_read", []], ["short_name", ["percent"], [["short_name", ["percent"]], ["short_name", ["fixed"]]]], ["short_settle", ["quiet"], [["short_settle", ["quiet"]], ["short_settle", ["paper"]]]]]))


# --- The ring camps -------------------------------------------------------------------

func test_bad_air_good_ground() -> String:
	return _on("groundfall", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._called(farm, walkers)
		return Late.play(farm, _rows("groundfall_step", ["meet", "shelter", "zero", "span"]) + [
			["groundfall_answer", ["fit", "gain", 0], [["groundfall_answer", ["fit", "gain", 0]], ["groundfall_answer", ["fit", "offset", 0]]]],
			["groundfall_step", ["here"]], ["groundfall_step", ["card"]], ["groundfall_answer", ["why", "pressure"]], ["groundfall_step", ["sign"]]]))


func test_the_wall_says_53() -> String:
	return _on("ring_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._called(farm, walkers)
		return Late.play(farm, case.PLAY.map(func(row: Array) -> Array: return ["ring_step", row[0]] if row[0].size() == 1 else ["ring_answer", row[0]])))


func test_the_vote() -> String:
	return _on("vote_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._called(farm, walkers)
		return Late.play(farm, [["vote_step", ["quade"]], ["vote_step", ["dov"]], ["vote_choose", ["stay"]], func() -> void: case.at(case.DAY + 1), ["vote_step", ["meet"]]]))


func test_something_knocks_back() -> String:
	return _on("sticks", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._called(farm, walkers)
		return Late.play(farm, [["sticks_step", ["knock"]], func() -> void: case._down(walkers)] + _rows("sticks_step", ["wipe", "meet", "read", "say_long"])))


func test_the_bridge_that_does_not_fit() -> String:
	return _on("bridge", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._called(farm, walkers)
		var at := func() -> void: case._at(farm, walkers)
		return Late.play(farm, _rows("bridge_step", case.TABLE) + [at, ["bridge_answer", ["cause", "temperature"]], at,
			["bridge_answer", ["span", "", 24000], [["bridge_answer", ["span", "", 24000]], ["bridge_answer", ["span", "", 23000]]]],
			func() -> void:
				farm.quest_state[BridgeCase.CHOICE_QUEST] = case._entry()
				case._at(farm, walkers),
			["bridge_step", ["hear_b"]], ["bridge_step", ["hear_s"]], ["bridge_choose", ["bar"]]]))


func test_the_quiet_house() -> String:
	return _on("quiet_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._invited(farm, walkers)
		var steps: Array = _rows("quiet_step", case.VISIT) + [func() -> void: farm.quest_state[QuietCase.METER_QUEST] = case._entry([], -1)]
		for job: String in case.METER:
			steps.append(["quiet_answer", [job, case.RIGHT[job]]] if case.RIGHT.has(job) else ["quiet_step", [job]])
		return Late.play(farm, steps))


func test_door_grease() -> String:
	return _on("door_grease", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._asked(farm, walkers)
		var step := func(action: StringName, args: Array = []) -> Callable:
			return func() -> Array: return [action, args + [int(farm.door_state.get("step", 0))]]
		return Late.play(farm, [func() -> void: DoorGrease.hold(farm, HOST, 0.1, -1, case._dice(1)), step.call("door_grease"),
			func() -> void: DoorGrease.hold(farm, HOST, 4.0, -1, case._dice(2)), step.call("door_wipe"),
			step.call("door_hold", [4.0]), step.call("door_grease"), step.call("door_hold", [4.0])]))


# --- The signal from somewhere --------------------------------------------------------

## A late test is one more free reading of the same thing.
func test_maybe() -> String:
	return _on("maybe_case", func(farm: Node, _commands: Node, case: RefCounted) -> String:
		var story: Dictionary = MaybeCase.episode(case.AIR)
		var retest: String = story.retest.test
		var right: String = case._right(story, "fixes")
		var steps: Array = [["maybe_open", [case.AIR]]] + _rows("maybe_hear", story.witnesses.map(func(row: Dictionary) -> String: return row.id))
		steps += _rows("maybe_read", story.needs.day_parts.keys())
		steps += [["maybe_tea", []]] + _rows("maybe_read", story.needs.day_parts.keys())
		steps += [["maybe_name_cause", [case._right(story, "causes")]], ["maybe_fix", [right], [["maybe_fix", [right]], ["maybe_read", [retest]]]], ["maybe_read", [retest]]]
		return Late.play(farm, steps, ["maybe_read"]))


func test_nana_at_large_by_the_park() -> String:
	return _nana("park")


func test_nana_at_large_by_the_road() -> String:
	return _nana("chase")


## Past the shortest row it could be, one listen too many sends her off.
func test_a_late_listen_does_not_send_nana_off() -> String:
	return _on("nana_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._ask_for_it(farm)
		case._here(farm, walkers)
		farm.nana_call()
		case._here(farm, walkers)
		farm.nana_choose("park")
		case._here(farm, walkers)
		while case._book(farm).reads.size() < NanaCase.ROW_MIN - NanaCase.STITCH_PINGS:
			farm.nana_listen()
		return Late.play(farm, [["nana_listen", []]]))


## The same wrong answer from both players costs its quarter of an hour once.
func test_a_wrong_answer_to_nana_costs_once() -> String:
	return _on("nana_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._ask_for_it(farm)
		var here := func() -> void: case._here(farm, walkers)
		var steps: Array = [here, ["nana_call", []], here]
		var chase: Dictionary = {}
		var fork := func() -> void: chase.assign(farm.second_state.duplicate(true))
		var why: String = Late.play(farm, steps + [fork, ["nana_choose", ["park"]], here, ["nana_listen", []], ["nana_fix", []]], ["nana_listen"])
		if why != "" or int(case._book(farm).tries) != 1:
			return "By the park: %s %s" % [why, case._book(farm)]
		farm.second_state = chase
		why = Late.play(farm, [here, ["nana_choose", ["chase"]], here, ["nana_listen", []], func() -> Array: return ["nana_aim", [0, case._circle(farm)]]])
		return "" if why == "" and int(case._book(farm).tries) == 1 else "By the road: %s %s" % [why, case._book(farm)])


func _nana(road: String) -> String:
	return _on("nana_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._ask_for_it(farm)
		var here := func() -> void: case._here(farm, walkers)
		var steps: Array = [here, ["nana_call", []], here, ["nana_choose", [road]], here]
		if road == "park":
			for _i: int in NanaCase.park_min() / NanaCase.STITCH_PINGS:
				steps.append(["nana_listen", []])
			# Both may listen: each time is three stitches more, and free.
			return Late.play(farm, steps + [["nana_fix", []], here, ["nana_look", []]], ["nana_listen"])
		for _i: int in NanaCase.FIXES:
			steps += [["nana_listen", []], func() -> Array:
				var ahead: int = NanaCase.right_ahead(int(case._book(farm).gone))
				return ["nana_aim", [ahead, case._circle(farm)], [["nana_aim", [ahead, case._circle(farm)]], ["nana_listen", []]]], here, ["nana_look", []], here]
		return Late.play(farm, steps + [["nana_look", []]]))


func test_the_singing_cave() -> String:
	return _case("echo_case")._with_cave(func(farm: Node, walkers: Node) -> String:
		var case: RefCounted = _case("echo_case")
		var nook: int = int(EchoCase.ensure_secret(farm).home)
		var steps: Array = []
		for stone: int in EchoCase.STONES:
			steps += [func() -> void: case._at(walkers, SingingCave.STONES[stone]), ["echo_listen", [stone]], ["echo_mark", [stone, case._right(nook)[stone]]]]
		return Late.play(farm, steps + [func() -> void: case._at(walkers, SingingCave.front(nook)), ["echo_look", [nook], [["echo_look", [nook]], ["echo_look", [(nook + 1) % EchoCase.STONES]]]],
			["echo_tea", []], func() -> void: case._walk(walkers, EchoCase.NANA_AT), ["echo_home", []]]))


## The clock is asked as often as anybody likes: it costs nothing and is one more number on the page.
func test_who_is_lying_about_time() -> String:
	return _on("second_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._ask_for_it(farm)
		var steps: Array = []
		for crew: String in SecondCase.CREW:
			steps += [func() -> void: case._to(walkers, crew), ["second_meet", [crew]]]
		return Late.play(farm, steps + [func() -> void: case._to(walkers, SecondCase.CLOCK_KEEPER), ["second_ask", ["tick"]], ["second_ask", ["tick"]], ["second_ask", ["tick"]],
			["second_ask", ["tick"]], ["second_ask", ["tick"]], ["second_ask", ["ping"]], ["second_ask", ["summary"]],
			["second_answer", ["half"], [["second_answer", ["half"]], ["second_answer", ["none"]]]]], ["second_ask"]))


## A late sight is a second sight of the same star. It costs nothing, and each side takes two.
func test_the_stars() -> String:
	return _on("star_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._ask_for_it(farm)
		GameClock.elapsed_days = case._night(farm)
		var steps: Array = [func() -> void: case._to(walkers, "ship"), ["star_borrow", []]]
		for row: Array in case.ALL:
			steps += [func() -> void: case._to(walkers, row[0]), ["star_sight", [row[1]]]]
		return Late.play(farm, steps + [["star_answer", ["pairs"], [["star_answer", ["pairs"]], ["star_answer", ["split"]], ["star_answer", ["east"]]]]], ["star_sight"]))


## A late post goes up where its own player stands, and any post can be moved for nothing.
func test_the_ping() -> String:
	return _on("ping_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._ask_for_it(farm)
		var posts := func() -> Array: return PingCase.of(farm.second_state).posts
		var steps: Array = [func() -> void: case._walk(walkers, PingCase.CASE_AT), ["ping_borrow", []]]
		for at: Vector2 in case.CORNERS.slice(0, 3):
			steps += [func() -> void: case._walk(walkers, at), ["ping_post", [PingCase.NEXT]]]
		return Late.play(farm, steps + [func() -> Array: return ["ping_knob", [case._best_knob(posts.call())]],
			func() -> Array:
				var at: Vector2 = PingCase.crossing(posts.call(), case._best_knob(posts.call())).at
				return ["ping_mark", [at.x, at.y]],
			func() -> void: case._walk(walkers, PingCase._at(PingCase.of(farm.second_state).mark) + Vector2(1.0, 0.5)), ["ping_look", []], ["ping_note", []]], ["ping_post"]))


## A late reading is one more reading of the same level. It costs nothing.
func test_the_liar() -> String:
	return _on("liar_case", func(farm: Node, _walkers: Node, case: RefCounted) -> String:
		case._ask_for_it(farm)
		return Late.play(farm, [["liar_take", []], func() -> Array: return ["liar_count", [case._counted(farm)], [["liar_count", [case._counted(farm)]], ["liar_count", [case._counted(farm) + 3]]]],
			["liar_read", []], ["liar_read", []], ["liar_read", []], ["liar_read", []], ["liar_read", []], ["liar_read", []],
			func() -> Array: return ["liar_factor", [case._dialled(farm)], [["liar_factor", [case._dialled(farm)]], ["liar_factor", [1.0]], ["liar_read", []]]],
			["liar_ask", []], ["liar_choose", ["now"]]], ["liar_read"]))


func test_somewhere() -> String:
	return _on("somewhere_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._ask_for_it(farm)
		var steps: Array = [["somewhere_talk", []]]
		for part: String in SomewhereCase.PARTS:
			steps += [func() -> void: case._walk(walkers, SomewhereCase.spot_at(SomewhereCase.WHO[part])), ["somewhere_collect", [part]]]
		var at := func(who: String) -> Callable: return func() -> void: case._walk(walkers, SomewhereCase.spot_at(who))
		return Late.play(farm, steps + [at.call("ondine"), ["somewhere_total", [case._answer()], [["somewhere_total", [case._answer()]], ["somewhere_total", [1.0]]]],
			["somewhere_improve", ["stars"]], at.call("stone"), ["somewhere_stone", []], at.call("ondine"), ["somewhere_choose", ["go"]]]))


## Which answer is marked is not part of this: nothing is spent until somebody digs, and either player may move the mark.
func test_the_survey() -> String:
	return _on("survey_case", func(farm: Node, walkers: Node, case: RefCounted) -> String:
		case._ask_for_it(farm)
		var steps: Array = []
		for pin: int in SurveyCase.FLAGGED:
			steps += [func() -> void: case._walk(walkers, SurveyCase.cross_at(pin)), ["survey_sight", []]]
		return Late.play(farm, steps + [func() -> void: case._walk(walkers, SurveyCase.pin_spot(SurveyCase.sight_of(farm.survey_state, SurveyCase.ROZ_PIN))), ["survey_look", []],
			func() -> void: case._walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED)), ["survey_leave_out", [SurveyCase.ROZ_PIN, true]],
			["survey_answer", [SurveyCase.RIGHT_KIND]],
			func() -> void: case._walk(walkers, SurveyCase._v(farm.survey_state.answer.at)), ["survey_dig", []]]))


# --- Hullabaloo -----------------------------------------------------------------------

func test_breakfast_at_sunset() -> String:
	return _case("star_case")._with_farm(func(farm: Node, walkers: Node) -> String:
		var case: RefCounted = _case("breakfast")
		case.offer(farm)
		var day: float = BreakfastCase.shortfall()
		return Late.play(farm, [func() -> void: case._stars._walk(walkers, SecondCase.spot("ondine")), ["breakfast_talk", [""]],
			func() -> void: case._stars._walk(walkers, SecondCase.spot("pim")), ["breakfast_read", ["offered"]], ["breakfast_read", ["read_one"]],
			["breakfast_answer", [day, 12.0], [["breakfast_answer", [day, 12.0]], ["breakfast_answer", [1.0, 2.0]]]]]))


func test_the_claim_duel() -> String:
	return _case("loud_case")._with(func(farm: Node, who: String) -> String:
		var case: RefCounted = _case("loud_case")
		case.offer(farm)
		var near := func(is_near: bool) -> Callable: return func() -> void: case.stand(farm, who, is_near)
		return Late.play(farm, [near.call(true), ["loud_lend", []], ["loud_correct", [LoudCase.correction()], [["loud_correct", [LoudCase.correction()]], ["loud_correct", [2.0]]]],
			["loud_level", [LoudCase.real_near()], [["loud_level", [LoudCase.real_near()]], ["loud_level", [1.0]]]],
			["loud_power", [LoudCase.times()], [["loud_power", [LoudCase.times()]], ["loud_power", [4]]]], near.call(false),
			["loud_crowd", [LoudCase.real_far()], [["loud_crowd", [LoudCase.real_far()]], ["loud_crowd", [1.0]]]], ["loud_show", []]]))


func test_the_knob() -> String:
	return _case("loud_case")._with(func(farm: Node, who: String) -> String:
		var case: RefCounted = _case("knob_case")
		case.offer(farm)
		var six: int = KnobCase.label_at(6)
		return Late.play(farm, [["knob_start", []], func() -> void: case.window(farm, who)] + _rows("knob_read", [4, 2, 3, 5, 1]) + [
			["knob_predict", [float(six)], [["knob_predict", [float(six)]], ["knob_predict", [1.0]]]],
			["knob_label", [six * 2.0], [["knob_label", [six * 2.0]], ["knob_label", [7.0]]]],
			["knob_log", [KnobCase.old_position()], [["knob_log", [KnobCase.old_position()]], ["knob_log", [6]]]], ["knob_turn", []]]))
