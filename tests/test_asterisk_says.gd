extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Eggs := preload("res://tests/test_egg_runs.gd")
const Clicks := preload("res://tests/test_mug_trays.gd")
const Mode := MinigameSettings.Mode

func _nests(day: int) -> Array:
	return range(EggRuns.COUNT).map(func(i: int) -> Vector2: return EggRuns.place(GameState, i, day))

func test_00_ground() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_ground_before_circus)


func _ground_before_circus() -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var old := Eggs.new()
	var routes := old._routes()
	# Run ASTERISK_FULL_SWEEP=1 before merging changes to the ground or traffic.
	var worlds: Array = range(39) + [384] if OS.get_environment("ASTERISK_FULL_SWEEP") == "1" else [0, 1, 384]
	for world: int in worlds:
		GameState.world_seed = world
		var hashes := []
		for day: int in 20:
			var before := old._layout(world, day)
			var nests := _nests(day)
			var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
			var sites := AsteriskSays.spots(world, day)
			var places: Array[Vector2] = []
			for slot: int in AsteriskSays.COUNT:
				var at := AsteriskSays.place(GameState, slot, day)
				if not at.is_finite():
					continue
				if Terrain.cell_at(at) not in SurveyNails.paths(GameState) or BiomeData.on_road(at) or DrawnPaths.on_drawn_path(at, 0.9) or Terrain.water_depth_m(at, true) > 0:
					return "Bad ground at %s." % at
				if not clear_spot(at, world, before[0].finds + before[1].finds, before[0].homes):
					return "A goat moved in with another animal or a find."
				if old._traffic(at, routes, AsteriskSays.RADIUS_M) or places.any(func(p: Vector2) -> bool: return at.distance_to(p) < 9):
					return "Two goats or traffic at %s." % at
				if at.distance_to(LandMeasure.AIRLOCK) <= 4:
					return "A goat blocked the airlock."
				for group: Array in [before[2], before[3], before[4], before[5], nests, [HonestyTin.AT, Fishing.BENCH]]:
					if group.any(func(p: Vector2) -> bool: return at.distance_to(p) < 3):
						return "A goat hid another prompt."
				places.append(at)
			if places.size() < 3 or places.size() > 5:
				return "Only %d goats for seed %d day %d." % [places.size(), world, day]
			AsteriskSays._key = []
			if AsteriskSays.spots(world, day) != sites or kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]:
				return "A fresh draw moved a rock or changed the morning."
			if before != old._layout(world, day) or nests != _nests(day):
				return "A goat displaced an older stop."
			hashes.append(hash(before))
		hashes.append(hash(old._scatter(world)))
		if hash(hashes) != Eggs.BEFORE[mini(world, 39)]:
			return "Daily layout or scatter changed on seed %d." % world
	return ""

func test_deal() -> String:
	var counts := [0, 0, 0, 0]
	for day: int in 2500:
		for slot: int in AsteriskSays.COUNT:
			var tier := GoatSteps.rarity(41, day, slot)
			counts[MugCall.TIERS.find(tier)] += 1
			if day >= 100:
				continue
			for level: int in [1, 9, 10, 24, 25, 50]:
				for mode: int in Mode.values():
					var rows := GoatSteps.deal(41, day, slot, level, mode)
					if mode == Mode.OFF:
						if GoatSteps.minimum_ms(rows, tier, mode) != 0:
							return "Off needed a wait."
						if not rows.is_empty() or not GoatSteps.accepts(rows, tier, 0) or GoatSteps.accepts(rows, tier, 1):
							return "Off needed moves."
						continue
					var n := 3 if mode == Mode.RELAXED else 3 + int(level >= 10) + int(level >= 25) + int(mode == Mode.SHARP)
					if rows != GoatSteps.deal(41, day, slot, level, mode) or rows.size() != 2 or rows[0] == rows[1]:
						return "Unstable or repeated row."
					for row: String in rows:
						if row.length() != n or not ("1" in row and "2" in row and "3" in row):
							return "Missing a move or wrong length."
					var answer := rows[0] + rows[1]
					if not GoatSteps.accepts(rows, tier, int(answer)) or GoatSteps.minimum_ms(rows, tier, mode) <= 0:
						return "No solution or wait."
					for bad: int in [0, -int(answer), int(answer + "1"), int(answer.left(-1)), int(answer.left(-1) + "4"), int(rows[1] + rows[0])]:
						if GoatSteps.accepts(rows, tier, bad):
							return "Took %d for %s." % [bad, answer]
					if GoatSteps.accepts(rows, tier, int(rows[0] + "3".repeat(n))) != (tier == "legendary"):
						return "Wrong goat took the player's lead."
	for i: int in 4:
		if absi(counts[i] - int(Fishing.rarity_weight(MugCall.TIERS[i])) * 100) > 180:
			return "Unexpected tiers %s." % [counts]
	return ""

func test_fast_copy() -> String:
	for tier: String in MugCall.TIERS:
		for mode: int in [Mode.STANDARD, Mode.RELAXED, Mode.SHARP]:
			for n: int in range(3, 7):
				var rows: Array[String] = ["123123".left(n), "231231".left(n)]
				var seconds := 0.0
				# Copy instantly. Even when the player leads, the goat performs both rows.
				for row: String in rows:
					for i: int in row.length():
						seconds += GoatSteps.beat(mode) + AsteriskSaysUI._pause(tier, row.length(), i + 1)
					seconds += AsteriskSaysUI._matched_seconds(row.length())
				if int(seconds * 1000) < GoatSteps.minimum_ms(rows, tier, mode):
					return "Page finished early for %s, mode %d, length %d." % [tier, mode, n]
	return ""

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var w: Node = farm.walkers_node
	w.farm = farm
	var at := AsteriskSays.place(farm, 0, 3)
	w.stand(ME, ForageView._ground(at + Vector2.RIGHT * 4))
	if farm.asterisk_start(0, 3, 0).ok:
		return "Too far."
	w.stand(ME, ForageView._ground(at))
	w.riding[ME] = "rover_1"
	if farm.asterisk_start(0, 3, 0).ok:
		return "Riding."
	w.riding.clear()
	# As with the stones, pressing on the trail steps the rider off.
	w.rolling[ME] = "trail"
	var stepped := farm.asterisk_start(0, 3, 0)
	if not stepped.ok or ME in w.rolling:
		return "Did not step off to play."
	farm.asterisk_cancel(stepped.ticket)
	w.driving[ME] = true
	if farm.asterisk_start(0, 3, 0).ok:
		return "Driving."
	w.driving.clear()
	farm._brushing[ME] = {"day": 3, "at": at, "until": Time.get_ticks_msec() + 3000, "off": true}
	if farm.asterisk_start(0, 3, 0).ok:
		return "Played with full hands."
	farm._brushing.clear()
	for args: Array in [[0, 3, 0, 1], [0, 3, 0, "page"], [0, 3], [1.0, 3, 1], [1, 3, 1, -2, ME]]:
		if FarmCommands.problem(&"asterisk_start", args) == "":
			return "Took malformed start."
	if farm.asterisk_start(-1, 3, 0).ok or farm.asterisk_start(4, 3, 0).ok or farm.asterisk_start(0, 4, 0).ok \
			or farm.asterisk_start(0, 3, -1).ok or farm.asterisk_start(0, 3, 0, "unknown").ok:
		return "Bad slot, day, mode or player."
	for looks: Variant in [0, -1, "1", 1.0]:
		if FarmCommands.problem(&"asterisk_finish", [1, 0, looks]) == "":
			return "Took a bad count of looks."
	var a := farm.asterisk_start(0, 3, 0, ME, -12)
	if not a.ok or not w.hands_busy(ME) or farm.fish_bite("farm_tank").ok or farm.mine_start("", "", 0).ok:
		return "Missing turn or free hands."
	var held: Dictionary = farm._asterisk_turns[ME]
	held.until = Time.get_ticks_msec() + 500
	if farm.asterisk_start(0, 3, 3, ME, -13) != a or held.until < Time.get_ticks_msec() + 175000:
		return "Repeated start changed the deal or kept the old deadline."
	var rows := GoatSteps.deal(384, 3, 0, a.level, a.mode)
	var answer := int(rows[0] + rows[1])
	farm.asterisk_cancel(-12)
	if farm.asterisk_finish(a.ticket, answer).ok or ME not in farm._asterisk_turns:
		return "Stale cancel or early finish."
	farm.asterisk_cancel(-13)
	var b := farm.asterisk_start(0, 3, 0)
	farm.asterisk_cancel(a.ticket)
	if b.ticket == a.ticket or farm._asterisk_turns[ME].from <= Time.get_ticks_msec():
		return "No fresh wait."
	farm._asterisk_turns[ME].from = 0
	if farm.asterisk_finish(a.ticket, answer).ok or farm.asterisk_finish(b.ticket, 0).ok or ME not in farm._asterisk_turns:
		return "Bad ticket or answer used the turn."
	farm._asterisk_turns[ME].until = 0
	farm.prune_shapes()
	if w.hands_busy(ME):
		return "Expired turn."
	for cause: String in ["walk", "ride", "dig", "day"]:
		var t := farm.asterisk_start(0, 3, Mode.OFF)
		if not t.ok:
			return "Could not start before " + cause
		match cause:
			"walk": w.out.erase(ME)
			"ride": w.riding[ME] = "rover_1"
			"dig": farm.dug[Terrain.cell_at(at)] = 1
			"day": GameClock.elapsed_days += 1
		if farm.asterisk_finish(t.ticket, 0).ok or farm.holding_turn(ME) or farm.skill_xp("husbandry", ME):
			return "Kept a turn after " + cause
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12)
		w.riding.clear()
		farm.dug.clear()
		w.stand(ME, ForageView._ground(at))
	var off := farm.asterisk_start(0, 3, Mode.OFF)
	var result := farm.asterisk_finish(off.ticket, 0)
	if not result.ok or result.xp <= 0 or result != farm.asterisk_finish(off.ticket, 0) or result.xp != farm.skill_xp("husbandry", ME) or farm.asterisk_start(0, 3, 0).ok:
		return "Wrong XP or a second go."
	var spares := 0
	while at.is_finite() and spares < 5:
		var cell := Terrain.cell_at(at)
		farm.plantings[Vector3i(cell.x, 0, cell.y)] = {}
		at = AsteriskSays.place(farm, 0, 3)
		spares += 1
	return "" if spares in [2, 3, 4] else "Failed to step aside."

func _new_session() -> Node:
	return Eggs.Lossy.new()

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := AsteriskSays.place(farm, 0, 7)
	_walk(who, at + Vector2.RIGHT * 9)
	if _ask(guest, &"asterisk_start", [0, 7, 0]).ok:
		return "Guest played from far away."
	for id: String in [ME, who]:
		_walk(id, at)
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	var start := [0, 7, 0, -14]
	if _ask(guest, &"asterisk_start", start).ok or who not in farm._asterisk_turns:
		return "Start answer did not drop."
	var held: Dictionary = farm._asterisk_turns[who]
	var turn: Dictionary = _ask(guest, &"asterisk_start", start)
	if not turn.ok or turn.ticket != held.ticket:
		return "Lost the first ticket."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen: Array = []
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, cell: String, phase: String, _mode: int) -> void:
		if room == "asterisk" and Forage._candidate(cell.to_int(), 0, false) == at:
			seen.append([id, phase]))
	watcher.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm() and seen.has([who, "copy"])):
		return "Late join missed the goat."
	var rows := GoatSteps.deal(384, 7, 0, turn.level, turn.mode)
	var full := int(DataManager.get_record(&"skills", "asterisk_" + GoatSteps.rarity(384, 7, 0), "xp_sources").xp)
	var args := [turn.ticket, int(rows[0] + rows[1]), 2]  # They asked to see the moves twice more.
	held.from = 0
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	if _ask(guest, &"asterisk_finish", [turn.ticket, 0]).ok or who not in farm._asterisk_turns:
		return "Guest miss counted."
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"asterisk_finish", args).ok or who not in farm._asterisk_turns:
		return "Lost request paid."
	var host := farm.asterisk_start(0, 7, Mode.OFF)
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"asterisk_finish", args).ok or who in farm._asterisk_turns:
		return "Lost answer did not pay."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("husbandry", who)
	_ask(guest, &"asterisk_start", start)  # The page says its player is still there.
	var paid: Dictionary = _ask(guest, &"asterisk_finish", args)
	if not paid.ok or xp <= 0 or xp != farm.skill_xp("husbandry", who):
		return "Replay paid twice."
	if xp != full - 2 or paid.get("got", {}).get("xp", {}).get("husbandry") != xp:
		return "Two more looks should leave %d of %d XP and say so: %d, %s." % [full - 2, full, xp, paid]
	if not host.ok or not farm.asterisk_finish(host.ticket, 0).ok or farm.skill_xp("husbandry", ME) != full:
		return "Host lost a turn."
	if not _both(func() -> bool: return seen.has([ME, "cheer"]) and seen.has([who, "cheer"])):
		return "Missing cheers."
	for bad: String in ["-1", "00", "1x", "", str(Forage.WIDTH * Forage.WIDTH)]:
		if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "asterisk", bad, "copy", 0])):
			return "Guest took a bad cell."
	var next := AsteriskSays.place(farm, 1, 7)
	farm.walkers_node.out.erase(who)
	if _ask(guest, &"asterisk_start", [1, 7, 0]).ok:
		return "Guest played after leaving the farm."
	_walk(who, next)
	if not _ask(guest, &"asterisk_start", [1, 7, 0]).ok or _ask(guest, &"asterisk_finish", args).ok:
		return "Stale ticket used on another goat."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or farm.holding_turn(who):
		return "Left with a turn."
	var back := _session()
	back.profile._key = guest.profile._key
	var again := _watch(back)
	back.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return again.has_farm()) or back.commands.state.asterisk_says != farm.asterisk_says \
			or back.commands.state.local_player_id != who or back.commands.state.skill_xp("husbandry", who) != xp:
		return "Rejoined with different goats."
	CoopSession.players.assign(_host_end.players)
	_walk(who, at)
	return "Played twice after rejoining." if _ask(back, &"asterisk_start", start).ok else ""

func test_guest_press() -> String:
	return _play(_guest_press)

## The "still here" message must not refuse the press that follows it. No session is
## polled until both have gone out, which is what a slow link looks like.
func _guest_press(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var root := GameState.get_tree().root
	var held := [MinigameSettings.mode(), FarmCommands.remote]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	# Every spot is out, as on an old save: a new farm has not been shown the game yet.
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	FarmBorders.open_ground(384)
	var problem := ""
	for slot: int in 2:
		var at := AsteriskSays.place(farm, slot, 7)
		_walk(who, at)
		CoopWalkers.stand(ME, ForageView._ground(at))
		MinigameSettings.set_mode([Mode.OFF, Mode.STANDARD][slot])
		FarmCommands.guest = true
		FarmCommands.remote = guest._ask
		var page := AsteriskSaysUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(slot, 7)
		if not _both(func() -> bool: return page._ticket != 0):
			problem = "No turn: " + page._hint.text
		else:
			FarmCommands.guest = true
			problem = _play_slowly(page)
			farm._asterisk_turns[who].from = 0
			var before := farm.skill_xp("husbandry", who)
			if problem == "" and (page._phase != "wait" or not _both(func() -> bool: return page._phase != "wait")):
				problem = "Slot %d's finish was not sent: %s" % [slot, page._hint.text]
			var paid := farm.skill_xp("husbandry", who) - before
			var full := int(DataManager.get_record(&"skills", "asterisk_" + GoatSteps.rarity(384, 7, slot), "xp_sources").xp)
			if problem == "" and (page._phase != "done" or paid != full - slot):
				problem = "Slot %d paid %d of %d: %s" % [slot, paid, full, page._hint.text]
		page.close()
		if problem != "":
			break
	MinigameSettings.set_mode(held[0])
	FarmCommands.remote = held[1]
	CoopWalkers.out.assign(out)
	return problem

## Reads long enough that the next press tells the host, then finishes the turn.
func _play_slowly(page: AsteriskSaysUI) -> String:
	if page._phase == "off":
		page._process(AsteriskSaysUI.HOLD_AGAIN + 1)
		page._next()
		return ""
	page._process(0.1)
	page._next()
	var wrong := true
	for i: int in 2:
		while page._phase == "watch":
			page._process(2)
		var lead := page._leading()
		var row := "1".repeat(page._rows[i].length()) if lead else page._rows[i]
		for j: int in row.length():
			if wrong and not lead:
				wrong = false
				page._choose(int(row[j]) % 3 + 1)
			if i == 1 and j == row.length() - 1:
				page._since_host = AsteriskSaysUI.HOLD_AGAIN
			page._choose(int(row[j]))
		while lead and page._phase == "watch":
			page._process(2)
		if page._phase != "matched":
			return "Row %d was not matched: %s" % [i, page._hint.text]
		page._process(3.2)
	return ""

func test_save() -> String:
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 1, 2, 3]}}
	GameState.asterisk_says = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.asterisk_says != book:
		return "Lost turns."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), AsteriskSays.COUNT):
		return "Too many players."
	for bad: Variant in [null, [], 1, {"day": -1, "done": {}}, {"day": SurveyNails.LIMIT + 1, "done": {}},
			{"day": 0.0, "done": {}}, {"day": 0, "done": {}, "extra": 1}, {"day": day, "done": []},
			{"day": day, "done": {"nobody": [1]}}, {"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}},
			{"day": 0, "done": {ME: [-1]}}, {"day": 0, "done": {ME: [4]}}, {"day": day, "done": {ME: [1, 1]}}]:
		data.asterisk_says = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.asterisk_says = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.asterisk_says.done.is_empty():
		return "Another day counted."
	data.erase("asterisk_says")
	if GameState.farm_from_dict(data) != "" or not GameState.asterisk_says.is_empty():
		return "Old save."
	GameState.asterisk_says = book
	GameState.guest_ids["key"] = "player_2"
	GameState.asterisk_says.done["player_2"] = [1]
	var signals := []
	GameState.asterisk_says_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in GameState.asterisk_says.done:
		return "Forgotten friend kept a turn."
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	return "" if GameState.asterisk_says.is_empty() else "Turns crossed farms."

func test_panel() -> String:
	var root := GameState.get_tree().root
	var held := [root.content_scale_size, root.content_scale_factor, MinigameSettings.mode(), GameSettings.reduced_effects(),
		GameSettings.text_size(), GameSettings.sound_volume(), GameClock.paused, GameClock.elapsed_days, RoverController.input_blocked]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	FarmBorders.open_ground(384)
	GameClock.paused = true
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	await root.get_tree().process_frame
	var problem := ""
	for mode: int in [1, 2, 3, 0]:
		MinigameSettings.set_mode(mode)
		GameSettings.set_reduced_effects(mode == 0)
		var day := 1
		while day < 800 and (GoatSteps.rarity(384, day, 0) != ["common", "legendary", "rare", "uncommon"][mode] or not AsteriskSays.place(GameState, 0, day).is_finite()):
			day += 1
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		var page := await _open(root, day)
		problem = await _buttons(page, mode)
		page.close()
		await root.get_tree().process_frame
		if problem != "":
			break
	if problem == "":
		problem = await _idle(root)
	if problem == "":
		problem = await _replies(root)
		FarmCommands.guest = false
		FarmCommands.remote = Callable()
	CoopWalkers.out.assign(out)
	root.content_scale_size = held[0]
	root.content_scale_factor = held[1]
	MinigameSettings.set_mode(held[2])
	GameSettings.set_reduced_effects(held[3])
	GameSettings.set_text_size(held[4])
	GameSettings.set_sound_volume(held[5])
	GameClock.paused = held[6]
	GameClock.elapsed_days = held[7]
	RoverController.input_blocked = held[8]
	return problem

class TestPage extends AsteriskSaysUI:
	var notes: Array[int] = []

	func _play(move: int) -> void:
		notes.append(move)
		super._play(move)

func _open(root: Window, day: int) -> TestPage:
	CoopWalkers.stand(ME, ForageView._ground(AsteriskSays.place(GameState, 0, day)))
	FarmBorders.open_ground(GameState.world_seed)
	var page := TestPage.new()
	root.add_child(page)
	page.set_process(false)
	page.start(0, day)
	for frame: int in 4:
		await root.get_tree().process_frame
	return page

func _double_click_go(page: TestPage) -> void:
	var input := Clicks.new()
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = page._go.get_global_rect().get_center()
	mouse.global_position = mouse.position
	input._press(page._go, "mouse")
	await page.get_tree().process_frame
	mouse.double_click = true
	input._key(page.get_tree().root, mouse)

func _buttons(page: TestPage, mode: int) -> String:
	var input := Clicks.new()
	if not page._ticket or not page._go.has_focus() or not page.get_rect().encloses(page._panel.get_global_rect()):
		return "No turn, focus or room. " + page._hint.text
	input._press(page._go, "key")
	if page._phase not in ["ready", "off"]:
		return "Opening press acted."
	page._process(0.1)
	page._axes[JOY_AXIS_LEFT_X] = 1
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 0.95
	page.get_viewport().push_input(stick, true)
	if not page._go.has_focus():
		return "A held stick moved focus."
	stick.axis_value = 0
	page.get_viewport().push_input(stick, true)
	if mode == Mode.STANDARD:
		await _double_click_go(page)
		if page._closed or page._phase != "watch":
			return "A double click on Watch stopped the watch."
	else:
		input._press(page._go, "key")
	if mode == Mode.OFF:
		return "" if page._phase == "done" else "Off needed a puzzle."
	GameState._asterisk_turns[ME].from = 0
	var tap := InputEventJoypadButton.new()
	tap.button_index = JOY_BUTTON_A
	for i: int in 2:
		var lead := i == 1 and page._tier == "legendary"
		var row := page._rows[i]
		if lead:
			row = "1".repeat(row.length())
		else:
			for j: int in row.length():
				if j == 1:
					input._key(page.get_tree().root, tap)
					if page._closed or page._phase != "watch":
						return "An extra tap stopped the watch."
				if page._shown != j + 1 or GoatSteps.MOVES[int(row[j]) - 1] not in page._hint.text:
					return "Wrong move shown."
				var animal := page._goat.animal
				var before := [animal.rotation, animal.head.position, animal.feet[2].position]
				page._process(GoatSteps.beat(mode) * 0.35)
				if (before == [animal.rotation, animal.head.position, animal.feet[2].position]) != GameSettings.reduced_effects():
					return "Wrong movement."
				page._process(GoatSteps.beat(mode) * 0.66)
				if page._tier == "rare" and j + 1 == row.length() / 2:
					if "Wait" not in page._hint.text:
						return "No hesitation."
					page._process(GoatSteps.PAUSE)
		for frame: int in 3:
			await page.get_tree().process_frame
		if not page.get_rect().encloses(page._panel.get_global_rect()) or not page._keys.get_child(0).has_focus():
			return "No room or focus on the moves."
		if not lead:
			page.notes.clear()
			var looked := page._looks
			input._press(page._keys.get_child(int(row[0]) % 3), "mouse")
			if page._mine != "":
				return "A miss advanced."
			if page._sign_at(0) != 0 or "isn't the one. Try again" not in page._hint.text:
				return "A miss showed the right sign: " + page._hint.text
			if not page.notes.is_empty():
				return "A miss played a move."
			if page._looks != looked + 1:
				return "A wrong press was free."
			page._go.grab_focus()
			input._press(page._go, "key")
			if page._looks != looked + 2 or page._phase != "watch":
				return "Could not see the moves again."
			while page._phase == "watch":
				page._process(2)
		for j: int in row.length():
			var key := page._keys.get_child(int(row[j]) - 1) as Button
			key.grab_focus()
			input._press(key, ["mouse", "pad", "key"][j % 3])
			if page._mine != row.left(j + 1):
				return "Lost input at %d." % j
			if not lead and (page.notes.is_empty() or page.notes.back() != int(row[j])):
				return "Wrong sound for a matched move."
		if lead:
			if page._rows[1] != row or page._phase != "watch":
				return "The goat didn't copy."
			for j: int in row.length():
				page._process(2)
		input._key(page.get_tree().root, tap)
		if page._closed or page._phase != "matched":
			return "An extra tap lost the matched row."
		page._process(3.2)
	return "" if page._phase == "done" and "Husbandry XP" in page._hint.text and not page._sound.playing else "Failed or made noise."

## Play test: the page closed 180 seconds after it opened, whatever the player was doing.
func _idle(root: Window) -> String:
	var input := Clicks.new()
	MinigameSettings.set_mode(Mode.STANDARD)
	GameState.asterisk_says = {}
	var page := await _open(root, GameClock.get_day_index())
	var said: Array[String] = []
	page.done.connect(func(words: String) -> void: said.append(words))
	page._process(0.1)
	input._press(page._go, "key")
	while page._phase == "watch":
		page._process(2)
	await root.get_tree().process_frame
	var wrong := page._keys.get_child(int(page._rows[0][0]) % 3) as Button
	for i: int in 3:
		page._process(100)
		if page._closed:
			return "Closed on a player who was pressing."
		GameState._asterisk_turns[ME].until = Time.get_ticks_msec() + 500
		input._press(wrong, "mouse")
		if GameState._asterisk_turns[ME].until < Time.get_ticks_msec() + 175000:
			return "The host was not told to hold the turn."
	page._process(GoatSteps.WAIT + 1)
	return "" if page._closed and said == [AsteriskSaysUI.IDLE] and ME not in GameState._asterisk_turns else "Left alone, it should close and say why: %s" % str(said)

func _replies(root: Window) -> String:
	var input := Clicks.new()
	var day := GameClock.get_day_index()
	GameState.asterisk_says = {}
	var host := {"hold": &"", "sent": [], "start": [null, {"ok": true, "ticket": 77, "level": 1, "mode": Mode.OFF}],
		"finish": [null, {"ok": false, "reason": "Give her a moment."}, null]}
	# A host clock left by an earlier test would turn the day under a new page.
	GameClock._host_days = GameClock.elapsed_days
	GameClock._host_limit = GameClock.elapsed_days
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args.duplicate()])
		if action == &"asterisk_cancel":
			return ""
		if host.hold != &"":
			while host.hold == action:
				await root.get_tree().process_frame
			return {"ok": true, "ticket": 78, "level": 1, "mode": Mode.OFF, "xp": 5}
		return host.start.pop_front() if action == &"asterisk_start" else host.finish.pop_front()
	for how: String in ["esc", "pad", "close", "load"]:
		host.sent.clear()
		host.hold = &"asterisk_finish" if how in ["pad", "load"] else &"asterisk_start"
		var pending := await _open(root, day)
		pending._process(0.1)
		if host.hold == &"asterisk_finish":
			await _double_click_go(pending)
		input._press(pending._go, "pad")
		if pending._closed:
			host.hold = &""
			return "An extra tap closed the page before the host replied."
		var cancel_id := 78 if host.hold == &"asterisk_finish" else pending._page_id
		if how == "load":
			GameState.farm_loaded.emit()
		elif how == "close":
			input._press(pending._back, "mouse")
		elif how == "pad":
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_B
			input._key(root, pad)
		else:
			var cancel := InputEventAction.new()
			cancel.action = &"ui_cancel"
			input._key(root, cancel)
		host.hold = &""
		if not pending._closed or [&"asterisk_cancel", [cancel_id]] not in host.sent:
			pending.close()
			return "Pending turn stayed after " + how
		await root.get_tree().process_frame
	var page := await _open(root, day)
	page._process(0.1)
	var problem := ""
	if not page._lost or not page._go.has_focus():
		problem = "No start retry."
	for i: int in 4:
		input._press(page._go, "key")
		if i == 1 and (not page._lost or page._go.text != "Ask again"):
			problem = "Lost finish was a refusal."
		if i == 2 and (page._lost or page._hint.text != "Give her a moment."):
			problem = "No refusal reason."
	GameState.asterisk_says = {"day": day, "done": {ME: [0]}}
	page._process(0.1)
	if page._pending or page._phase != "done" or host.sent.count([&"asterisk_finish", [77, 0]]) != 3:
		problem = "Changed the answer or missed the sync."
	page.close()
	return problem
