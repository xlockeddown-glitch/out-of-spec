extends "res://tests/coop_net.gd"
## Everybody's Map Is Wrong, Orin's five survey pins (slice 406): the rules, the
## arithmetic, the commands, saves and the quest.

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 406
const WRONG: Array[String] = ["scatter", "scale", "turn"]


func _with_farm(body: Callable, asked: bool = true) -> String:
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var was_open: bool = SaveGame.farm_open
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	FarmCommands.guest = false
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(SEED)
	farm.reset_credibility()
	farm.steering.error = 0.0
	var walkers: WalkersScript = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	var commands: CommandsScript = CommandsScript.new()
	commands.state = farm
	commands.walkers = walkers
	if asked:
		_ask_for_it(farm)
	var result: Variant = body.call(farm, walkers)
	commands.free()
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	return result if result is String else "The test stopped early."


## Orin's beacon quest is done, so he phones about the pins.
func _ask_for_it(farm: GameStateScript) -> void:
	_beacons_out(farm)
	QuestEngine.update(farm, farm.players_present(), true, {}, SurveyCase.QUESTS)


func _beacons_out(farm: GameStateScript) -> void:
	farm.beacons_placed.assign(LavaHub.SPOTS.keys() if LavaHub.SPOTS is Dictionary else range(LavaHub.SPOTS.size()))
	farm.quest_state["beacon_run"] = { "accepted": 5, "steps_done": ["place"], "base": {}, "shown": {}, "players": [], "done": 5 }


func _walk(walkers: Node, at: Vector2, who: String = HOST) -> void:
	walkers.stand(who, Vector3(at.x, 0.0, at.y))


func _sight(farm: GameStateScript, walkers: Node, pin: int) -> Dictionary:
	_walk(walkers, SurveyCase.cross_at(pin))
	return farm.survey_sight(HOST)


## All four sighted, and pin 3's foot looked at if `feet`.
func _sight_all(farm: GameStateScript, walkers: Node, feet: bool = true) -> String:
	for pin: int in SurveyCase.FLAGGED:
		var said: Dictionary = _sight(farm, walkers, pin)
		if not said.ok:
			return "Pin %d: %s" % [pin, said.line]
	if feet:
		_walk(walkers, SurveyCase.pin_spot(SurveyCase.sight_of(farm.survey_state, SurveyCase.ROZ_PIN)))
		var looked: Dictionary = farm.survey_look(HOST)
		if not looked.ok:
			return "The foot: %s" % looked.line
	_walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED))
	return ""


func _dig(farm: GameStateScript, walkers: Node) -> Dictionary:
	_walk(walkers, SurveyCase._v(farm.survey_state.answer.at))
	return farm.survey_dig(HOST)


## From the first cross to the found tin.
func _find_tin(farm: GameStateScript, walkers: Node) -> String:
	var why: String = _sight_all(farm, walkers)
	if why != "":
		return why
	for said: Dictionary in [farm.survey_leave_out(SurveyCase.ROZ_PIN, true, HOST), farm.survey_answer(SurveyCase.RIGHT_KIND, HOST), _dig(farm, walkers)]:
		if not said.ok:
			return said.line
	return "" if farm.survey_state.found else "The right answer dug an empty hole."


func _phoned(farm: GameStateScript, key: String) -> int:
	var count: int = 0
	for entry: Variant in farm.phone_log:
		if str(entry).contains(PlayerText.clean(SurveyCase.line(key))):
			count += 1
	return count


## Four readings of this draw with the worst scatter the sights allow, `corner` picking the signs.
func _rows(secret: Dictionary, rng: RandomNumberGenerator, corner: int = -1) -> Array:
	var rows: Array = []
	for pin: int in SurveyCase.FLAGGED:
		var truth: Vector2 = SurveyCase.true_pin(secret, pin)
		var row: Dictionary = SurveyCase.read(pin, truth, rng)
		if corner >= 0:
			var from: Vector2 = SurveyCase.cross_at(pin)
			row.dist = snappedf(from.distance_to(truth) + (1.0 if corner & 1 else -1.0) * SurveyCase.SIGHT_M_ERROR, 0.1)
			row.bearing = fposmod(snappedf(OrePocket.bearing_deg(from, truth) + (1.0 if corner & 2 else -1.0) * SurveyCase.SIGHT_DEG_ERROR, 0.1), 360.0)
		rows.append(row)
	return rows


func _three(rows: Array) -> Array:
	return rows.filter(func(row: Dictionary) -> bool: return row.pin != SurveyCase.ROZ_PIN)


# --- The arithmetic -------------------------------------------------------------

func test_three_good_arrows_always_find_the_tin_and_nothing_else_does() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for seed_value: int in range(1, 41):
		var secret: Dictionary = SurveyCase.draw_secret(seed_value)
		if SurveyCase.secret_problem(secret) != "":
			return "Seed %d: %s" % [seed_value, SurveyCase.secret_problem(secret)]
		var tin: Vector2 = SurveyCase.true_pin(secret, SurveyCase.BURIED)
		for turn: int in range(-4, 20):
			var rows: Array = _rows(secret, rng, turn + 4 if turn < 0 else -1)
			var good: Dictionary = SurveyCase.fit(SurveyCase.RIGHT_KIND, _three(rows))
			var miss: float = SurveyCase._v(good.at).distance_to(tin)
			if miss > SurveyCase.HOLE_M:
				return "Seed %d: three good arrows miss the tin by %.2f m." % [seed_value, miss]
			for kind: String in WRONG:
				for set_of: Array in [rows, _three(rows)]:
					miss = SurveyCase._v(SurveyCase.fit(kind, set_of).at).distance_to(tin)
					if miss < SurveyCase.HOLE_M * 4.0:
						return "Seed %d: %s comes within %.2f m of the tin." % [seed_value, kind, miss]
			var dragged: Dictionary = SurveyCase.fit(SurveyCase.RIGHT_KIND, rows)
			miss = SurveyCase._v(dragged.at).distance_to(tin)
			if miss <= SurveyCase.HOLE_M:
				return "Seed %d: Roz's pin in the average still finds the tin (%.2f m)." % [seed_value, miss]
			if dragged.radius < 10.0 or good.radius > 6.0:
				return "Seed %d: the board should warn about Roz's pin (%.1f m) and trust the other three (%.1f m)." % [seed_value, dragged.radius, good.radius]
	return ""


func test_each_fit_finds_its_own_kind_of_error() -> String:
	var shift := Vector2(12.0, -5.0)
	for kind: String in ["offset", "scale", "turn"]:
		var rows: Array = []
		for pin: int in SurveyCase.FLAGGED:
			var cross: Vector2 = SurveyCase.cross_at(pin)
			var to: Vector2 = shift if kind == "offset" else (cross * 0.2 if kind == "scale" else cross.rotated(deg_to_rad(3.0)) - cross)
			rows.append({ "pin": pin, "dist": to.length(), "bearing": OrePocket.bearing_deg(Vector2.ZERO, to) })
		var buried: Vector2 = SurveyCase.cross_at(SurveyCase.BURIED)
		var want: Vector2 = shift if kind == "offset" else (buried * 0.2 if kind == "scale" else buried.rotated(deg_to_rad(3.0)) - buried)
		var got: Vector2 = SurveyCase.predicted(kind, rows, buried)
		if got.distance_to(want) > 0.2:
			return "%s predicts %s, not %s." % [kind, got, want]
		for other: String in ["offset", "scale", "turn"]:
			if other != kind and SurveyCase.fit(other, rows).radius <= SurveyCase.fit(kind, rows).radius:
				return "%s fits a %s as well as itself." % [other, kind]
	return ""


func test_readings_scatter_and_pin_three_stands_out() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for seed_value: int in range(1, 41):
		var secret: Dictionary = SurveyCase.draw_secret(seed_value)
		var rows: Array = _rows(secret, rng)
		for row: Dictionary in rows:
			var away: float = SurveyCase.pin_spot(row).distance_to(SurveyCase.true_pin(secret, row.pin))
			if away > 2.0 or row.dist != snappedf(row.dist, 0.1) or row.bearing >= 360.0:
				return "Seed %d: a bad reading %s." % [seed_value, row]
			var off: float = SurveyCase.arrow(row).distance_to(SurveyCase.SHIFT)
			if (off > 15.0) != (row.pin == SurveyCase.ROZ_PIN):
				return "Seed %d: pin %d is %.1f m off the common arrow." % [seed_value, row.pin, off]
	return ""


# --- The hidden draw ------------------------------------------------------------

func test_the_draw_is_salted_and_only_the_hosts() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		if not farm.survey_secret.is_empty():
			return "Nothing should be drawn before the first sighting."
		var seen: Dictionary = {}
		for _i: int in 5:
			farm.survey_secret = {}
			farm.survey_state = SurveyCase.clean()
			_sight(farm, walkers, 1)
			seen[str(farm.survey_secret)] = true
		if seen.size() < 4 or seen.has(str(SurveyCase.draw_secret(farm.world_seed))):
			return "The draw can be worked out from the farm's seed."
		farm.survey_secret = {}  # a damaged save: begun, with no draw
		if SurveyCase.ensure_secret(farm) in [{}, SurveyCase.draw_secret(farm.world_seed)]:
			return "A begun survey with no draw should get a new one that is salted too."
		farm.survey_secret = {}
		FarmCommands.guest = true
		var guests: Dictionary = SurveyCase.ensure_secret(farm)
		FarmCommands.guest = false
		return "" if guests.is_empty() and farm.survey_secret.is_empty() else "A guest drew one."
	)


# --- Playing it -----------------------------------------------------------------

func test_the_quest_plays_through_and_pays_no_credits() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		if not SurveyCase.open(farm) or farm.survey_stage != "":
			return "Orin should ask once his beacons are out."
		var credits: int = farm.credits
		var first: Dictionary = _sight(farm, walkers, 2)
		if not first.ok or farm.survey_stage != "sighting" or _phoned(farm, "orin_one") != 1:
			return "The first sighting: %s, stage '%s'." % [first.line, farm.survey_stage]
		if not SurveyCase.verdict(farm.survey_state).contains("Sight another flag"):
			return "One arrow should ask for another: " + SurveyCase.verdict(farm.survey_state)
		_walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED))
		if farm.survey_answer(SurveyCase.RIGHT_KIND, HOST).ok:
			return "One arrow should not be enough to answer."
		for pin: int in [1, 3, 4]:
			if not _sight(farm, walkers, pin).ok:
				return "Pin %d would not be sighted." % pin
		if farm.survey_stage != "sighted" or "sight" not in farm.quest_state[SurveyCase.QUEST_ID].steps_done:
			return "Four arrows should end the first step."
		_walk(walkers, SurveyCase.pin_spot(SurveyCase.sight_of(farm.survey_state, SurveyCase.ROZ_PIN)))
		if not farm.survey_look(HOST).ok or _phoned(farm, "roz_tarp") != 1:
			return "Pin 3's foot should bring Roz to the phone."
		_walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED))
		farm.survey_leave_out(SurveyCase.ROZ_PIN, true, HOST)
		farm.survey_answer(SurveyCase.RIGHT_KIND, HOST)
		var mark: Vector2 = SurveyCase.cross_at(SurveyCase.BURIED) + SurveyCase.SHIFT
		if not SurveyCase.verdict(farm.survey_state).contains(" m %s of the farm" % PlaceBearing.bearing_word(Vector2.ZERO, mark)):
			return "The board should say where the mark is: " + SurveyCase.verdict(farm.survey_state)
		if farm.survey_stage != "marked":
			return "The answer should mark the ground."
		var before: float = GameClock.elapsed_days
		var dug: Dictionary = _dig(farm, walkers)
		if not dug.ok or farm.survey_stage != "found" or _phoned(farm, "orin_found") != 1:
			return "The right answer should find the tin: " + str(dug.line)
		if not is_equal_approx(GameClock.elapsed_days - before, SurveyCase.DIG_HOURS / GameClock.HOURS_PER_DAY):
			return "A dig should take %s h." % SurveyCase.DIG_HOURS
		farm._set_place(HOST, "farm", 0)
		if farm.survey_stage != "found":
			return "Orin's call only carries in the tunnels."
		farm._set_place(HOST, SurveyCase.TUNNELS, 1)
		farm._set_place(HOST, SurveyCase.TUNNELS, 2)
		if farm.survey_stage != "told" or _phoned(farm, "orin_told_1") != 1 or _phoned(farm, "orin_told_3") != 1:
			return "Orin should call once in the tunnels."
		if int(farm.quest_state[SurveyCase.QUEST_ID].done) < 0:
			return "The quest should be done: %s" % [farm.quest_state[SurveyCase.QUEST_ID]]
		return "" if farm.credits == credits else "It paid credits."
	)


func test_wrong_answers_dig_empty_holes_and_say_why() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _sight_all(farm, walkers, false)
		if why != "":
			return why
		var hints: Dictionary = {}
		for kind: String in SurveyCase.KINDS:
			_walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED))
			if not farm.survey_answer(kind, HOST).ok:
				return "The board refused %s." % kind
			var dug: Dictionary = _dig(farm, walkers)
			if not dug.ok or farm.survey_state.found or farm.survey_stage != "sighted":
				return "%s with Roz's pin in should dig an empty hole and go back to the board." % kind
			hints[SurveyCase.verdict(farm.survey_state)] = true
			if SurveyCase.problem(farm.survey_state) != "":
				return SurveyCase.problem(farm.survey_state)
		if hints.size() != 4 or farm.survey_state.holes.size() != 4 or farm.survey_state.tries != 4:
			return "Each wrong answer should leave a hole and its own hint: %s" % [hints.keys()]
		for _i: int in SurveyCase.HOLES_MAX + 2:
			_walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED))
			farm.survey_answer("scale", HOST)
			_dig(farm, walkers)
		if farm.survey_state.holes.size() != SurveyCase.HOLES_MAX or SurveyCase.problem(farm.survey_state) != "":
			return "Old holes should fill in: %d kept." % farm.survey_state.holes.size()
		_walk(walkers, SurveyCase.pin_spot(SurveyCase.sight_of(farm.survey_state, SurveyCase.ROZ_PIN)))
		farm.survey_look(HOST)
		_walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED))
		farm.survey_leave_out(SurveyCase.ROZ_PIN, true, HOST)
		farm.survey_answer(SurveyCase.RIGHT_KIND, HOST)
		_dig(farm, walkers)
		return "" if farm.survey_state.found else "The right answer should still work after wrong ones."
	)


func test_a_pin_is_left_out_only_for_a_reason() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _sight_all(farm, walkers, false)
		if why != "":
			return why
		var said: Dictionary = farm.survey_leave_out(SurveyCase.ROZ_PIN, true, HOST)
		if said.ok or not str(said.line).contains("isn't a reason"):
			return "A bad fit is no reason: " + str(said.line)
		_walk(walkers, SurveyCase.pin_spot(SurveyCase.sight_of(farm.survey_state, 1)))
		if not farm.survey_look(HOST).ok:
			return "Pin 1's foot can be looked at."
		_walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED))
		if farm.survey_leave_out(1, true, HOST).ok or not farm.survey_state.left_out.is_empty():
			return "Pin 1 stands in hard ground and can't be left out."
		_walk(walkers, SurveyCase.pin_spot(SurveyCase.sight_of(farm.survey_state, SurveyCase.ROZ_PIN)))
		farm.survey_look(HOST)
		farm.survey_look(HOST)
		if _phoned(farm, "roz_tarp") != 1:
			return "Roz should own up once."
		_walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED))
		farm.survey_answer(SurveyCase.RIGHT_KIND, HOST)
		if not farm.survey_leave_out(SurveyCase.ROZ_PIN, true, HOST).ok or farm.survey_stage != "sighted":
			return "Leaving a pin out should clear the old mark."
		if not farm.survey_leave_out(SurveyCase.ROZ_PIN, false, HOST).ok or not farm.survey_state.left_out.is_empty():
			return "A pin can be put back."
		return SurveyCase.problem(farm.survey_state)
	)


func test_wrong_places_and_times_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		if _sight(farm, walkers, 1).ok:
			return "Nobody asked for a survey yet."
		_ask_for_it(farm)
		_walk(walkers, SurveyCase.cross_at(1) + Vector2(SurveyCase.REACH_M + 0.5, 0.0))
		if farm.survey_sight(HOST).ok:
			return "Too far from the cross."
		if _sight(farm, walkers, SurveyCase.BURIED).ok:
			return "Pin 5 has no flag to sight."
		if not _sight(farm, walkers, 1).ok or _sight(farm, walkers, 1).ok or farm.survey_state.sights.size() != 1:
			return "A pin should be sighted once."
		walkers.out.erase(HOST)
		farm.rover_transforms[farm.rover_for(HOST)] = Transform3D(Basis.IDENTITY, Vector3(72.0, 0.0, -86.0))
		if farm.survey_sight(HOST).ok:
			return "The tripod is for people on foot."
		if farm.survey_look(HOST).ok or farm.survey_dig(HOST).ok or farm.survey_answer("luck", HOST).ok or farm.survey_leave_out(9, true, HOST).ok:
			return "Accepted a step out of order."
		var why: String = _sight_all(farm, walkers)
		if why.begins_with("Pin 1"):
			why = ""
			for pin: int in [2, 3, 4]:
				_sight(farm, walkers, pin)
		_walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED))
		if why != "" or not farm.survey_answer("offset", HOST).ok:
			return "The board should open with four arrows. " + why
		if farm.survey_dig(HOST).ok:
			return "A dig needs somebody at the mark."
		var before: Dictionary = farm.survey_state.duplicate(true)
		FarmCommands.guest = true
		var guest: Array = [farm.survey_sight(HOST), farm.survey_look(HOST), farm.survey_answer("offset", HOST), farm.survey_dig(HOST)]
		FarmCommands.guest = false
		if guest.any(func(said: Dictionary) -> bool: return said.ok) or farm.survey_state != before:
			return "A guest changed the survey without the host."
		return ""
	, false)


func test_what_e_does_where() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var state: Dictionary = farm.survey_state
		if SurveyCase.use_at(state, SurveyCase.cross_at(1)).get("survey") != "sight" or not SurveyCase.use_at(state, Vector2.ZERO).is_empty():
			return "E should sight at a cross, and do nothing at the farm."
		if SurveyCase.next_spot(state, SurveyCase.cross_at(4)).get("at") != SurveyCase.cross_at(4):
			return "The hint should name the nearest cross."
		var why: String = _sight_all(farm, walkers, false)
		if why != "":
			return why
		state = farm.survey_state
		var foot: Vector2 = SurveyCase.pin_spot(SurveyCase.sight_of(state, 2))
		if SurveyCase.use_at(state, SurveyCase.cross_at(1)).get("survey") != "board" or SurveyCase.use_at(state, foot).get("survey") != "foot":
			return "E should read the board at a tripod and look at a pin's foot."
		if not SurveyCase.next_spot(state, foot).is_empty():
			return "Nothing left to walk to until there is a mark."
		farm.survey_answer("scatter", HOST)
		# The scatter answer marks the cross itself: standing there digs, a step away reads the board.
		var there: Vector2 = SurveyCase._v(state.answer.at)
		if SurveyCase.use_at(state, there).get("survey") != "dig" or SurveyCase.use_at(state, there + Vector2(2.5, 0.0)).get("survey") != "board":
			return "A mark on the fifth cross should leave room for both the dig and the board."
		farm.survey_answer(SurveyCase.RIGHT_KIND, HOST)
		if SurveyCase.use_at(state, SurveyCase._v(state.answer.at)).get("survey") != "dig":
			return "E should dig at the mark."
		state.found = true
		var page: Vector2 = SurveyCase._v(state.answer.at)
		if SurveyCase.use_at(state, page).get("survey") != "page" or not SurveyCase.board_near(state, page):
			return "E should read the log at the open tin."
		return ""
	)


# --- Saves ----------------------------------------------------------------------

func test_save_and_load_at_every_stage() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var steps: Array[Callable] = [
			func() -> void: _sight(farm, walkers, 3),
			func() -> void: _sight_all(farm, walkers, false),
			func() -> void:
				for pin: int in [1, 2, 4]:
					_sight(farm, walkers, pin),
			func() -> void:
				_walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED))
				farm.survey_answer("scale", HOST),
			func() -> void: _dig(farm, walkers),
			func() -> void:
				_walk(walkers, SurveyCase.pin_spot(SurveyCase.sight_of(farm.survey_state, SurveyCase.ROZ_PIN)))
				farm.survey_look(HOST)
				_walk(walkers, SurveyCase.cross_at(SurveyCase.BURIED))
				farm.survey_leave_out(SurveyCase.ROZ_PIN, true, HOST)
				farm.survey_answer(SurveyCase.RIGHT_KIND, HOST),
			func() -> void: _dig(farm, walkers),
			func() -> void: farm._set_place(HOST, SurveyCase.TUNNELS, 1)]
		var stages: Array = []
		for step: Callable in steps:
			step.call()
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var state: Dictionary = farm.survey_state.duplicate(true)
			var secret: Dictionary = farm.survey_secret.duplicate(true)
			stages.append(farm.survey_stage)
			farm.survey_state = SurveyCase.clean()
			farm.survey_secret = {}
			var why: String = farm.farm_from_dict(saved)
			if why != "" or farm.survey_state != state or farm.survey_secret != secret:
				return "Lost the survey on reload at '%s'. %s" % [stages.back(), why]
		return "" if stages == ["sighting", "sighting", "sighted", "marked", "sighted", "marked", "found", "told"] else "Stages went %s." % [stages]
	)


func test_an_old_save_starts_clean_and_gets_the_call() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		_beacons_out(farm)
		var old: Dictionary = farm.farm_to_dict()
		old.erase("survey_state")
		old.erase("survey_secret")
		old["quests_known"] = QuestEngine.all_ids().filter(func(id: String) -> bool: return id != SurveyCase.QUEST_ID)
		farm.survey_state = { "junk": 1 }
		var why: String = farm.farm_from_dict(old)
		if why != "" or farm.survey_state != SurveyCase.clean() or not farm.survey_secret.is_empty():
			return "An old save should start the survey clean. " + why
		farm.update_quests_on_load()
		return "" if SurveyCase.open(farm) else "An old save with the beacons out should get Orin's call."
	, false)


func test_bad_saves_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _find_tin(farm, walkers)
		if why != "":
			return why
		var saved: Dictionary = farm.farm_to_dict()
		var good: Dictionary = saved.survey_state
		if SurveyCase.problem(good) != "":
			return SurveyCase.problem(good)
		var sights: Array = good.sights
		var cases: Array = [null, [], {}, good.merged({ "junk": 1 }, true)]
		for change: Dictionary in [{ "sights": sights.slice(0, 3) }, { "sights": sights + [sights[0]] }, { "sights": [1, 2, 3, 4] },
				{ "sights": sights.slice(0, 3) + [{ "pin": 5, "dist": 40.0, "bearing": 90.0 }] },
				{ "sights": sights.slice(0, 3) + [{ "pin": 4, "dist": NAN, "bearing": 90.0 }] },
				{ "sights": sights.slice(0, 3) + [{ "pin": 4, "dist": 40.0, "bearing": 360.0 }] },
				{ "sights": sights.slice(0, 3) + [{ "pin": 4, "dist": 4000.0, "bearing": 90.0 }] },
				{ "feet": [] }, { "feet": [3, 3] }, { "feet": [5] }, { "left_out": [] }, { "left_out": [1] }, { "left_out": [3, 3] },
				{ "answer": {} }, { "answer": good.answer.merged({ "kind": "scale" }, true) }, { "answer": good.answer.merged({ "kind": "luck" }, true) },
				{ "answer": good.answer.merged({ "at": [0.0, 0.0] }, true) }, { "answer": good.answer.merged({ "radius": 0.5 }, true) },
				{ "holes": [[INF, 0.0]] }, { "holes": [[56.0, 84.0]] }, { "tries": 0 }, { "tries": -1 }, { "miss": "luck" },
				{ "found": 1 }, { "found": false, "told": true }]:
			cases.append(good.merged(change, true))
		for bad: Variant in cases:
			saved.survey_state = bad
			if SurveyCase.problem(bad) == "" or farm.farm_dict_problem(saved) == "":
				return "Accepted a bad survey_state %s." % [bad]
		saved.survey_state = good
		var secret: Dictionary = saved.survey_secret
		for bad: Variant in [[], secret.merged({ "junk": 1 }, true), secret.merged({ "pins": [] }, true), secret.merged({ "roz": [0.0, 0.0] }, true),
				secret.merged({ "roz": [NAN, 0.0] }, true), secret.merged({ "pins": [[9.0, 0.0], [0, 0], [0, 0], [0, 0], [0, 0]] }, true)]:
			saved.survey_secret = bad
			if farm.farm_dict_problem(saved) == "":
				return "Accepted a bad survey_secret."
		return ""
	)


# --- What it says ---------------------------------------------------------------

func test_every_line_is_there_and_gives_nothing_away() -> String:
	var table: Dictionary = DataManager.get_raw(SurveyCase.TABLE)
	var source: String = FileAccess.get_file_as_string("res://scripts/quest/survey_case.gd")
	var asked := RegEx.create_from_string("line\\(\"([a-z_0-9]+)\"\\)")
	for found: RegExMatch in asked.search_all(source):
		if SurveyCase.line(found.get_string(1)) == "":
			return "No line for %s." % found.get_string(1)
	for kind: String in SurveyCase.KINDS:
		if SurveyCase.line("kind_" + kind) == "":
			return "No line for the answer %s." % kind
	for miss: String in SurveyCase.MISSES:
		if SurveyCase.line("miss_" + miss) == "":
			return "No line for the miss %s." % miss
	var said: Array = table.keys().filter(func(key: String) -> bool: return not key.begins_with("_")).map(func(key: String) -> String: return str(table[key]))
	var quest: Dictionary = {}
	for row: Dictionary in DataManager.get_value(&"quests", "quests", []):
		if row.id == SurveyCase.QUEST_ID:
			quest = row
	if quest.is_empty() or quest.rewards.has("credits"):
		return "The quest is missing, or pays credits."
	said.append_array(quest.steps.map(func(step: Dictionary) -> String: return step.text))
	for name: String in ["offer", "done"]:
		said.append(str(DataManager.get_value(&"dialogue_dispatches", "npcs/orin/quests/%s_%s" % [SurveyCase.QUEST_ID, name], "")))
	for text: String in said:
		# The colony being in the wrong place is a later slice's to tell.
		for word: String in ["colony is", "colony was", "whole colony", "wrong place", "site map is", "orbital", "Phobos map", "lander"]:
			if text.containsn(word):
				return "\"%s\" gives the later reveal away." % text
		if text == "":
			return "A line is empty."
	return ""


## The bearings and distances the quest quotes are the crosses' own.
func test_the_quest_text_matches_the_crosses() -> String:
	var quest: Dictionary = {}
	for row: Dictionary in DataManager.get_value(&"quests", "quests", []):
		if row.id == SurveyCase.QUEST_ID:
			quest = row
	if str(quest.steps[2].text).contains("cross"):
		return "The dig step should name no cross: the wrong answers land by cross 5, the right one doesn't."
	for pin: int in SurveyCase.FLAGGED:
		var cross: Vector2 = SurveyCase.cross_at(pin)
		var want: String = "%d m %s" % [roundi(cross.length()), PlaceBearing.bearing_word(Vector2.ZERO, cross)]
		if not str(quest.steps[0].text).contains(want):
			return "The quest should say cross %d is %s." % [pin, want]
	return ""
