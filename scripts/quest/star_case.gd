class_name StarCase
extends RefCounted
## Who Is Lost? (slice 453), part 2 of The Second Opinion. Captain Quill lends her star scope.
## After dark the player sights stars from two stands: one by the ship, which came down on the
## published position, and one on the colony's datum. Each sight reads as meters east or west
## of the published position.
##
## The catch is the scope's level. It is out by a couple of seconds of arc, so every star reads
## a little too high (or too low). A star in the east that reads high puts you further east; a
## star in the west that reads high puts you further west, by the same distance. East stars
## alone or west stars alone give a sure, wrong place. One of each, averaged, takes the level
## out. Rules only: StarScope stands the things up, StarUI is the scope's screen. The numbers
## here are [PLACEHOLDER]; the lines are in the table.
##
## The state rides in `second_state` under KEY and the host's draw in `second_secret` under
## the same key, so a save from before this quest loads as it is. Lines whose key starts with
## AFTER may say who is in the wrong place. No other line may.

const TABLE: StringName = &"who_is_lost"
const QUEST_ID: String = "who_is_lost"
const QUESTS: Array[String] = [QUEST_ID]
const KEY: String = "stars"
const AFTER: String = "after_"

const SPOTS: Array[String] = ["ship", "datum"]
const SIDES: Array[String] = ["east", "west"]
## The stand by the ship is due south of it, so it is as far east as the ship is.
const SHIP_STAND: Vector2 = SecondCase.LANDING + Vector2(0.0, 7.5)
const DATUM_STAND: Vector2 = SecondCase.DATUM
## Where Pim's sign goes when it is all over: just north of the datum, so it reads from the south.
const SIGN_AT: Vector2 = SecondCase.DATUM + Vector2(0.0, -1.3)
const REACH_M: float = 2.6
const SIGN_REACH_M: float = 2.2

## Mars is about 3 389.5 km in radius, so one second of arc along the ground is this long.
const MARS_RADIUS_M: float = 3389500.0
const M_PER_ARCSEC: float = MARS_RADIUS_M * PI / 648000.0
## How far out the scope's level is, either way, in seconds of arc: 27 m to 34 m of ground.
const LEVEL_MIN_ARCSEC: float = 1.65
const LEVEL_MAX_ARCSEC: float = 2.0
## One sight's scatter, as one standard deviation, and how many sights each way at each stand.
const SIGHT_SCATTER_M: float = 5.0
const SIGHTS_EACH: int = 2
const COVERAGE_K: float = 2.0
## The four sights at one stand are drawn so the mean of all four is no further than this
## from the truth, before each is rounded to the meter.
const PAIR_MEAN_MAX_M: float = 1.5
const NOISE_MAX_M: float = 10.0
## Half of what two sights of one side differ by.
const HALF_GAP_MIN_M: float = 1.0
const HALF_GAP_MAX_M: float = 6.0

const WRONG_HOURS: float = 0.5
const PICKS: Array[String] = ["east", "west", "split", "pairs"]
const RIGHT_PICK: String = "pairs"
const STAGES: Array[String] = ["", "lent", "ship", "datum", "sighted", "done"]


static func clean() -> Dictionary:
	return { "lent": false, "sights": [], "miss": "", "tries": 0, "done": false }


## This quest's part of `second_state`. A farm that has not got to it yet has none saved.
static func of(second: Dictionary) -> Dictionary:
	var held: Variant = second.get(KEY)
	return held if held is Dictionary else clean()


static func _mine(farm: Node) -> Dictionary:
	return (farm.second_state as Dictionary).get_or_add(KEY, clean())


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func stage(second: Dictionary) -> String:
	var state: Dictionary = of(second)
	if bool(state.done):
		return "done"
	if not bool(state.lent):
		return ""
	var ship: bool = spot_full(state, "ship")
	var datum: bool = spot_full(state, "datum")
	if ship and datum:
		return "sighted"
	return "ship" if ship else ("datum" if datum else "lent")


static func open(farm: Node) -> bool:
	return (farm.quest_state as Dictionary).has(QUEST_ID)


static func done(farm: Node) -> bool:
	return bool(of(farm.second_state).done)


static func stand(spot: String) -> Vector2:
	return SHIP_STAND if spot == "ship" else DATUM_STAND


## How far east (+) of the published position a stand really is. The ship came down on it;
## the datum is where the colony was built.
static func truth_m(spot: String) -> float:
	return stand(spot).x - SecondCase.LANDING.x


## Which stand somebody at `at` is using: "ship", "datum" or "".
static func spot_at(at: Vector2, slack: float = 0.0) -> String:
	for spot: String in SPOTS:
		if at.is_finite() and at.distance_to(stand(spot)) <= REACH_M + slack:
			return spot
	return ""


## Where the scope's head is: on the stand it was last used at while that one still wants sights, then on the one that does.
static func scope_spot(second: Dictionary) -> String:
	var state: Dictionary = of(second)
	var last: String = "ship" if (state.sights as Array).is_empty() else str(state.sights[-1][0])
	if spot_full(state, last):
		for spot: String in SPOTS:
			if not spot_full(state, spot):
				return spot
	return last


# --- The sky --------------------------------------------------------------------

static func dusk_hour() -> float:
	return float(DataManager.get_number(&"day_night", "dusk_hour", 19.5))


static func dawn_hour() -> float:
	return float(DataManager.get_number(&"day_night", "dawn_hour", 4.5))


static func dark(hour: float) -> bool:
	return hour >= dusk_hour() or hour < dawn_hour()


static func clock_text(hour: float) -> String:
	var minutes: int = roundi(hour * 60.0)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minutes / 60, minutes % 60]


## "" when stars can be sighted now, or why not: daylight, or dust.
static func sky_problem(farm: Node) -> String:
	if Weather.storm_on(int(farm.world_seed), GameClock.get_day_index()):
		return line("storm")
	if not dark(GameClock.get_hour()):
		return line("daylight") % clock_text(dusk_hour())
	return ""


# --- What only the host knows ---------------------------------------------------

## The level's error in seconds of arc (+ reads every star high) and what each of the eight
## sights adds, in meters: { level, noise }. Noise goes ship east, ship west, datum east,
## datum west, two of each.
static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:stars" % seed_value)
	var level: float = snappedf(rng.randf_range(LEVEL_MIN_ARCSEC, LEVEL_MAX_ARCSEC), 0.01)
	if rng.randf() < 0.5:
		level = -level
	var noise: Array = []
	for _slot: int in SPOTS.size() * SIDES.size():
		# Two sights of one star side differ as a real pair would, about SIGHT_SCATTER_M each.
		# Their mean is held near the truth, so two pairs are enough to be sure of the answer
		# to about the stated amount, and one side alone is always clearly out.
		var middle: float = rng.randf_range(-PAIR_MEAN_MAX_M, PAIR_MEAN_MAX_M)
		var half: float = clampf(absf(rng.randfn(0.0, SIGHT_SCATTER_M / sqrt(2.0))), HALF_GAP_MIN_M, HALF_GAP_MAX_M)
		if rng.randf() < 0.5:
			half = -half
		noise.append(snappedf(middle + half, 0.01))
		noise.append(snappedf(middle - half, 0.01))
	return { "level": level, "noise": noise }


## The host draws it when the first star is sighted. A guest never has one.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	var all: Dictionary = SecondCase.ensure_secret(farm)
	if not all.get(KEY) is Dictionary:
		all[KEY] = draw_secret(ClaimCase.host_salted(farm.world_seed))
	return all[KEY]


## How far a level error throws one sight, in meters east (+).
static func push_m(level_arcsec: float, side: String) -> float:
	return level_arcsec * M_PER_ARCSEC * (1.0 if side == "east" else -1.0)


## Host only: what the scope reads for the `index`th sight (0 or 1) of `side` at `spot`.
static func reading(secret: Dictionary, spot: String, side: String, index: int) -> float:
	var slot: int = (SPOTS.find(spot) * SIDES.size() + SIDES.find(side)) * SIGHTS_EACH + index
	return float(roundi(truth_m(spot) + push_m(float(secret.level), side) + float(secret.noise[slot])))


# --- The arithmetic -------------------------------------------------------------

static func values(state: Dictionary, spot: String, side: String) -> Array[float]:
	var out: Array[float] = []
	for row: Variant in state.sights:
		if str(row[0]) == spot and str(row[1]) == side:
			out.append(float(row[2]))
	return out


static func mean(of_these: Array[float]) -> float:
	var sum: float = 0.0
	for value: float in of_these:
		sum += value
	return sum / maxf(1.0, of_these.size())


static func spot_full(state: Dictionary, spot: String) -> bool:
	return values(state, spot, "east").size() >= SIGHTS_EACH and values(state, spot, "west").size() >= SIGHTS_EACH


## Where a working puts `spot`, in meters east (+) of the published position.
static func worked(state: Dictionary, pick: String, spot: String) -> float:
	match pick:
		"east", "west":
			return mean(values(state, spot, pick))
		"split":
			return (0.5 if spot == "ship" else -0.5) * SurveyCase.SHIFT.x
	return (mean(values(state, spot, "east")) + mean(values(state, spot, "west"))) / 2.0


## How sure a working is of one stand's place, in meters, at k = 2.
static func expanded_m(pick: String) -> float:
	var one_side: float = COVERAGE_K * SIGHT_SCATTER_M / sqrt(float(SIGHTS_EACH))
	return one_side if pick in SIDES else one_side / sqrt(2.0)


## What everybody says once the answer is in, in order: on the phone and on the scope's screen.
static func said_after(state: Dictionary) -> Array[String]:
	return [line("after_ondine_1"), line("after_ondine_2"), line("after_orin_hat") % _n(worked(state, RIGHT_PICK, "datum")),
		line("after_pim"), line("after_ballast")]


## What the sights make the level's error, in meters of ground (+ reads high): half of what
## east and west differ by, over both stands.
static func level_found_m(state: Dictionary) -> float:
	var sum: float = 0.0
	for spot: String in SPOTS:
		sum += (mean(values(state, spot, "east")) - mean(values(state, spot, "west"))) / 2.0
	return sum / SPOTS.size()


# --- What everybody may see -----------------------------------------------------

static func _n(value: float, decimals: int = 0) -> String:
	return SP811.number(snappedf(absf(value), pow(10.0, -decimals)), decimals)


static func _way(value: float) -> String:
	return line("way_east" if value >= 0.0 else "way_west")


## "31 m east", "9 m west" or "on the mark".
static func where(value: float) -> String:
	if is_zero_approx(roundf(value)):
		return line("where_zero")
	return line("where") % [_n(value), _way(value)]


static func sight_line(side: String, index: int, value: float) -> String:
	return line("sight") % [line("side_" + side), SP811.integer(index + 1), where(value)]


static func verdict(state: Dictionary) -> String:
	if bool(state.done):
		var level: float = level_found_m(state)
		return line("after_verdict") % [_n(worked(state, RIGHT_PICK, "ship")), _n(expanded_m(RIGHT_PICK)),
			_n(worked(state, RIGHT_PICK, "datum")), _n(expanded_m(RIGHT_PICK)), _way(worked(state, RIGHT_PICK, "datum")),
			_n(level / M_PER_ARCSEC, 1), _n(level), line("high" if level >= 0.0 else "low")]
	if str(state.miss) != "":
		return miss_line(state, str(state.miss))
	var count: int = (state.sights as Array).size()
	var all: int = SPOTS.size() * SIDES.size() * SIGHTS_EACH
	if count >= all:
		return line("verdict_all") % [SP811.integer(all), _n(2.0 * level_found_m(state))]
	if count > 0:
		return line("verdict_some") % [SP811.integer(count), SP811.integer(all), _n(SIGHT_SCATTER_M), SP811.integer(SIGHTS_EACH)]
	return line("verdict_none")


## Why a wrong working is wrong, with its own numbers. It never says who is out.
static func miss_line(state: Dictionary, pick: String) -> String:
	if pick == "split":
		return line("miss_split") % _n(SurveyCase.SHIFT.x / 2.0)
	var ship: float = worked(state, pick, "ship")
	return line("miss_" + pick) % [_n(ship), _n(expanded_m(pick)), _way(ship),
		_n(SecondCase.east_m(SecondCase.expanded_s(SecondCase.TICKS)))]


## The three arrows of the last screen, each from where the colony stands to where its
## papers put it: [{ name, east_m, give_m }].
static func arrows(farm: Node) -> Array[Dictionary]:
	var state: Dictionary = of(farm.second_state)
	var pins: float = SurveyCase.SHIFT.x
	var kept: Array = SurveyCase.kept(farm.survey_state)
	if not kept.is_empty():
		pins = SurveyCase.mean_arrow(kept).x
	return [
		{ "name": line("after_arrow_pins"), "east_m": pins, "give_m": SurveyCase.SIGHT_M_ERROR },
		{ "name": line("after_arrow_ship"), "east_m": SecondCase.LANDING.x - SecondCase.DATUM.x,
			"give_m": SecondCase.east_m(SecondCase.expanded_s(SecondCase.TICKS)) },
		{ "name": line("after_arrow_stars"), "east_m": -worked(state, RIGHT_PICK, "datum"), "give_m": expanded_m(RIGHT_PICK) },
	]


static func arrow_line(arrow: Dictionary) -> String:
	return line("after_arrow_value") % [_n(float(arrow.east_m)), _n(float(arrow.give_m)), _way(float(arrow.east_m))]


## Everything the scope's screen draws. It reads only what every player has.
static func view(farm: Node) -> Dictionary:
	var state: Dictionary = of(farm.second_state)
	var spots: Array[Dictionary] = []
	for spot: String in SPOTS:
		var row: Dictionary = { "spot": spot, "head": line("ui_head_" + spot), "lines": [] as Array[String], "left": {} }
		for side: String in SIDES:
			var read: Array[float] = values(state, spot, side)
			for i: int in read.size():
				(row.lines as Array).append(sight_line(side, i, read[i]))
			row.left[side] = SIGHTS_EACH - read.size()
		spots.append(row)
	var out: Dictionary = { "stage": stage(farm.second_state), "lent": bool(state.lent), "done": bool(state.done),
		"spots": spots, "verdict": verdict(state), "sky": sky_problem(farm), "picks": [], "arrows": [], "after": [], "said": [] }
	if out.sky == "":
		out.sky = line("sky_clear")
	if bool(state.done):
		out.arrows = arrows(farm)
		out.after = [line("after_plain"), line("after_nothing_moves") % _n(worked(state, RIGHT_PICK, "datum"))]
		out.said = said_after(state)
		return out
	for pick: String in PICKS:
		if pick_problem(state, pick) != "":
			continue
		# No figures on a working's button: the right one's would be the answer.
		var text: String = line("pick_" + pick)
		if pick == "split":
			text = text % _n(SurveyCase.SHIFT.x / 2.0)
		(out.picks as Array).append({ "pick": pick, "text": text })
	return out


## What E does at `at`, on foot: { star, at, verb }, or {}. `star` is "borrow" (by the ship's
## stand, before the scope is lent), "scope" (either stand, once it is) or "sign" (Pim's sign,
## when it is all over). The host checks the same reaches again.
static func use_at(second: Dictionary, at: Vector2) -> Dictionary:
	var state: Dictionary = of(second)
	if not at.is_finite():
		return {}
	if bool(state.done) and at.distance_to(SIGN_AT) <= SIGN_REACH_M:
		return { "star": "sign", "at": SIGN_AT, "verb": line("after_verb_sign") }
	var spot: String = spot_at(at)
	if spot == "" or (spot == "datum" and (bool(state.done) or not bool(state.lent))):
		return {}
	if not bool(state.lent):
		return { "star": "borrow", "at": stand(spot), "verb": line("verb_borrow") }
	return { "star": "scope", "at": stand(spot), "verb": line("verb_scope") }


## Where to walk next, for the hint line: { name, at }, or {}.
static func next_spot(second: Dictionary, from: Vector2) -> Dictionary:
	var state: Dictionary = of(second)
	if bool(state.done):
		return {}
	var wanted: Array[String] = []
	for spot: String in SPOTS:
		if not spot_full(state, spot) and (spot == "ship" or bool(state.lent)):
			wanted.append(spot)
	if wanted.is_empty():
		wanted = ["ship"]
	var best: String = wanted[0]
	for spot: String in wanted:
		if from.distance_to(stand(spot)) < from.distance_to(stand(best)):
			best = spot
	return { "name": line("name_" + best), "at": stand(best) }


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


## Asks for the scope at the stand by the ship.
static func borrow(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and spot_at(ClaimCase.foot_of(farm, who)) != "ship":
		why = line("too_far")
	if why == "" and bool(of(farm.second_state).lent):
		why = line("lent_already")
	if why != "":
		return _reply(false, why)
	_mine(farm).lent = true
	for key: String in ["ondine_lend", "orin_there"]:
		farm.post_phone(line(key))
	_changed(farm)
	return _reply(true, line("lent"))


static func _scope_problem(farm: Node, who: String) -> String:
	var why: String = _guard(farm, who)
	var state: Dictionary = of(farm.second_state)
	if why == "" and not bool(state.lent):
		why = line("borrow_first")
	if why == "" and bool(state.done):
		why = line("after_done_already")
	if why == "" and spot_at(ClaimCase.foot_of(farm, who)) == "":
		why = line("too_far")
	return why


## Sights one star, east or west, from the stand the player is at. It costs nothing.
static func sight(farm: Node, side: String, who: String) -> Dictionary:
	var why: String = _scope_problem(farm, who)
	if why == "" and side not in SIDES:
		why = line("no_such_side")
	if why == "":
		why = sky_problem(farm)
	var spot: String = spot_at(ClaimCase.foot_of(farm, who))
	if why == "" and values(of(farm.second_state), spot, side).size() >= SIGHTS_EACH:
		why = line("enough") % [SP811.integer(SIGHTS_EACH), line("side_" + side)]
	if why != "":
		return _reply(false, why)
	var secret: Dictionary = ensure_secret(farm)
	var state: Dictionary = _mine(farm)
	var index: int = values(state, spot, side).size()
	var value: float = reading(secret, spot, side, index)
	(state.sights as Array).append([spot, side, value])
	state.miss = ""
	var count: int = (state.sights as Array).size()
	if count == 1:
		farm.post_phone(line("pim_sights"))
	elif count == SIDES.size() * SIGHTS_EACH:
		farm.post_phone(line("ballast_gap"))
	elif count == SPOTS.size() * SIDES.size() * SIGHTS_EACH:
		farm.post_phone(line("orin_still"))
	_changed(farm)
	return _reply(true, sight_line(side, index, value))


## "" or why this working can't be told yet. The sights it works from have to be there.
static func pick_problem(state: Dictionary, pick: String) -> String:
	if pick not in PICKS:
		return line("no_such_pick")
	for spot: String in SPOTS:
		for side: String in SIDES:
			var have: int = values(state, spot, side).size()
			if pick in [side, RIGHT_PICK] and have < SIGHTS_EACH:
				return line("need_side") % [SP811.integer(SIGHTS_EACH), line("side_" + side)]
			if pick == "split" and side == SIDES[0] and have + values(state, spot, SIDES[1]).size() == 0:
				return line("need_both")
	return ""


## Tells Captain Quill what the sky says, by how it was worked out. A wrong working costs
## half an hour and the screen says what was wrong with it.
static func answer(farm: Node, pick: String, who: String) -> Dictionary:
	var why: String = _scope_problem(farm, who)
	if why == "":
		why = pick_problem(of(farm.second_state), pick)
	if why == "" and pick != RIGHT_PICK and GameClock.waits_within(WRONG_HOURS / GameClock.HOURS_PER_DAY):
		why = GameState.NO_TIME_TONIGHT
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	state.tries = int(state.tries) + 1
	if pick != RIGHT_PICK:
		state.miss = pick
		GameClock.advance(WRONG_HOURS / GameClock.HOURS_PER_DAY)
		_changed(farm)
		return _reply(true, miss_line(state, pick))
	state.miss = ""
	state.done = true
	for said: String in said_after(state):
		farm.post_phone(said)
	if NpcMoods.event(farm, "quest_done", "", who, SecondCase.NPC):
		farm.npc_moods_changed.emit()
	_changed(farm)
	return _reply(true, verdict(state))


## Reads Pim's sign. Anybody on foot beside it may, and nothing changes.
static func read_sign(second: Dictionary) -> String:
	return line("after_sign_read") % _n(worked(of(second), RIGHT_PICK, "datum"))


# --- Saves ----------------------------------------------------------------------

const BAD: String = "'second_state' has bad star sights."


## "" or why a saved `second_state.stars` can't be: wrong keys, or steps out of order.
static func problem(raw: Variant) -> String:
	var blank: Dictionary = clean()
	if not raw is Dictionary or (raw as Dictionary).size() != blank.size():
		return BAD
	for key: String in blank:
		var value: Variant = (raw as Dictionary).get(key)
		if key == "tries":
			if not ClaimCase._num(value) or float(value) < 0.0 or float(value) != floorf(float(value)):
				return BAD
		elif typeof(value) != typeof(blank[key]):
			return BAD
	var state: Dictionary = raw
	var counts: Dictionary = {}
	var reach: float = LEVEL_MAX_ARCSEC * M_PER_ARCSEC + NOISE_MAX_M + 1.0
	for row: Variant in state.sights:
		if not row is Array or (row as Array).size() != 3 or not row[0] is String or not row[1] is String \
				or row[0] not in SPOTS or row[1] not in SIDES or not ClaimCase._num(row[2]):
			return BAD
		if absf(float(row[2]) - truth_m(row[0])) > reach or float(row[2]) != roundf(float(row[2])):
			return BAD
		var slot: String = "%s %s" % [row[0], row[1]]
		counts[slot] = int(counts.get(slot, 0)) + 1
		if int(counts[slot]) > SIGHTS_EACH:
			return BAD
	if not bool(state.lent) and (not (state.sights as Array).is_empty() or int(state.tries) > 0 or bool(state.done)):
		return "'second_state' has star sights out of order."
	var miss: String = str(state.miss)
	if miss not in [""] + PICKS or miss == RIGHT_PICK or miss != "" and pick_problem(state, miss) != "":
		return BAD
	if int(state.tries) < (1 if miss != "" else 0) + (1 if state.done else 0):
		return BAD
	if bool(state.done) and (miss != "" or pick_problem(state, RIGHT_PICK) != ""):
		return "'second_state' has star sights out of order."
	return ""


static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary or (raw as Dictionary).size() != 2 or not ClaimCase._num((raw as Dictionary).get("level")) \
			or not (raw as Dictionary).get("noise") is Array:
		return "'second_secret' has a bad star scope."
	var secret: Dictionary = raw
	var level: float = absf(float(secret.level))
	if level < LEVEL_MIN_ARCSEC - 0.001 or level > LEVEL_MAX_ARCSEC + 0.001:
		return "'second_secret' has a bad star scope."
	if (secret.noise as Array).size() != SPOTS.size() * SIDES.size() * SIGHTS_EACH:
		return "'second_secret' has a bad star scope."
	for noise: Variant in secret.noise:
		if not ClaimCase._num(noise) or absf(float(noise)) > NOISE_MAX_M:
			return "'second_secret' has a bad star scope."
	return ""
