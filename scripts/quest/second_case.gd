class_name SecondCase
extends RefCounted
## Wrong Address (slice 408), part 1 of The Second Opinion. The Quills' ship comes down 40 m
## due east of the colony's datum, which is where the colony's own papers say the colony is.
## The easy answer is that the ship's clock is out, since a clock error turns into a distance
## east or west. The player takes the clock's raw ticks against the relay's time, takes the
## signal's travel time off, and finds the clock is good to about 2 m. Rules only: QuillShip
## stands the ship and the crew up, ClockUI is the console. The numbers here are
## [PLACEHOLDER]; the lines are in the table.
##
## The host keeps the clock's true error and each tick's scatter (`second_secret`). Everybody
## gets the readings. Nothing here says which of the two, ship or colony, is in the wrong place.

const TABLE: StringName = &"second_opinion"
const QUEST_ID: String = "wrong_address"
const QUESTS: Array[String] = [QUEST_ID]

## The colony's datum, as (x, z) from the middle of the farm: the point its position was
## published for. Slices B and C of this story use the same two spots.
const DATUM := Vector2(0.0, -83.0)
## Where the papers put the datum, so where the ship comes down: 40 m due east of it.
const LANDING: Vector2 = DATUM + SurveyCase.SHIFT

## Who stands by the ship, and where, from the landing spot (+y is south, towards the camera).
const CREW: Array[String] = ["ondine", "pim", "ballast"]
const SPOTS := { "ondine": Vector2(-3.1, 3.5), "ballast": Vector2(0.5, 4.0), "pim": Vector2(3.4, 3.7) }
const CLOCK_KEEPER: String = "ballast"
## The one of the three with a character file: the others only say their lines.
const NPC: String = "ondine"
const REACH_M: float = 2.6

## The ground under the ship goes east at this speed as Mars turns, near enough the equator.
## A clock that is out by one second puts the ship this far east (fast) or west (slow).
const GROUND_M_PER_S: float = 240.0
## The relay's time goes up to an orbiter and down again before the ship hears it.
const ONE_WAY_S: float = 0.114
## What a ping measures: there and back.
const ROUND_TRIP_S: float = 0.228
## One tick's scatter, as one standard deviation, and how many ticks make a fair mean.
const TICK_SCATTER_S: float = 0.01
const TICKS: int = 5
const COVERAGE_K: float = 2.0
const TICK_STEP_S: float = 0.001  # the console reads a tick to 1 ms
## The clock's true error. Fast, and small.
const ERROR_MIN_S: float = 0.0093
const ERROR_MAX_S: float = 0.0099
## The five shown ticks are drawn so their mean, less the one-way time, stays in here: it
## rounds to 0.01 s and to 2 m, and the mean alone rounds to 0.12 s and to 30 m.
const MEAN_MIN_MS: int = 616
const MEAN_MAX_MS: int = 620
const NOISE_MAX_S: float = 0.03

const WRONG_HOURS: float = 0.5
const ASKS: Array[String] = ["summary", "tick", "ping"]
const PICKS: Array[String] = ["summary", "none", "whole", "half"]
const RIGHT_PICK: String = "half"
const STAGES: Array[String] = ["", "met", "ticked", "pinged", "done"]


static func clean() -> Dictionary:
	return { "met": [], "summary": 0.0, "ticks": [], "pinged": false, "miss": "", "tries": 0, "done": false }


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func stage(state: Dictionary) -> String:
	if bool(state.done):
		return "done"
	if (state.met as Array).size() < CREW.size():
		return ""
	if (state.ticks as Array).size() < TICKS:
		return "met"
	return "pinged" if bool(state.pinged) else "ticked"


## Whether Orin has passed the call on: the ship is down from then on.
static func open(farm: Node) -> bool:
	return (farm.quest_state as Dictionary).has(QUEST_ID)


static func spot(who: String) -> Vector2:
	return LANDING + (SPOTS[who] as Vector2)


# --- What only the host knows ---------------------------------------------------

## The clock's true error, and what each of the five ticks adds to it: { error, noise }.
static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:second" % seed_value)
	var error: float = snappedf(rng.randf_range(ERROR_MIN_S, ERROR_MAX_S), 0.0001)
	var raw: Array[float] = []
	var sum: float = 0.0
	for i: int in TICKS:
		raw.append(rng.randfn(0.0, TICK_SCATTER_S))
		sum += raw[i]
	# Five draws seldom scatter by exactly the stated amount. These are brought to it, so
	# the screen's "± 0.01 s for one tick" is true of the ticks on it.
	var spread: float = 0.0
	for i: int in TICKS:
		raw[i] -= sum / TICKS
		spread += raw[i] * raw[i]
	spread = sqrt(spread / (TICKS - 1))
	var shown: Array[int] = []
	var total: int = 0
	for i: int in TICKS:
		var noise: float = raw[i] * TICK_SCATTER_S / spread if spread > 0.0001 else (i - 2) * 0.006
		shown.append(roundi((ONE_WAY_S + error + clampf(noise, -0.025, 0.025)) / TICK_STEP_S))
		total += shown[i]
	# Rounding to the millisecond may move the mean. One tick at a time takes it back.
	var turn: int = 0
	while total < MEAN_MIN_MS or total > MEAN_MAX_MS:
		var step: int = 1 if total < MEAN_MIN_MS else -1
		shown[turn % TICKS] += step
		total += step
		turn += 1
	var noises: Array = []
	for i: int in TICKS:
		noises.append(snappedf(shown[i] * TICK_STEP_S - ONE_WAY_S - error, 0.0001))
	return { "error": error, "noise": noises }


## The host draws it when the ship's console is first asked. A guest never has one.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	if not (farm.second_secret as Dictionary).has("error"):  # A house call may already keep its own in here.
		(farm.second_secret as Dictionary).merge(draw_secret(ClaimCase.host_salted(farm.world_seed)))
	return farm.second_secret


## Host only: what the console shows for tick `index`, 0 to 4. The ship's clock less the
## relay's time as it arrives, so a clock that is exactly right still looks fast by the
## one-way time.
static func tick_of(secret: Dictionary, index: int) -> float:
	return snappedf(float(secret.error) + ONE_WAY_S + float(secret.noise[index]), TICK_STEP_S)


## Host only: what Ballast says when asked how the clock is. Half of what it found.
static func summary_of(secret: Dictionary) -> float:
	return snappedf((float(secret.error) + ONE_WAY_S) / 2.0, 0.01)


# --- The arithmetic -------------------------------------------------------------

static func mean(ticks: Array) -> float:
	var sum: float = 0.0
	for tick: Variant in ticks:
		sum += float(tick)
	return sum / maxf(1.0, ticks.size())


## How far east of its mark a clock error puts the ship, in metres. A fast clock (+) lands
## it east, a slow one (-) west. North and south don't come into it.
static func east_m(error_s: float) -> float:
	return error_s * GROUND_M_PER_S


## The clock error that would move the ship this far east.
static func error_for_m(east: float) -> float:
	return east / GROUND_M_PER_S


## How sure a mean of `count` ticks is, in seconds, at k = 2.
static func expanded_s(count: int) -> float:
	return COVERAGE_K * TICK_SCATTER_S / sqrt(maxf(1.0, count))


## What a pick makes the clock's error, in seconds (+ is fast).
static func worked(state: Dictionary, pick: String) -> float:
	match pick:
		"summary":
			return float(state.summary)
		"whole":
			return mean(state.ticks) - ROUND_TRIP_S
		"half":
			return mean(state.ticks) - ROUND_TRIP_S / 2.0
	return mean(state.ticks)


# --- What everybody may see -----------------------------------------------------

static func _s(value: float, decimals: int = 2) -> String:
	return SP811.number(value, decimals)


static func _m(error_s: float) -> String:
	return SP811.number(absf(east_m(error_s)), 0)


static func _way(error_s: float) -> String:
	return line("way_east" if error_s >= 0.0 else "way_west")


static func tick_line(index: int, tick: float) -> String:
	return line("tick") % [SP811.integer(index + 1), _s(tick, 3)]


## What the console makes of the readings so far.
static func verdict(state: Dictionary) -> String:
	var count: int = (state.ticks as Array).size()
	if bool(state.done):
		var error: float = worked(state, RIGHT_PICK)
		return line("verdict_done") % [_s(error), _s(expanded_s(count)), _m(error), SP811.number(east_m(expanded_s(count)), 0),
			SP811.number(SurveyCase.SHIFT.length(), 0)]
	if str(state.miss) != "":
		return miss_line(state, str(state.miss))
	if count >= TICKS:
		return line("verdict_ticks_pinged" if bool(state.pinged) else "verdict_ticks") % [_s(mean(state.ticks)), _m(mean(state.ticks))]
	if count > 0:
		return line("verdict_few") % [SP811.integer(count), _s(TICK_SCATTER_S), SP811.integer(TICKS)]
	if float(state.summary) > 0.0:
		return line("verdict_summary") % [_s(float(state.summary)), _m(float(state.summary))]
	return line("verdict_none") % [_s(error_for_m(SurveyCase.SHIFT.length())), SP811.number(SurveyCase.SHIFT.length(), 0)]


## Why a wrong pick is wrong, with its own numbers.
static func miss_line(state: Dictionary, pick: String) -> String:
	var error: float = worked(state, pick)
	match pick:
		"summary":
			return line("miss_summary") % [_s(error), _m(error)]
		"whole":
			return line("miss_whole") % [_s(ROUND_TRIP_S, 3), _s(absf(error)), _m(error), _way(error)]
	return line("miss_none") % [_s(error), _m(error)]


## Everything the console draws. It reads only what every player has.
static func view(farm: Node) -> Dictionary:
	var state: Dictionary = farm.second_state
	var ticks: Array[String] = []
	for i: int in (state.ticks as Array).size():
		ticks.append(tick_line(i, float(state.ticks[i])))
	var out: Dictionary = { "stage": stage(state), "ticks": ticks, "verdict": verdict(state), "summary": "", "ping": "",
		"picks": [], "done": bool(state.done), "can_tick": ticks.size() < TICKS and not bool(state.done),
		"can_ping": not bool(state.pinged) and not bool(state.done), "can_summary": float(state.summary) <= 0.0 and not bool(state.done) }
	if float(state.summary) > 0.0:
		out.summary = line("summary_shown") % _s(float(state.summary))
	if bool(state.pinged):
		out.ping = line("ping_shown") % _s(ROUND_TRIP_S, 3)
	if ticks.size() >= TICKS:
		out.mean = line("mean_shown") % [_s(mean(state.ticks), 3), _s(expanded_s(ticks.size()))]
	if not bool(state.done):
		for pick: String in PICKS:
			if pick_problem(state, pick) == "":
				var error: float = worked(state, pick)
				(out.picks as Array).append({ "pick": pick, "text": line("pick_" + pick) % [_s(absf(error)), line("fast" if error >= 0.0 else "slow")] })
	return out


## What E does at `at`, on foot: { second, who, at, verb }, or {}. `second` is "meet" (say
## hello, or hear them again), "talk" (Ondine, once met) or "clock" (the console Ballast
## minds, once everybody is met). The host checks the same reaches again.
static func use_at(state: Dictionary, at: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var nearest: float = INF
	for who: String in CREW:
		var away: float = at.distance_to(spot(who))
		if away > REACH_M or away > nearest:
			continue
		nearest = away
		var use: String = "meet"
		if who == CLOCK_KEEPER and stage(state) not in ["", "done"]:  # once it is settled he just talks
			use = "clock"
		elif who == "ondine" and who in state.met:
			use = "talk"
		var verb: String = line("verb_clock") if use == "clock" else line("verb_meet" if who not in state.met else "verb_again") % line("name_" + who)
		best = { "second": use, "who": who, "at": spot(who), "verb": verb }
	return best


## "" when this player may chat with the captain: she has landed, they have met, and the
## player stands by her on foot.
static func talk_problem(farm: Node, who: String) -> String:
	if who == farm.MANAGER_ID or farm.robots.has(who):
		return line("players_only")
	if not open(farm):
		return line("not_asked")
	if NPC not in farm.second_state.met:
		return line("talk_meet")
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	return "" if at.distance_to(spot(NPC)) <= REACH_M else line("too_far")


## Whether the console is open to somebody standing here.
static func clock_near(state: Dictionary, at: Vector2, slack: float = 0.0) -> bool:
	return stage(state) != "" and at.distance_to(spot(CLOCK_KEEPER)) <= REACH_M + slack


## Who to walk to next, for the hint line: { name, at }, or {}.
static func next_spot(state: Dictionary, from: Vector2) -> Dictionary:
	if bool(state.done):
		return {}
	var best: Dictionary = {}
	for who: String in CREW:
		if who not in state.met and (best.is_empty() or from.distance_to(spot(who)) < from.distance_to(best.at)):
			best = { "name": line("name_" + who), "at": spot(who) }
	return best if not best.is_empty() else { "name": line("clock_name"), "at": spot(CLOCK_KEEPER) }


# --- What a player does ---------------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	if not open(farm):
		return line("not_asked")
	if not ClaimCase.foot_of(farm, who).is_finite():
		return line("on_foot")
	return ""


static func _changed(farm: Node) -> void:
	farm.second_changed.emit()
	if not FarmCommands.guest and QuestEngine.update(farm, farm.players_present(), true, {}, QUESTS):
		farm.quests_changed.emit()


## Says hello to one of the three, or hears them again. With all three met, Orin rings.
static func meet(farm: Node, crew: String, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and crew not in CREW:
		why = line("nobody_here")
	if why == "" and ClaimCase.foot_of(farm, who).distance_to(spot(crew)) > REACH_M:
		why = line("too_far")
	if why != "":
		return _reply(false, why)
	var state: Dictionary = farm.second_state
	if crew in state.met:
		var key: String = crew + ("_done" if bool(state.done) else "_again")
		return _reply(true, line(key))
	(state.met as Array).append(crew)
	if (state.met as Array).size() == CREW.size():
		farm.post_phone(line("orin_clock_1") % SP811.number(GROUND_M_PER_S, 0))
		farm.post_phone(line("orin_clock_2") % [_s(error_for_m(SurveyCase.SHIFT.length())), SP811.number(SurveyCase.SHIFT.length(), 0)])
	_changed(farm)
	return _reply(true, line(crew + "_hello"))


static func _clock_problem(farm: Node, who: String) -> String:
	var why: String = _guard(farm, who)
	if why == "" and stage(farm.second_state) == "":
		why = line("meet_first")
	if why == "" and not clock_near(farm.second_state, ClaimCase.foot_of(farm, who)):
		why = line("too_far")
	if why == "" and bool(farm.second_state.done):
		why = line("done_already")
	return why


## Asks the console for one thing: Ballast's own word on the clock ("summary"), one more
## raw tick ("tick"), or a ping of the relay ("ping"). None of them costs anything.
static func ask(farm: Node, what: String, who: String) -> Dictionary:
	var why: String = _clock_problem(farm, who)
	var state: Dictionary = farm.second_state
	if why == "" and what not in ASKS:
		why = line("no_such_ask")
	if why == "" and what == "summary" and float(state.summary) > 0.0:
		why = line("summary_already")
	if why == "" and what == "tick" and (state.ticks as Array).size() >= TICKS:
		why = line("ticks_already")
	if why == "" and what == "ping" and bool(state.pinged):
		why = line("ping_already")
	if why != "":
		return _reply(false, why)
	var secret: Dictionary = ensure_secret(farm)
	var said: String = ""
	match what:
		"summary":
			state.summary = summary_of(secret)
			said = line("ballast_summary") % _s(float(state.summary))
		"tick":
			var index: int = (state.ticks as Array).size()
			(state.ticks as Array).append(tick_of(secret, index))
			said = tick_line(index, float(state.ticks[index]))
			if index == 0:
				farm.post_phone(line("ballast_halved"))
			elif index == TICKS - 1:
				farm.post_phone(line("orin_signal"))
		"ping":
			state.pinged = true
			said = line("ping_shown") % _s(ROUND_TRIP_S, 3)
	state.miss = ""
	_changed(farm)
	return _reply(true, said)


## "" or why this pick can't be made yet. The readings it works from have to be there.
static func pick_problem(state: Dictionary, pick: String) -> String:
	if pick not in PICKS:
		return line("no_such_pick")
	if pick == "summary":
		return "" if float(state.summary) > 0.0 else line("need_summary")
	if (state.ticks as Array).size() < TICKS:
		return line("need_five") % [SP811.integer(TICKS), _s(expanded_s(1)), SP811.number(east_m(expanded_s(1)), 0)]
	if pick in ["whole", "half"] and not bool(state.pinged):
		return line("need_ping")
	return ""


## Tells Ondine what the clock's error is, by how it was worked out. A wrong working costs
## half an hour and the console says what was wrong with it.
static func answer(farm: Node, pick: String, who: String) -> Dictionary:
	var why: String = _clock_problem(farm, who)
	var state: Dictionary = farm.second_state
	if why == "":
		why = pick_problem(state, pick)
	if why == "" and pick != RIGHT_PICK and GameClock.waits_within(WRONG_HOURS / GameClock.HOURS_PER_DAY):
		why = GameState.NO_TIME_TONIGHT
	if why != "":
		return _reply(false, why)
	state.tries = int(state.tries) + 1
	if pick != RIGHT_PICK:
		state.miss = pick
		GameClock.advance(WRONG_HOURS / GameClock.HOURS_PER_DAY)
		_changed(farm)
		return _reply(true, miss_line(state, pick))
	state.miss = ""
	state.done = true
	for key: String in ["ondine_done", "pim_done_phone"]:
		farm.post_phone(line(key))
	if NpcMoods.event(farm, "quest_done", "", who, NPC):
		farm.npc_moods_changed.emit()
	_changed(farm)
	return _reply(true, verdict(state))


# --- Saves ----------------------------------------------------------------------

## "" or why a saved second_state can't be: wrong keys, or steps out of order.
static func problem(raw: Variant) -> String:
	var blank: Dictionary = clean()
	# Part 2 (slice 453) keeps its own steps under one more key, in saves that got that far.
	var stars: bool = raw is Dictionary and (raw as Dictionary).has(StarCase.KEY)
	# So does part 3 (slice 455).
	var rings: bool = raw is Dictionary and (raw as Dictionary).has(PingCase.KEY)
	# And part 4 (slice 456).
	var log: bool = raw is Dictionary and (raw as Dictionary).has(LiarCase.KEY)
	# And part 5 (slice 460).
	var radio: bool = raw is Dictionary and (raw as Dictionary).has(NanaCase.KEY)
	# And part 6 (slice 462).
	var echo: bool = raw is Dictionary and (raw as Dictionary).has(EchoCase.KEY)
	# And the last story (slice 473).
	var stone: bool = raw is Dictionary and (raw as Dictionary).has(SomewhereCase.KEY)
	# And the lab's house calls (slice 1190), which are no part of the story.
	var visit: bool = raw is Dictionary and (raw as Dictionary).has(HouseCall.KEY)
	if not raw is Dictionary or (raw as Dictionary).size() != blank.size() + (1 if visit else 0) + (1 if stars else 0) + (1 if rings else 0) + (1 if log else 0) + (1 if radio else 0) + (1 if echo else 0) + (1 if stone else 0):
		return "'second_state' has the wrong keys or types."
	if visit and HouseCall.problem(raw[HouseCall.KEY]) != "":
		return HouseCall.problem(raw[HouseCall.KEY])
	if stone and SomewhereCase.problem(raw[SomewhereCase.KEY]) != "":
		return SomewhereCase.problem(raw[SomewhereCase.KEY])
	if echo and EchoCase.problem(raw[EchoCase.KEY]) != "":
		return EchoCase.problem(raw[EchoCase.KEY])
	if radio and NanaCase.problem(raw[NanaCase.KEY]) != "":
		return NanaCase.problem(raw[NanaCase.KEY])
	if log and LiarCase.problem(raw[LiarCase.KEY]) != "":
		return LiarCase.problem(raw[LiarCase.KEY])
	if stars and StarCase.problem(raw[StarCase.KEY]) != "":
		return StarCase.problem(raw[StarCase.KEY])
	if rings and PingCase.problem(raw[PingCase.KEY]) != "":
		return PingCase.problem(raw[PingCase.KEY])
	for key: String in blank:
		var value: Variant = (raw as Dictionary).get(key)
		if key == "summary":
			if not ClaimCase._num(value):
				return "'second_state' has the wrong keys or types."
		elif typeof(value) != typeof(blank[key]):
			return "'second_state' has the wrong keys or types."
	var state: Dictionary = raw
	var met: Array = state.met
	if met.any(func(who: Variant) -> bool: return not who is String or who not in CREW or met.count(who) != 1):
		return "'second_state' has met somebody who isn't there."
	var ticks: Array = state.ticks
	if ticks.size() > TICKS or ticks.any(func(tick: Variant) -> bool:
			return not ClaimCase._num(tick) or absf(float(tick) - ONE_WAY_S - (ERROR_MIN_S + ERROR_MAX_S) / 2.0) > NOISE_MAX_S + 0.001):
		return "'second_state' has a bad tick."
	var summary: float = float(state.summary)
	if summary != 0.0 and absf(summary - (ONE_WAY_S + ERROR_MIN_S) / 2.0) > 0.011:
		return "'second_state' has a bad summary."
	var asked: bool = summary != 0.0 or not ticks.is_empty() or bool(state.pinged)
	if asked and met.size() < CREW.size():
		return "'second_state' has steps out of order."
	var miss: String = str(state.miss)
	if miss not in [""] + PICKS or miss == RIGHT_PICK or miss != "" and pick_problem(state, miss) != "":
		return "'second_state' has a bad answer."
	if int(state.tries) < (1 if miss != "" else 0) + (1 if state.done else 0):
		return "'second_state' has a bad count of tries."
	if bool(state.done) and (miss != "" or pick_problem(state, RIGHT_PICK) != ""):
		return "'second_state' has steps out of order."
	return ""


static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'second_secret' is not a dictionary."
	var secret: Dictionary = raw
	if secret.has(HouseCall.KEY):
		secret = secret.duplicate()
		secret.erase(HouseCall.KEY)  # Damaged, it is drawn again: HouseCall.mend().
	if secret.is_empty():
		return ""
	if secret.has(StarCase.KEY):
		if StarCase.secret_problem(secret[StarCase.KEY]) != "":
			return StarCase.secret_problem(secret[StarCase.KEY])
		secret = secret.duplicate()
		secret.erase(StarCase.KEY)
	if secret.has(PingCase.KEY):
		if PingCase.secret_problem(secret[PingCase.KEY]) != "":
			return PingCase.secret_problem(secret[PingCase.KEY])
		secret = secret.duplicate()
		secret.erase(PingCase.KEY)
	if secret.has(LiarCase.KEY):
		if LiarCase.secret_problem(secret[LiarCase.KEY]) != "":
			return LiarCase.secret_problem(secret[LiarCase.KEY])
		secret = secret.duplicate()
		secret.erase(LiarCase.KEY)
	if secret.has(NanaCase.KEY):
		if NanaCase.secret_problem(secret[NanaCase.KEY]) != "":
			return NanaCase.secret_problem(secret[NanaCase.KEY])
		secret = secret.duplicate()
		secret.erase(NanaCase.KEY)
	if secret.has(EchoCase.KEY):
		if EchoCase.secret_problem(secret[EchoCase.KEY]) != "":
			return EchoCase.secret_problem(secret[EchoCase.KEY])
		secret = secret.duplicate()
		secret.erase(EchoCase.KEY)
	if secret.size() != 2 or not ClaimCase._num(secret.get("error")) or not secret.get("noise") is Array \
			or (secret.noise as Array).size() != TICKS:
		return "'second_secret' has the wrong keys or types."
	if float(secret.error) < ERROR_MIN_S - 0.0001 or float(secret.error) > ERROR_MAX_S + 0.0001:
		return "'second_secret' has a bad clock error."
	for noise: Variant in secret.noise:
		if not ClaimCase._num(noise) or absf(float(noise)) > NOISE_MAX_S:
			return "'second_secret' has a bad tick."
	return ""
