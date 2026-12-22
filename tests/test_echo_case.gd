extends "res://tests/coop_net.gd"
## The Singing Cave (slice 462): what the echoes do for real, the marks and the curtains, tea,
## what stays, and saves. Nana at Large is played first by its own test's helper.

const NanaTest: GDScript = preload("res://tests/test_nana_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEEDS: int = 40

var _nana: RefCounted = NanaTest.new()


## A farm with the cave found and this quest asked for. `inside` also walks the host in.
func _with_cave(body: Callable, inside: bool = true) -> String:
	return _nana._with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _nana._play(farm, walkers, "park")
		if why != "":
			return "Nana at Large: " + why
		QuestEngine.update(farm, farm.players_present(), true, {}, NanaCase.QUESTS + EchoCase.QUESTS)
		if not EchoCase.open(farm):
			return "Once the cave is found, this quest should be asked."
		if inside:
			why = _go_in(farm, walkers)
			if why != "":
				return why
		var result: Variant = body.call(farm, walkers)
		return result if result is String else "The test stopped early."
	)


static func _go_in(farm: Node, walkers: Node, who: String = HOST) -> String:
	_walk(walkers, EchoCase.mouth(farm.second_state), who)
	var said: Dictionary = farm.echo_enter(who)
	if not said.ok:
		return "The way in was refused: " + said.line
	walkers.enter_area(who, SingingCave.ID)
	return ""


static func _walk(walkers: Node, at: Vector2, who: String = HOST) -> void:
	walkers.leave_area(who)
	walkers.stand(who, Vector3(at.x, 0.0, at.y))


static func _at(walkers: Node, cell: Vector2i, who: String = HOST) -> void:
	var at: Vector3 = WalkArea.get_area(SingingCave.ID).cell_to_world(cell)
	walkers.enter_area(who, SingingCave.ID, [at.x, at.y, at.z, 0.0, 0.0])


static func _book(farm: Node) -> Dictionary:
	return EchoCase.of(farm.second_state)


static func _home(farm: Node, nook: int) -> void:
	farm.second_secret[EchoCase.KEY] = { "home": nook, "salt": 7 }


func _listen(farm: Node, walkers: Node) -> void:
	for stone: int in EchoCase.STONES:
		_at(walkers, SingingCave.STONES[stone])
		farm.echo_listen(stone, HOST)


func _mark(farm: Node, walkers: Node, marks: Array) -> void:
	for stone: int in EchoCase.STONES:
		_at(walkers, SingingCave.STONES[stone])
		farm.echo_mark(stone, marks[stone], HOST)


func _look(farm: Node, walkers: Node, nook: int) -> Dictionary:
	_at(walkers, SingingCave.front(nook))
	return farm.echo_look(nook, HOST)


## The right marks when she is in `nook`.
static func _right(nook: int) -> Array:
	return range(EchoCase.STONES).map(func(stone: int) -> int: return EchoCase.TOO_FAR if stone == SingingCave.round_stone(nook) else 0)


## All the way through, right every time; `each` is called after every step, as in test_nana_case.
func _play(farm: GameStateScript, walkers: Node, each: Callable = func() -> String: return "") -> String:
	var why: String = each.call()
	if why == "":
		why = _go_in(farm, walkers)
	var steps: Array[Callable] = []
	for stone: int in EchoCase.STONES:
		steps.append(func() -> Dictionary:
			_at(walkers, SingingCave.STONES[stone])
			return farm.echo_listen(stone, HOST))
		steps.append(func() -> Dictionary: return farm.echo_mark(stone, _right(int(EchoCase.ensure_secret(farm).home))[stone], HOST))
	steps.append(func() -> Dictionary: return _look(farm, walkers, int(EchoCase.ensure_secret(farm).home)))
	steps.append(func() -> Dictionary: return farm.echo_tea(HOST))
	steps.append(func() -> Dictionary:
		_walk(walkers, EchoCase.NANA_AT)
		return farm.echo_home(HOST))
	if why == "":
		why = each.call()
	for index: int in steps.size():
		if why != "":
			return why
		var said: Dictionary = steps[index].call()
		if not said.ok or str(_book(farm).miss) != "":
			return "Step %d should go through: %s" % [index, said.line]
		why = each.call()
	return why


# --- The echoes -------------------------------------------------------------------

func test_the_cave_is_a_sound_area_and_every_spot_can_be_reached() -> String:
	var area: WalkArea = WalkArea.get_area(SingingCave.ID)
	if area == null:
		return "There is no such area."
	var seen: Dictionary = { area.spawn_cell: true }
	var next: Array[Vector2i] = [area.spawn_cell]
	while not next.is_empty():
		var cell: Vector2i = next.pop_back()
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not seen.has(cell + way) and SingingCave.on_floor(area, area.cell_to_world(cell + way)):
				seen[cell + way] = true
				next.append(cell + way)
	for stone: Vector2i in SingingCave.STONES:
		if not seen.has(stone):
			return "The stone at %s can't be walked to." % stone
	for nook: int in EchoCase.NOOKS:
		if not seen.has(SingingCave.front(nook)):
			return "Curtain %d can't be walked to." % nook
	return ""


func test_an_echo_is_never_early_and_comes_off_a_wall_that_is_drawn() -> String:
	for nook: int in EchoCase.NOOKS:
		for stone: int in EchoCase.STONES:
			var heard: Dictionary = SingingCave.paths(nook, stone)
			var from: Vector2 = SingingCave.curtain_m(nook)
			var to: Vector2 = SingingCave.stone_m(stone)
			if absf(float(heard.straight) - from.distance_to(to)) > 0.001:
				return "The straight road is the straight distance."
			for echo: Dictionary in heard.echoes:
				if float(echo.m) <= float(heard.straight) or SingingCave.ms_for(float(echo.m)) < SingingCave.ms_for(float(heard.straight)):
					return "An echo came before the straight ping: %d at %d." % [nook, stone]
				var hit: Vector2 = echo.hit
				if absf(from.distance_to(hit) + hit.distance_to(to) - float(echo.m)) > 0.001:
					return "An echo's road is out to the wall and back."
				if not SingingCave.open_line(from, hit) or not SingingCave.open_line(hit, to):
					return "An echo went through a pillar: %d at %d." % [nook, stone]
				var on: Array = SingingCave.crystals().filter(func(face: Dictionary) -> bool: return _mirrors(face, from, hit, to))
				if on.size() != 1:
					return "The echo at %s came off no crystal that is drawn." % hit
	return ""


## Whether `hit` is on `face` and the sound leaves it as light leaves a mirror.
static func _mirrors(face: Dictionary, from: Vector2, hit: Vector2, to: Vector2) -> bool:
	var way := Vector2(face.way)
	var first: Vector2 = Vector2(face.from) * WalkArea.CELL_M
	var last: Vector2 = Vector2(face.to) * WalkArea.CELL_M
	var face_box := Rect2(first.min(last), (last - first).abs()).grow(WalkArea.CELL_M * 0.5)
	if absf((hit - first).dot(way) - WalkArea.CELL_M * 0.5) > 0.001 or not face_box.grow(0.001).has_point(hit):
		return false
	return (from - hit).normalized().bounce(way).distance_to((hit - to).normalized()) < 0.001 or (from - hit).normalized().reflect(way).distance_to((to - hit).normalized()) < 0.001


func test_on_every_seed_she_can_be_found_and_one_stone_is_shut() -> String:
	var plain: int = 0
	var homes: Dictionary = {}
	for seed_value: int in range(1, SEEDS + 1):
		var secret: Dictionary = EchoCase.draw_secret(ClaimCase.host_salted(seed_value))
		var home: int = int(secret.home)
		homes[home] = true
		if EchoCase.secret_problem(secret) != "" or home not in SingingCave.homes():
			return "Seed %d: she should be somewhere fair." % seed_value
		var shut: int = SingingCave.round_stone(home)
		var state: Dictionary = EchoCase.clean()
		var agree: Dictionary = {}
		for stone: int in EchoCase.STONES:
			var heard: Array = EchoCase.peaks(secret, stone)
			state.heard[stone] = heard
			if not EchoCase._heard_ok(heard) or heard.size() < 2:
				return "Seed %d: a stone should hear a sound row of pings: %s" % [seed_value, heard]
			if str(heard) != str(EchoCase.peaks(secret, stone)):
				return "The same tap should sound the same twice."
			var straight: float = float(SingingCave.paths(home, stone).straight)
			if stone == shut:
				if EchoCase.said_m(state, stone, 0) <= straight + 1.0 or home in EchoCase.lit_by(state, stone, 0):
					return "Seed %d: at the shut stone even the first ping says too far." % seed_value
			else:
				if absf(EchoCase.said_m(state, stone, 0) - straight) > 0.2 or home not in EchoCase.lit_by(state, stone, 0):
					return "Seed %d: at a clear stone the first ping is the straight one." % seed_value
				plain += int(EchoCase.loudest(heard) == 0)
				for peak: int in range(1, heard.size()):
					if EchoCase.said_m(state, stone, peak) <= EchoCase.said_m(state, stone, 0):
						return "An echo only ever adds distance."
			for nook: int in EchoCase.lit_by(state, stone, 0):
				agree[nook] = int(agree.get(nook, 0)) + 1
		var two: Array = agree.keys().filter(func(nook: int) -> bool: return agree[nook] >= 2)
		if two != [home]:
			return "Seed %d: the first pings of two stones should agree on her curtain and no other: %s, not %d" % [seed_value, two, home]
	if homes.size() < 3:
		return "She should not always be behind the same curtain: %s" % [homes.keys()]
	if plain == 0 or plain > SEEDS:
		return "Loudest should usually be an echo, and now and then not: %d of %d" % [plain, SEEDS * 2]
	return ""


func test_the_average_does_not_help() -> String:
	for home: int in SingingCave.homes():
		for stone: int in EchoCase.STONES:
			var heard: Array[int] = SingingCave.arrivals(home, stone)
			var sum: float = 0.0
			for ms: int in heard:
				sum += SingingCave.meters_for(ms)
			if sum / heard.size() < float(SingingCave.paths(home, stone).straight) + 1.0:
				return "The average of a ping and its echoes should always be too far."
	return ""


# --- Playing it -------------------------------------------------------------------

func test_played_right_from_the_door_to_the_ship() -> String:
	return _with_cave(func(farm: GameStateScript, walkers: Node) -> String:
		var day: float = GameClock.elapsed_days
		var stages: Array[String] = []
		var why: String = _play(farm, walkers, func() -> String:
			if farm.echo_stage not in stages:
				stages.append(farm.echo_stage)
			return EchoCase.problem(_book(farm)))
		if why != "":
			return why
		if stages != EchoCase.STEPS:
			return "It should go through every step in order: %s" % [stages]
		if int(farm.quest_state[EchoCase.QUEST_ID].done) < 0 or GameClock.elapsed_days != day:
			return "The quest should be done, and played right it costs no time."
		if not (_book(farm).looked as Array).is_empty() or int(_book(farm).round) != SingingCave.round_stone(int(_book(farm).found)):
			return "Nothing was unlaced for nothing, and the fibbing stone is known now."
		return "" if EchoCase.next_spot(farm.second_state).is_empty() and EchoCase.by_ship(farm.second_state) else "She is home."
	, false)


func test_she_can_be_found_behind_every_fair_curtain() -> String:
	return _with_cave(func(farm: GameStateScript, walkers: Node) -> String:
		for home: int in SingingCave.homes():
			farm.second_state[EchoCase.KEY] = EchoCase.clean().merged({ "entered": true }, true)
			_home(farm, home)
			_listen(farm, walkers)
			_mark(farm, walkers, _right(home))
			var said: Dictionary = _look(farm, walkers, home)
			if not said.ok or int(_book(farm).found) != home or farm.echo_stage != "tea":
				return "Curtain %d: %s" % [home, said.line]
			var told: String = "\n".join(EchoCase.tea_pages(_book(farm)))
			if told.contains("%") or not told.contains(EchoCase.stone_name(SingingCave.round_stone(home))) or not told.contains(EchoCase.line("tea_first")):
				return "Over tea she says which stone fibbed: " + told
		return ""
	)


func test_a_wrong_curtain_costs_a_little_and_says_which_mark_led_there() -> String:
	return _with_cave(func(farm: GameStateScript, walkers: Node) -> String:
		var seen: Dictionary = {}
		for home: int in SingingCave.homes():
			var shut: int = SingingCave.round_stone(home)
			_home(farm, home)
			for stone: int in EchoCase.STONES:
				for peak: int in SingingCave.arrivals(home, stone).size():
					farm.second_state[EchoCase.KEY] = EchoCase.clean().merged({ "entered": true }, true)
					_listen(farm, walkers)
					var marks: Array = _right(home)
					marks[stone] = peak
					_mark(farm, walkers, marks)
					for nook: int in EchoCase.lit_by(_book(farm), stone, peak):
						if nook == home or nook in EchoCase._empty(_book(farm)):
							continue
						GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
						var day: float = GameClock.elapsed_days
						var said: Dictionary = _look(farm, walkers, nook)
						var why: String = str(_book(farm).miss)
						if not said.ok or said.line != EchoCase.find_line(nook) or why == "" or farm.echo_stage != "curtains":
							return "A wrong curtain opens on something: %s" % [said]
						if absf(GameClock.elapsed_days - day - EchoCase.WRONG_HOURS / GameClock.HOURS_PER_DAY) > 0.0001:
							return "A wrong curtain costs a quarter of an hour."
						if peak > 0 and (int(_book(farm).miss_at) != stone or why not in ["loud", "long", "round"]) or stone == shut and why != "round":
							return "The hint should name the stone that misled: %s at %d, not %d" % [why, _book(farm).miss_at, stone]
						if EchoCase.miss_line(_book(farm)).contains("%") or not EchoCase.miss_line(_book(farm)).contains(EchoCase.stone_name(int(_book(farm).miss_at))):
							return "The hint should read well: " + EchoCase.miss_line(_book(farm))
						seen[why] = true
						day = GameClock.elapsed_days
						if _look(farm, walkers, nook).ok or GameClock.elapsed_days != day:
							return "An open curtain costs nothing to look at again."
						if EchoCase.problem(_book(farm)) != "":
							return EchoCase.problem(_book(farm))
					# Never a dead end: put right, she is found.
					_mark(farm, walkers, _right(home))
					if _right(home)[stone] != peak and str(_book(farm).miss) != "" and int(_book(farm).miss_at) == stone:
						return "A changed mark takes its hint away."
					if not _look(farm, walkers, home).ok or int(_book(farm).found) != home:
						return "After a wrong curtain she can still be found."
		for why: String in ["loud", "long", "round"]:
			if not seen.has(why):
				return "No wrong mark ever gave the hint '%s': %s" % [why, seen.keys()]
		return ""
	)


func test_too_far_at_a_clear_stone_is_shy() -> String:
	return _with_cave(func(farm: GameStateScript, walkers: Node) -> String:
		for home: int in SingingCave.homes():
			_home(farm, home)
			for stone: int in EchoCase.STONES:
				if stone == SingingCave.round_stone(home):
					continue
				farm.second_state[EchoCase.KEY] = EchoCase.clean().merged({ "entered": true }, true)
				_listen(farm, walkers)
				var marks: Array = _right(home)
				marks[stone] = EchoCase.TOO_FAR
				_mark(farm, walkers, marks)
				for nook: int in EchoCase.NOOKS:
					if nook != home and not EchoCase.fits(_book(farm), nook).is_empty():
						if not _look(farm, walkers, nook).ok or str(_book(farm).miss) != "shy" or int(_book(farm).miss_at) != stone:
							return "Not trusting a clear stone should be the hint: %s" % [_book(farm)]
		return ""
	)


func test_the_host_checks_everything() -> String:
	return _with_cave(func(farm: GameStateScript, walkers: Node) -> String:
		_walk(walkers, EchoCase.mouth(farm.second_state) + Vector2(EchoCase.MOUTH_REACH_M + 2.0, 0.0))
		if farm.echo_enter(HOST).ok or farm.echo_listen(0, HOST).ok or farm.echo_stage != "door":
			return "Nobody goes in from far away, or listens from outside."
		if farm.echo_enter("stranger").ok or farm.echo_enter(farm.MANAGER_ID).ok:
			return "Only players go in."
		var why: String = _go_in(farm, walkers)
		if why != "":
			return why
		_home(farm, 0)
		var day: float = GameClock.elapsed_days
		_at(walkers, SingingCave.STONES[0])
		for said: Dictionary in [farm.echo_listen(-1, HOST), farm.echo_listen(3, HOST), farm.echo_listen(1, HOST), farm.echo_mark(0, 0, HOST), farm.echo_look(0, HOST), farm.echo_tea(HOST), farm.echo_home(HOST)]:
			if said.ok or said.line == "":
				return "This is out of turn or out of reach: %s" % [said]
		if not farm.echo_listen(0, HOST).ok:
			return "By the stone, she can be heard."
		for peak: int in [-2, -5, (_book(farm).heard[0] as Array).size(), 99]:
			if farm.echo_mark(0, peak, HOST).ok:
				return "There is no ping %d to believe." % peak
		if farm.echo_mark(1, 0, HOST).ok or EchoCase.marked(_book(farm)) != 0:
			return "A stone out of reach can't be marked."
		_listen(farm, walkers)
		_mark(farm, walkers, _right(0).slice(0, 2) + [EchoCase.TOO_FAR])
		_at(walkers, SingingCave.front(0))
		for nook: int in [-1, 6, 3]:
			if farm.echo_look(nook, HOST).ok:
				return "Curtain %d is out of reach or not there." % nook
		for nook: int in EchoCase.NOOKS:
			if EchoCase.fits(_book(farm), nook).is_empty() and _look(farm, walkers, nook).ok:
				return "No mark points at curtain %d, so it stays laced." % nook
		if GameClock.elapsed_days != day or not (_book(farm).looked as Array).is_empty():
			return "What is refused costs nothing."
		FarmCommands.guest = true
		var guest: Dictionary = farm.echo_look(0, HOST)
		FarmCommands.guest = false
		return "" if not guest.ok and guest.line == EchoCase.line("not_host") else "A guest's farm decides nothing by itself."
	, false)


func test_e_is_the_door_then_nana_and_the_cave_stays_open() -> String:
	return _with_cave(func(farm: GameStateScript, walkers: Node) -> String:
		var mouth: Vector2 = EchoCase.mouth(farm.second_state)
		if EchoCase.use_at(farm.second_state, true, mouth).get("echo") != "door" or not EchoCase.use_at(farm.second_state, false, mouth).is_empty():
			return "Once asked, E at the mouth goes in."
		if EchoCase.next_spot(farm.second_state).at != mouth or not EchoCase.use_at(farm.second_state, true, EchoCase.NANA_AT).is_empty():
			return "The hint points at the cave, and nobody sits by the ship yet."
		var why: String = _play(farm, walkers)
		if why != "":
			return why
		if EchoCase.use_at(farm.second_state, true, mouth).get("echo") != "door" or EchoCase.use_at(farm.second_state, true, EchoCase.NANA_AT).get("echo") != "talk":
			return "Afterward the cave can be walked into, and she can be talked to."
		_walk(walkers, EchoCase.NANA_AT + Vector2(0.5, 0.5))
		if EchoCase.talk_problem(farm, HOST) != "":
			return "By her chair she has time: " + EchoCase.talk_problem(farm, HOST)
		_walk(walkers, EchoCase.NANA_AT + Vector2(-EchoCase.REACH_M - 2.0, 0.0))
		if EchoCase.talk_problem(farm, HOST) == "" or farm.echo_enter(HOST).ok:
			return "Not from far away."
		why = _go_in(farm, walkers)
		_at(walkers, SingingCave.STONES[0])
		if why != "" or farm.echo_listen(0, HOST).ok or farm.echo_stage != "done":
			return "The cave stays open, and nobody taps any more: " + why
		return "" if EchoCase.said_today(3) != EchoCase.said_today(4) else "She says something else tomorrow."
	, false)


func test_she_sits_clear_of_everything_else_by_the_ship() -> String:
	var others: Array[Vector2] = [SecondCase.LANDING, NanaCase.RADIO_AT]
	for other: Vector2 in others:
		if other.distance_to(EchoCase.NANA_AT) < 1.5:
			return "Nana's chair is on top of something at %s." % other
	return ""


# --- Saves ------------------------------------------------------------------------

func _again(farm: GameStateScript) -> String:
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	if farm.farm_dict_problem(saved) != "":
		return farm.farm_dict_problem(saved)
	var state: Dictionary = farm.second_state.duplicate(true)
	var secret: Dictionary = farm.second_secret.duplicate(true)
	var stage: String = farm.echo_stage
	farm.farm_from_dict(saved)
	farm.update_quests_on_load()
	return "" if farm.second_state == state and farm.second_secret == secret and farm.echo_stage == stage else "Something was lost."


func test_every_stage_loads() -> String:
	return _with_cave(func(farm: GameStateScript, walkers: Node) -> String:
		return _play(farm, walkers, func() -> String:
			var said: String = _again(farm)
			return said if said == "" else "At '%s': %s" % [farm.echo_stage, said])
	, false) + _with_cave(func(farm: GameStateScript, walkers: Node) -> String:
		_missed(farm, walkers)
		return _again(farm) if str(_book(farm).miss) != "" else "That should have been a miss."
	)


## Leaves the farm with one curtain opened for nothing.
func _missed(farm: GameStateScript, walkers: Node) -> void:
	_home(farm, 0)
	_listen(farm, walkers)
	_mark(farm, walkers, [0, 0, 0])
	var shut: int = SingingCave.round_stone(0)
	_look(farm, walkers, EchoCase.lit_by(_book(farm), shut, 0)[0])


func test_a_farm_from_before_this_quest_loads_and_is_asked() -> String:
	return _with_cave(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.quest_state.erase(EchoCase.QUEST_ID)
		var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if (old.second_state as Dictionary).has(EchoCase.KEY) or (old.second_secret as Dictionary).has(EchoCase.KEY):
			return "A farm that hasn't got to it saves nothing of it."
		old["quests_known"] = QuestEngine.all_ids().filter(func(id: String) -> bool: return id != EchoCase.QUEST_ID)
		if farm.farm_dict_problem(old) != "":
			return farm.farm_dict_problem(old)
		farm.farm_from_dict(old)
		farm.update_quests_on_load()
		return "" if EchoCase.open(farm) and farm.echo_stage == "door" else "An old farm that has found the cave should be asked."
	, false)


func test_pings_with_no_secret_are_heard_again() -> String:
	return _with_cave(func(farm: GameStateScript, walkers: Node) -> String:
		_missed(farm, walkers)
		var opened: Array = (_book(farm).looked as Array).duplicate()
		farm.second_secret[EchoCase.KEY] = { "home": 5 if 5 not in opened else 1, "salt": 99 }
		farm.update_quests_on_load()
		var state: Dictionary = _book(farm)
		if not (state.heard[0] as Array).is_empty() or EchoCase.marked(state) != 0 or state.looked != opened or EchoCase.problem(state) != "":
			return "Pings of somewhere she isn't should be listened to again: %s" % [state]
		farm.second_secret.erase(EchoCase.KEY)
		if int(EchoCase.ensure_secret(farm).home) in EchoCase._empty(state):
			return "She is never behind a curtain that was opened for nothing."
		_listen(farm, walkers)
		var log_size: int = farm.phone_log.size()
		farm.update_quests_on_load()
		return "" if farm.phone_log.size() == log_size and not (state.heard[0] as Array).is_empty() else "A sound farm should be left alone."
	)


func test_a_lost_secret_leaves_her_where_she_was_found() -> String:
	return _with_cave(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _play(farm, walkers)
		var found: int = int(_book(farm).found)
		farm.second_secret.erase(EchoCase.KEY)
		return why if int(EchoCase.ensure_secret(farm).home) == found else "She was found behind curtain %d." % found
	, false)


func test_bad_saves_are_refused() -> String:
	return _with_cave(func(farm: GameStateScript, walkers: Node) -> String:
		_missed(farm, walkers)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var good: Dictionary = saved.second_state[EchoCase.KEY]
		for change: Dictionary in [{ "entered": false }, { "entered": 1 }, { "heard": [] }, { "heard": "x" }, { "heard": [[], [], []] }, { "heard": [[[5, 50]], [[5, 50], [6, 50]], [[5, 50], [6, 50]]] },
				{ "heard": [[[6, 50], [5, 50]], [[5, 50], [6, 50]], [[5, 50], [6, 50]]] }, { "heard": [[[5, 0], [6, 50]], [[5, 50], [6, 50]], [[5, 50], [6, 50]]] },
				{ "heard": [[[5, NAN], [6, 50]], [[5, 50], [6, 50]], [[5, 50], [6, 50]]] }, { "heard": [[[5.5, 50], [6, 50]], [[5, 50], [6, 50]], [[5, 50], [6, 50]]] },
				{ "marks": [0, 0] }, { "marks": [0, 0, 99] }, { "marks": [0, 0, -3] }, { "marks": [0, 0, 0.5] }, { "marks": [0, 0, "a"] }, { "marks": 3 }, { "marks": [0, 0, 7] },
				{ "looked": [] }, { "looked": [9] }, { "looked": [1, 1] }, { "looked": ["a"] }, { "looked": SingingCave.homes() }, { "looked": 2 }, { "miss": "" }, { "miss": "because" }, { "miss_at": -1 },
				{ "miss_at": 3 }, { "miss_at": 0.5 }, { "found": 0 }, { "found": 6 }, { "found": NAN }, { "round": 1 }, { "met": true }, { "home": true }, { "met": 1 }]:
			var bad: Dictionary = saved.duplicate(true)
			(bad.second_state[EchoCase.KEY] as Dictionary).merge(change, true)
			if farm.farm_dict_problem(bad) == "":
				return "This should be refused: %s (from %s)" % [change, good]
		for change: Dictionary in [{ "home": 6 }, { "home": -1 }, { "home": "x" }, { "home": 0.5 }, { "salt": 0 }, { "salt": NAN }, { "more": 1 }]:
			var bad: Dictionary = saved.duplicate(true)
			(bad.second_secret[EchoCase.KEY] as Dictionary).merge(change, true)
			if farm.farm_dict_problem(bad) == "":
				return "A bad secret should be refused: %s" % change
		for key: String in EchoCase.clean():
			var short: Dictionary = saved.duplicate(true)
			(short.second_state[EchoCase.KEY] as Dictionary).erase(key)
			if farm.farm_dict_problem(short) == "":
				return "A missing '%s' should be refused." % key
		var odd: Dictionary = saved.duplicate(true)
		odd.second_state[EchoCase.KEY] = [1, 2]
		return farm.farm_dict_problem(saved) if farm.farm_dict_problem(odd) != "" else "A book that is no dictionary should be refused."
	)


func test_no_quests_call_in_the_load() -> String:
	var text: String = FileAccess.get_file_as_string("res://scripts/quest/echo_case.gd")
	return "" if not text.contains("_quests(") and not text.contains("farm_from_dict") else "The load should not offer quests."


# --- Words, the log and the map ---------------------------------------------------

func test_every_line_named_in_the_scripts_exists() -> String:
	var find := RegEx.create_from_string("(?:EchoCase\\.line|[^_a-z.]line)\\(\"([a-z_0-9]*[a-z0-9])\"")
	var seen: int = 0
	for path: String in ["res://scripts/quest/echo_case.gd", "res://scripts/ui/echo_ui.gd", "res://scripts/world/singing_cave.gd", "res://scripts/world/singing_cave_room.gd", "res://scripts/world/nana_home.gd", "res://scripts/world/walk_area_scene.gd", "res://scripts/world/nana_world.gd"]:
		for hit: RegExMatch in find.search_all(FileAccess.get_file_as_string(path)):
			if not path.contains("echo") and not hit.get_string(0).begins_with("EchoCase"):
				continue
			seen += 1
			if EchoCase.line(hit.get_string(1)) == "":
				return "%s uses a line that isn't there: %s" % [path, hit.get_string(1)]
	var names: Array[String] = ["too_far_door", "too_far_nana", "ui_title_tea", "ui_title_curtain", "ui_tea_end", "ui_home_end", "ui_believed", "ui_far_on", "verb_home", "verb_talk"]
	for miss: String in EchoCase.MISSES:
		names.append("miss_" + miss)
	for stone: int in EchoCase.STONES:
		names.append_array(["stone_%d" % stone, "stone_label_%d" % stone])
	for nook: int in EchoCase.NOOKS:
		names.append_array(["nook_%d" % nook, "label_%d" % nook, "find_%d" % nook])
	for day: int in EchoCase.DAY_LINES:
		names.append("day_%d" % day)
	for name: String in names:
		if EchoCase.line(name) == "":
			return "No line " + name
	if EchoCase.home_pages().size() < 4 or EchoCase.lines("tea").size() < 4:
		return "Tea and coming home should have words."
	for key: String in ["npcs/ondine/quests/singing_cave_offer", "npcs/ondine/quests/singing_cave_done"]:
		if str(DataManager.get_value(&"dialogue_dispatches", key, "")) == "":
			return "Ondine has no words for " + key
	return "" if seen > 40 else "Only %d lines found." % seen


func test_the_quest_follows_nana_at_large_and_pays_nothing() -> String:
	var steps: Dictionary = DataManager.get_value(&"quest_places", "steps/" + EchoCase.QUEST_ID, {})
	var places: Dictionary = DataManager.get_value(&"quest_places", "places", {})
	for row: Dictionary in DataManager.get_value(&"quests", "quests", []):
		if row.get("id") == EchoCase.QUEST_ID:
			for step: Dictionary in row.steps:
				if not places.has(steps.get(step.id, "")):
					return "The map should know where step '%s' is." % step.id
				for stage: String in step.is:
					if stage not in EchoCase.STEPS:
						return "Step '%s' waits for a stage there isn't: %s" % [step.id, stage]
			return "" if row.gates == { "quest_done": NanaCase.QUEST_ID } and not (row.rewards as Dictionary).has("credits") else "It follows Nana at Large and pays nothing."
	return "The quest is not in the table."


func test_who_is_lost_is_never_spoken_of_as_done_or_not() -> String:
	var text: String = FileAccess.get_file_as_string("res://data/singing_cave.json")
	return "" if not text.contains("Who Is Lost") else "The lines should work whether or not that quest is finished."
