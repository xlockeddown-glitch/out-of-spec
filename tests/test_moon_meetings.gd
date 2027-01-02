extends "res://tests/moon_animal_play.gd"
## The two animals on the moons (MoonMeetings): what a day deals, what the host says to an answer, and the games
## as they are played with the key, the pad, the mouse and a finger (MoonMouse, SnowWeasel, HopWatch).

const State: GDScript = preload("res://scripts/autoload/GameState.gd")


# --- What a day deals -------------------------------------------------------------

func test_a_day_deals_every_try_once_and_never_the_same_two_days_running() -> String:
	for kind: String in MoonMeetings.KINDS:
		var count: int = MoonMeetings.words(kind).tries.size()
		if count < 5 or count % MoonMeetings.TURN_STEP == 0:
			return "%s needs more tries, or one more or less." % kind
		var orders: Dictionary = {}
		for world_seed: int in [1, 77, 40312, 9000001]:
			var before: String = ""
			var line: PackedStringArray = []
			for block: int in 12:
				var seen: Dictionary = {}
				for i: int in count:
					var day := block * count + i
					var id: String = MoonMeetings.plan(world_seed, kind, day, 0).id
					if id == before:
						return "%s has %s two days running." % [kind, id]
					before = id
					seen[id] = true
					line.append(id)
				if seen.size() != count:
					return "%s leaves something out in %d days." % [kind, count]
			orders[",".join(line)] = true
			var turns: Dictionary = {}
			for turn: int in count:
				turns[MoonMeetings.plan(world_seed, kind, DAY, turn).id] = true
			if turns.size() != count:
				return "%s: a day of turns repeats itself." % kind
		if orders.size() != 4:
			return "%s is the same on two farms." % kind
	return ""


func test_a_plan_is_fair_and_the_same_for_everybody() -> String:
	var starts: Dictionary = {}
	for day: int in 40:
		for turn: int in 4:
			var hop := MoonMeetings.plan(77, "moon_mouse", day, turn)
			if hop != MoonMeetings.plan(77, "moon_mouse", day, turn):
				return "The mouse has two minds."
			var spec: Dictionary = MoonMeetings.words("moon_mouse").tries.filter(func(row: Dictionary) -> bool: return row.id == hop.id)[0]
			if hop.answer < spec.seconds[0] * 1000 or hop.answer > spec.seconds[1] * 1000 or hop.wait_ms < 900:
				return "A hop out of bounds: %s." % hop
			var dig := MoonMeetings.plan(77, "snow_weasel", day, turn)
			if dig != MoonMeetings.plan(77, "snow_weasel", day, turn) or dig.answer != dig.path[-1] or dig.bends.size() != dig.path.size():
				return "The weasel does not end where it stops."
			for i: int in range(1, dig.path.size()):
				if dig.path[i] == dig.path[i - 1] or dig.path[i] not in [0, 1, 2]:
					return "The weasel digs from a hole to itself."
			starts[dig.answer] = starts.get(dig.answer, 0) + 1
			if (dig.path.size() - 1) * dig.beat_s > 8.0:
				return "Too long to watch."
	if starts.size() != 3 or starts.values().min() < 25:
		return "One hole is a safe guess: %s." % starts
	return ""


## Every line there can be, with the longest gift behind it.
func test_every_line_fits_and_has_its_numbers() -> String:
	var gift: String = " " + DataManager.get_value(&"animals", "meetings/gift").format({"good": TradeRules.good_name(FabRules.COLLECTIBLE_INPUT + "seed_stock")})
	for kind: String in MoonMeetings.KINDS:
		var say := MoonMeetings.words(kind)
		for turn: int in say.tries.size():
			var made := MoonMeetings.plan(5, kind, DAY, turn)
			for answer: int in ([made.answer, made.answer - 900, made.answer + 900] if kind == "moon_mouse" else [made.answer, 0, made.answer - 1, made.answer + 1]):
				var reply := MoonMeetings.reply(made, answer)
				if reply.good != (answer == made.answer):
					return "%s is judged wrong for %d." % [made, answer]
				var line: String = reply.line + (gift if reply.good and kind != "moon_mouse" else "")
				if line.length() > 160 or "{" in line or "—" in line:
					return "Mend this line (%d): %s" % [line.length(), line]
		for word: String in [say.verb, say.get("stop", ""), say.get("look", "")]:
			if word.length() > 36 or word.ends_with("."):
				return "Mend this key: %s" % word
	var hop := MoonMeetings.plan(5, "moon_mouse", DAY, 0)
	if not MoonMeetings.reply(hop, hop.answer + 350).good or not MoonMeetings.reply(hop, hop.answer - 350).good \
			or MoonMeetings.reply(hop, hop.answer + 351).good or MoonMeetings.reply(hop, hop.answer - 351).good:
		return "A third of a second either way is near enough, and no more."
	return ""


# --- What the host says -----------------------------------------------------------

## Puts `who` where the animal lives, or somewhere else: on another floor of its moon, or in another room.
func _put(farm: State, who: String, kind: String, there: bool = true) -> void:
	var home: Dictionary = MoonMeetings.KINDS[kind]
	if home.has("area"):
		farm.walkers_node.in_area[who] = {"area": home.area if there else "%s_next_door" % home.area, "pose": [0.0, 0.0, 0.0, 0.0, 0.0]}
	else:
		farm.player_places[who] = [home.place, 0 if there else 1]


func _farm_with(kind: String) -> State:
	var home: Dictionary = MoonMeetings.KINDS[kind]
	var farm := _farm_on(home.get("place", "farm"))
	farm.walkers_node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	farm.add_child(farm.walkers_node)
	if home.has("area"):
		farm.shuttle_trips.clear()
	return farm


func _farm_on(place: String) -> State:
	var farm: State = State.new()
	farm.build_registry()
	farm.world_seed = 77
	farm.own_moon = SIGNED.duplicate(true)
	farm.shuttle_trips = { ME: _trip(place) }
	farm.player_places[ME] = [place, 0]
	return farm


func _with_day(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = DAY + 0.4
	var said: String = body.call()
	GameClock.elapsed_days = held
	return said


func test_the_host_checks_and_writes_down_one_meeting_a_day() -> String:
	return _with_day(func() -> String:
		var words: Dictionary = DataManager.get_value(&"animals", "meetings")
		var day := GameClock.get_day_index()
		for kind: String in MoonMeetings.KINDS:
			var farm := _farm_with(kind)
			_put(farm, ME, kind)
			var made := MoonMeetings.plan(77, kind, day, 1)
			var right: int = made.answer
			# The weasel has three holes, so its wrong answer is another one of them.
			var wrong: int = right + 900 if kind == "moon_mouse" else ((right + 1) % 3 if kind == "snow_weasel" else right + 1)
			var gift := MoonMeetings.gift(77, kind, day)
			var good: String = "" if gift == "" else ("stone" if gift == "stone" else FabRules.COLLECTIBLE_INPUT + gift)
			var stock: int = 0 if good == "" else TradeRules.stock(farm, good)
			for bad: Array in [[kind, day - 1, 1, right], [kind, day + 1, 1, right], ["barn_cat", day, 1, right], [kind, day, -1, right], [kind, day, 1000, right]]:
				if farm.meet_moon_animal(bad[0], bad[1], bad[2], bad[3], ME) != words.moved:
					return "Took %s." % [bad]
			FarmCommands.guest = true
			var local := farm.meet_moon_animal(kind, day, 1, right, ME)
			FarmCommands.guest = false
			if local != words.moved:
				return "A guest decided for themselves."
			for at_home: bool in [true, false]:
				_put(farm, ME, kind, false)
				if at_home:
					farm.walkers_node.in_area.erase(ME)
					farm.player_places[ME] = ["farm", 0]
				if farm.meet_moon_animal(kind, day, 1, right, ME) != words.closer:
					return "Met the %s from %s." % [kind, "the farm" if at_home else "next door"]
			_put(farm, ME, kind)
			if farm.meet_moon_animal(kind, day, 1, wrong, ME) != MoonMeetings.reply(made, wrong).line:
				return "Said something else to a wrong answer."
			if not farm.animals_met.is_empty() or farm.skill_xp("taming", ME) != 0 or (good != "" and TradeRules.stock(farm, good) != stock):
				return "A refusal changed something."
			var line := farm.meet_moon_animal(kind, day, 1, right, ME)
			if not line.begins_with(MoonMeetings.reply(made, right).line) or not farm.met_today(kind, ME) or farm.skill_xp("taming", ME) != 14:
				return "The right answer did not count: %s" % line
			if good != "" and (TradeRules.stock(farm, good) != stock + 1 or not TradeRules.good_name(good) in line):
				return "The first one there found nothing."
			if farm.meet_moon_animal(kind, day, 1, right, ME) != words.met or farm.skill_xp("taming", ME) != 14:
				return "Met twice in a day."
			# Somebody else meets it too, but the gift is gone.
			if farm.shuttle_trips.has(ME):
				farm.shuttle_trips["player_2"] = farm.shuttle_trips[ME].duplicate()
			_put(farm, "player_2", kind)
			var other := farm.meet_moon_animal(kind, day, 1, right, "player_2")
			if other != MoonMeetings.reply(made, right).line or (good != "" and TradeRules.stock(farm, good) != stock + 1):
				return "Two gifts, or none for the second friend to hear about: %s" % other
			# The save keeps it, and one from before there were any loads too.
			var book := farm.farm_to_dict()
			var old := book.duplicate(true)
			old.erase("animals_met")
			if farm.farm_from_dict(old) != "" or not farm.animals_met.is_empty():
				return "An old save does not load: %s" % farm.farm_from_dict(old)
			if farm.farm_from_dict(book) != "" or not farm.met_today(kind, ME) or not farm.met_today(kind, "player_2"):
				return "The save forgot the %s." % kind
			GameClock.elapsed_days = DAY + 1.4
			var next := MoonMeetings.plan(77, kind, day + 1, 0)
			if farm.meet_moon_animal(kind, day + 1, 0, next.answer, ME).begins_with(words.met) or farm.skill_xp("taming", ME) != 28:
				return "It is not there the next day."
			GameClock.elapsed_days = DAY + 0.4
			farm.free()
		return "")


# --- Played -----------------------------------------------------------------------

func test_the_mouse_is_timed_with_the_key_the_pad_and_a_finger() -> String:
	return await _on(Shuttle.OWN, func(hub: OwnMoonHub) -> String:
		var mouse := hub.mouse
		mouse.set_process(false)
		var stage := MoonAnimal.Stage
		_stand_by(hub, mouse.global_position, Vector3(6, 0, 0))
		if hub._nearby_pick() == mouse.click:
			return "The key works from far away."
		_stand_by(hub, mouse.global_position, Vector3(1.6, 0.1, 1.2))
		if hub._nearby_pick() != mouse.click or mouse.click.verb != "Time a hop":
			return "The key does not find the mouse."
		for way: String in ["key", "pad", "finger", "mouse"]:
			GameState.animals_met = {}
			if way == "pad" or way == "key":
				_press(way == "pad")
			else:
				mouse.click.clicked.emit()
			if mouse.stage != stage.READY or not mouse.watch.visible or not mouse.watch.button.disabled:
				return "The %s does not start it." % way
			var turn := mouse.turn
			if not _run(mouse, func() -> bool: return mouse.stage == stage.PLAY):
				return "It never jumped."
			if not _run(mouse, func() -> bool: return mouse._clock >= mouse.air_s() - 0.05) or mouse.watch.button.disabled:
				return "The watch cannot be stopped."
			if mouse.rig.position.y > 0.6 and mouse.plan.id not in ["helmet", "round"]:
				return "The mouse is not coming down."
			match way:
				"finger":
					mouse.watch.button.pressed.emit()
				"mouse":
					mouse.click.clicked.emit()
				_:
					_press(way == "pad")
			if mouse.read_ms < 0 or not GameState.met_today("moon_mouse", ME):
				return "The %s does not stop the watch: %d, %s." % [way, mouse.read_ms, mouse._reply]
			if not _run(mouse, func() -> bool: return mouse.stage == stage.SHOW) or mouse.watch.visible or not mouse.good:
				return "Nothing to show for it with the %s." % way
			if not _run(mouse, func() -> bool: return mouse.stage == stage.IDLE) or mouse.turn != turn + 1:
				return "It does not go back to standing about."
		return "")


func test_a_wrong_time_and_walking_away_cost_nothing() -> String:
	return await _on(Shuttle.OWN, func(hub: OwnMoonHub) -> String:
		var mouse := hub.mouse
		mouse.set_process(false)
		var stage := MoonAnimal.Stage
		_stand_by(hub, mouse.global_position, Vector3(1.6, 0.1, 1.2))
		var xp := GameState.skill_xp("taming", ME)
		mouse.use()
		_run(mouse, func() -> bool: return mouse.stage == stage.PLAY)
		_run(mouse, func() -> bool: return mouse._clock >= 0.6)
		mouse.press()
		mouse.press()
		if not _run(mouse, func() -> bool: return mouse.stage == stage.SHOW) or mouse.good or not GameState.animals_met.is_empty():
			return "Half a hop counted."
		_run(mouse, func() -> bool: return mouse.stage == stage.IDLE)
		# Never stopped: the watch stops by itself.
		mouse.use()
		_run(mouse, func() -> bool: return mouse.stage == stage.PLAY)
		if not _run(mouse, func() -> bool: return mouse.stage == stage.SHOW, 20.0) or mouse.good or mouse.read_ms < mouse.air_s() * 1000:
			return "A watch nobody stops runs on."
		_run(mouse, func() -> bool: return mouse.stage == stage.IDLE)
		mouse.use()
		_run(mouse, func() -> bool: return mouse.stage == stage.PLAY)
		_stand_by(hub, mouse.global_position, Vector3(10, 0, 0))
		mouse._process(0.05)
		if mouse.stage != stage.IDLE or mouse.watch.visible or not GameState.animals_met.is_empty() or GameState.skill_xp("taming", ME) != xp:
			return "Walking away does not end it."
		return "")


## Every hop comes down where it went up, and the picture goes back to how it was.
func test_every_hop_lands_at_home() -> String:
	return await _on(Shuttle.OWN, func(hub: OwnMoonHub) -> String:
		var mouse := hub.mouse
		mouse.set_process(false)
		var stage := MoonAnimal.Stage
		var seen: Dictionary = {}
		_stand_by(hub, mouse.global_position, Vector3(1.6, 0.1, 1.2))
		var wide: float = hub.camera.ortho_size_m
		for i: int in MoonMeetings.words("moon_mouse").tries.size():
			mouse.use()
			seen[mouse.plan.id] = true
			_run(mouse, func() -> bool: return mouse.stage == stage.PLAY)
			var most := [0.0]
			_run(mouse, func() -> bool:
				most[0] = maxf(most[0], mouse.rig.position.length())
				return mouse._clock >= mouse.air_s())
			mouse.press()
			if most[0] < 0.9 or most[0] > 90.0 or (most[0] > 20.0) != (mouse.plan.id == "round"):
				return "%s goes %.1f m." % [mouse.plan.id, most[0]]
			_run(mouse, func() -> bool: return mouse.stage == stage.IDLE)
			_run(mouse, func() -> bool: return mouse._close == 0.0, 3.0)
			mouse._process(0.05)
			if mouse.rig.position.length() > 1.4 or absf(hub.camera.ortho_size_m - wide) > 0.01 or (hub.camera as OwnMoonHub.Eye).close != 0.0:
				return "After %s it stands %s and the picture is %.1f m." % [mouse.plan.id, mouse.rig.position, hub.camera.ortho_size_m]
		return "" if seen.size() == 7 else "Seven turns, and only %s." % [seen.keys()])


func test_the_weasel_is_found_and_a_wrong_hole_is_free() -> String:
	return await _on(Shuttle.OUTER_MOONS, func(hub: MoonHub) -> String:
		var weasel := hub.weasel
		weasel.set_process(false)
		var stage := MoonAnimal.Stage
		_stand_by(hub, weasel.global_position, Vector3(0, 0, 3.0))
		if hub._nearby_pick() != weasel.click or weasel.click.verb != "Watch it dig":
			return "The key does not find the weasel."
		if weasel.hole_clicks.any(func(hole: Clickable) -> bool: return hole.enabled):
			return "One may look in the holes before it digs."
		var wide: float = hub.camera.ortho_size_m
		for right: bool in [false, true]:
			for pad: bool in [false, true]:
				GameState.animals_met = {}
				_run(weasel, func() -> bool: return weasel._out > 0.4, 3.0)
				_press(pad)
				if weasel.stage != stage.READY:
					return "The key does not start it."
				_run(weasel, func() -> bool: return weasel.stage == stage.PLAY)
				if not weasel.bumps[0].visible and not _run(weasel, func() -> bool: return weasel.bumps[0].visible, 1.0):
					return "Nothing moves in the snow."
				if hub._nearby_pick() in weasel.hole_clicks:
					return "One may guess before it stops."
				if not _run(weasel, func() -> bool: return weasel.stage == stage.CHOOSE, 10.0) or weasel.weasel.visible:
					return "It never stops, or one can see where it sits."
				var which: int = weasel.plan.answer if right else (weasel.plan.answer + 1) % 3
				_stand_by(hub, weasel.holes[which].global_position, weasel.holes[which].position.normalized() * 1.2)
				if hub._nearby_pick() != weasel.hole_clicks[which]:
					return "The key does not take the nearest hole."
				_press(pad)
				_run(weasel, func() -> bool: return weasel.stage == stage.SHOW, 2.0)
				if weasel.good != right or GameState.met_today("snow_weasel", ME) != right:
					return "Looked in hole %d: %s." % [which, weasel._reply]
				_run(weasel, func() -> bool: return weasel._out > 0.3 or weasel._curled.visible, 2.0)
				if not weasel.weasel.visible and not weasel._curled.visible:
					return "Nobody comes out."
				_run(weasel, func() -> bool: return weasel.stage == stage.IDLE)
				_stand_by(hub, weasel.global_position, Vector3(0, 0, 3.0))
		_run(weasel, func() -> bool: return weasel._close == 0.0, 3.0)
		weasel._process(0.05)
		if hub.camera.target != hub.walker or absf(hub.camera.ortho_size_m - wide) > 0.01:
			return "The picture stays with the weasel."
		return "")


## Each screen moves its own weasel, so its owner's mini-game setting is the only one that counts, for a host and a guest.
func test_the_weasel_follows_the_players_own_mini_game_setting() -> String:
	return await _on(Shuttle.OUTER_MOONS, func(hub: MoonHub) -> String:
		var weasel := hub.weasel
		weasel.set_process(false)
		var stage := MoonAnimal.Stage
		var held: int = MinigameSettings.mode()
		var sent: Array = []
		var was_guest: bool = FarmCommands.guest
		var remote: Callable = FarmCommands.remote
		var said: String = ""
		for guest: bool in [false, true]:
			var took: Dictionary[int, float] = {}
			for mode: int in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.SHARP]:
				MinigameSettings.set_mode(mode)
				GameState.animals_met = {}
				_stand_by(hub, weasel.global_position, Vector3(0, 0, 3.0))
				weasel.turn = 0
				weasel.use()
				_run(weasel, func() -> bool: return weasel.stage == stage.PLAY)
				var from: float = weasel._life
				_run(weasel, func() -> bool: return weasel.stage == stage.CHOOSE, 20.0)
				took[mode] = weasel._life - from
				weasel.finish()
			var usual: float = took[MinigameSettings.Mode.STANDARD]
			if said == "" and (took[MinigameSettings.Mode.RELAXED] < usual * 1.25 or took[MinigameSettings.Mode.SHARP] > usual * 0.9):
				said = "the digging takes %s seconds" % [took]
			MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
			GameState.animals_met = {}
			_stand_by(hub, weasel.global_position, Vector3(0, 0, 3.0))
			weasel.turn = 0
			if guest:
				FarmCommands.guest = true
				FarmCommands.remote = func(action: StringName, args: Array) -> String:
					sent.append([action, args])
					return MoonMeetings.reply(weasel.plan, args[3]).line
			weasel.use()
			if said == "" and (weasel.stage != stage.CHOOSE or weasel.hole_clicks.any(func(hole: Clickable) -> bool: return hole.enabled)):
				said = "with mini-games off there is still something to follow or to pick"
			_run(weasel, func() -> bool: return weasel.stage == stage.SHOW, 2.0)
			FarmCommands.guest = was_guest
			FarmCommands.remote = remote
			if said == "" and (weasel.stage != stage.SHOW or not weasel.good or weasel.sits != weasel.plan.answer):
				said = "one press does not bring it out: %s" % weasel._reply
			if said == "" and (not sent.is_empty() if not guest else sent.size() != 1 or sent[0][0] != &"meet_moon_animal" or sent[0][1][3] != weasel.plan.answer):
				said = "guest %s sent %s" % [guest, sent]
			if said == "" and not guest and not GameState.met_today("snow_weasel", ME):
				said = "the host did not write the meeting down"
			weasel.finish()
		MinigameSettings.set_mode(held)
		return said)


## Every bump of snow stays between the holes, and the sister never digs into the same one.
func test_the_digging_can_be_followed() -> String:
	return await _on(Shuttle.OUTER_MOONS, func(hub: MoonHub) -> String:
		var weasel := hub.weasel
		weasel.set_process(false)
		_stand_by(hub, weasel.global_position, Vector3(0, 0, 3.0))
		for i: int in MoonMeetings.words("snow_weasel").tries.size():
			weasel.use()
			var last := [Vector3.INF, ""]
			_run(weasel, func() -> bool:
				if weasel.bumps[0].visible:
					var at: Vector3 = weasel.bumps[0].position
					if at.length() > SnowWeasel.RING_M + 0.05:
						last[1] = "It digs out of the ring."
					if last[0] != Vector3.INF and at.distance_to(last[0]) > 0.62:
						last[1] = "%s jumps %.2f m." % [weasel.plan.id, at.distance_to(last[0])]
					last[0] = at
					if weasel.bumps[1].visible and weasel.plan.id != "sister":
						last[1] = "Two bumps for one weasel."
				return weasel.stage == MoonAnimal.Stage.CHOOSE)
			if last[1] != "":
				return last[1]
			if weasel.bumps[0].position.distance_to(weasel.holes[weasel.plan.answer].position) > 0.2:
				return "The snow stops somewhere else than the weasel."
			weasel.look_in(weasel.plan.answer)
			_run(weasel, func() -> bool: return weasel.stage == MoonAnimal.Stage.IDLE)
		return "")


## With two bumps in the snow, one can always tell which is which.
func test_the_sisters_bump_never_meets_the_weasels() -> String:
	return await _on(Shuttle.OUTER_MOONS, func(hub: MoonHub) -> String:
		var weasel := hub.weasel
		weasel.set_process(false)
		_stand_by(hub, weasel.global_position, Vector3(0, 0, 3.0))
		var watched := 0
		for day: int in 60:
			var dig := MoonMeetings.plan(77, "snow_weasel", day, 0)
			if dig.id != "sister":
				continue
			watched += 1
			weasel.use()
			weasel.plan = dig
			var nearest := [INF]
			_run(weasel, func() -> bool:
				if weasel.bumps[0].visible and weasel.bumps[1].visible:
					nearest[0] = minf(nearest[0], weasel.bumps[0].position.distance_to(weasel.bumps[1].position))
				return weasel.stage == MoonAnimal.Stage.CHOOSE)
			if nearest[0] == INF or nearest[0] < 1.25:
				return "On day %d the two bumps come within %.2f m." % [day, nearest[0]]
			weasel.give_up()
		return "" if watched >= 5 else "The sister came %d times only." % watched)


## A new try starts in the hole the snow moves away from, however soon the key is pressed again.
func test_a_quick_second_try_dives_where_the_snow_starts() -> String:
	return await _on(Shuttle.OUTER_MOONS, func(hub: MoonHub) -> String:
		var weasel := hub.weasel
		weasel.set_process(false)
		_stand_by(hub, weasel.global_position, Vector3(0, 0, 3.0))
		for off: int in [1, 2]:
			weasel.make_plan()
			weasel.sits = (weasel.plan.path[0] + off) % MoonMeetings.HOLES
			weasel._out = 0.5
			weasel.use()
			weasel._process(0.05)
			if weasel.stage != MoonAnimal.Stage.READY or weasel.sits != weasel.plan.path[0]:
				return "It dives in hole %d and the snow starts at hole %d." % [weasel.sits, weasel.plan.path[0]]
			weasel.give_up()
		return "")


## On a small screen the key is 48 pixels high or more, and nothing is cut off.
## Nothing of theirs, holes too, is so close to somebody else's key that one could stand between the two.
func test_their_keys_stay_clear_of_everybody_elses() -> String:
	for kind: String in MoonMeetings.KINDS:
		# The ones in a room are in test_place_animals.gd.
		if not MoonMeetings.KINDS[kind].has("place"):
			continue
		var why: String = await _on(MoonMeetings.KINDS[kind].place, func(hub: PhobosHub) -> String:
			var animal: MoonAnimal = hub.get({"moon_mouse": "mouse", "snow_weasel": "weasel", "station_cat": "cat", "station_hamster": "station_animal", "cargo_raccoon": "station_animal"}.get(kind, "animal"))
			var own: Array[Clickable] = [animal.click]
			if animal is StationCat:
				own.append((animal as StationCat).pull_click)
			if animal is WaterBear:
				own.append((animal as WaterBear).lamp_click)
			if animal is CrateCrab:
				own.append((animal as CrateCrab).knock_click)
			if animal is SnowWeasel:
				own.append_array((animal as SnowWeasel).hole_clicks)
			if animal is BallHamster:
				own.append_array((animal as BallHamster).card_clicks)
			if animal is LampRaccoon:
				own.append_array((animal as LampRaccoon).lamp_clicks)
			var others: int = 0
			for area: Node in hub.find_children("*", "Area3D", true, false):
				var other := area as Clickable
				if other == null or other in own:
					continue
				others += 1
				# Side quests at a base are read from as far away as a hub's own things.
				var far: bool = other in [hub.get("lamp_click"), hub.get("ice_click"), hub.get("bucket_click"), hub.get("clock_click"), hub.get("pea_click")]
				var least: float = PhobosHub.REACH_M if far else animal.near_m
				for click: Clickable in own:
					var off := click.global_position - other.global_position
					if Vector2(off.x, off.z).length() <= least:
						return "%s is %.1f m from '%s'." % [click.name, Vector2(off.x, off.z).length(), other.verb]
			return "" if others > 0 else "Nothing else is there.")
		if why != "":
			return why
	return ""


func test_the_watch_fits_small_and_large_windows() -> String:
	return await _on(Shuttle.OWN, func(hub: OwnMoonHub) -> String:
		var root := _tree().root
		var held := root.size
		var said := ""
		for window: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(844, 390)]:
			root.size = window
			var watch := hub.mouse.watch
			watch.open("Stop the watch")
			watch.show_time(12.3, true)
			await _tree().process_frame
			await _tree().process_frame
			watch.fit()
			var room := watch.get_viewport_rect().size
			var pixel := minf(window.x / 1920.0, window.y / 1080.0)
			var box := watch.get_global_rect()
			if not Rect2(Vector2.ZERO, room).encloses(box) or not box.encloses(watch.button.get_global_rect()):
				said = "Cut off at %s: %s in %s." % [window, box, room]
			elif window.x < 1000 and watch.button.size.y * pixel < 47.9:
				said = "The key is %.0f pixels high at %s." % [watch.button.size.y * pixel, window]
			elif watch.button.get_minimum_size().x > watch.button.size.x + 0.5:
				said = "The words do not fit the key at %s." % window
			if said != "":
				break
		root.size = held
		return said)


func test_the_mouse_takes_the_games_own_setting() -> String:
	var held_path: String = MinigameSettings.path
	var temp_path: String = "user://test_moon_mouse_settings.cfg"
	MinigameSettings.path = temp_path
	var problem: String = await _on(Shuttle.OWN, func(hub: OwnMoonHub) -> String:
		var mouse := hub.mouse
		mouse.set_process(false)
		var stage := MoonAnimal.Stage
		_stand_by(hub, mouse.global_position, Vector3(1.6, 0.1, 1.2))
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		var std_s := MoonMouse.good_s()
		MinigameSettings.set_mode(MinigameSettings.Mode.RELAXED)
		var relaxed_s := MoonMouse.good_s()
		MinigameSettings.set_mode(MinigameSettings.Mode.SHARP)
		var sharp_s := MoonMouse.good_s()
		if relaxed_s <= std_s * 1.4 or sharp_s >= std_s * 0.8:
			return "The mouse window did not change with the setting: %.3f / %.3f / %.3f." % [sharp_s, std_s, relaxed_s]
		# RELAXED: 0.45 seconds late still counts (beyond standard 0.35 seconds, inside relaxed 0.525 seconds).
		MinigameSettings.set_mode(MinigameSettings.Mode.RELAXED)
		GameState.animals_met = {}
		var xp_before := GameState.skill_xp("taming", ME)
		mouse.use()
		_run(mouse, func() -> bool: return mouse.stage == stage.PLAY)
		mouse._clock = mouse.air_s() + 0.45
		mouse.press()
		if not _run(mouse, func() -> bool: return mouse.stage == stage.SHOW) or not mouse.good or not GameState.met_today("moon_mouse", ME) \
				or GameState.skill_xp("taming", ME) != xp_before + 14:
			return "RELAXED did not accept a 0.45 s miss or keep its XP: %s." % mouse._reply
		var shown := "You read %s s" % SP811.number(mouse.read_ms / 1000.0, 1)
		if mouse.read_ms < int(mouse.plan.answer) + 450 or not mouse._reply.begins_with(shown):
			return "The words must give the time the watch shows (%d): %s" % [mouse.read_ms, mouse._reply]
		_run(mouse, func() -> bool: return mouse.stage == stage.IDLE)
		# SHARP: 0.30 seconds late misses (inside standard 0.35 seconds, beyond sharp 0.2625 seconds).
		MinigameSettings.set_mode(MinigameSettings.Mode.SHARP)
		GameState.animals_met = {}
		mouse.use()
		_run(mouse, func() -> bool: return mouse.stage == stage.PLAY)
		mouse._clock = mouse.air_s() + 0.30
		mouse.press()
		if not _run(mouse, func() -> bool: return mouse.stage == stage.SHOW) or mouse.good or GameState.met_today("moon_mouse", ME):
			return "SHARP accepted a 0.30 s miss: %s." % mouse._reply
		_run(mouse, func() -> bool: return mouse.stage == stage.IDLE)
		# OFF: watch stops itself on landing without pressing.
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		GameState.animals_met = {}
		mouse.use()
		_run(mouse, func() -> bool: return mouse.stage == stage.PLAY)
		# Neither the key nor the watch stops it early, and there is no stop key to press.
		mouse.use()
		mouse.watch.stopped.emit()
		if mouse.read_ms >= 0 or mouse.watch.button.visible:
			return "OFF let the watch be stopped by hand."
		if not _run(mouse, func() -> bool: return mouse.stage == stage.SHOW, 20.0) or not mouse.good or not GameState.met_today("moon_mouse", ME):
			return "OFF did not stop the watch on landing: %s." % mouse._reply
		return "")
	MinigameSettings.path = held_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
	return problem
