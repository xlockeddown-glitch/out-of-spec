extends RefCounted

const Book: GDScript = preload("res://tests/test_burrow_book.gd")
const Doors: GDScript = preload("res://tests/test_burrow_book_ui.gd")
const Bench: GDScript = preload("res://tests/test_curio_bench_ui.gd")
const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const KIND: String = Book.KIND
const Bridge: GDScript = preload("res://tests/test_bridge.gd")
const World: GDScript = preload("res://tests/test_claim_world.gd")
const Shift: GDScript = preload("res://tests/test_sticks_ui.gd")
const Beds: GDScript = preload("res://tests/test_burrow_bed_ui.gd")
const Text: GDScript = preload("res://tests/test_text_size.gd")
const GREETED: Dictionary = {"step": 5, "boots": true, "met": true, "read": true, "said": "who", "day": 1}


func test_wendells_page_at_large_type() -> String:
	var mode: int = MinigameSettings.mode()
	var result: String = await Text.new()._at(1.25, func() -> String:
		return await Shift.new()._in_the_room(_log))
	MinigameSettings.set_mode(mode)
	return result


func _press(world: World, pad: bool) -> void:
	world._tree().root.push_input(Beds.new()._pad(JOY_BUTTON_A) if pad else world._press(KEY_ENTER))
	await world._frames(3)


func _log(world: World, scene: WalkAreaScene) -> String:
	GameClock.elapsed_days = 6.25
	scene.walker.position = scene.area.cell_to_world(BShift.CELLS.book)
	await world._frames(3)
	scene.use_nearest()
	await world._frames(3)
	var page: SticksUI = Shift.new()._screen(world)
	if page == null or page.button_for("log") != null or GameState.sticks_step("log", 7).ok:
		return "The log needs a greeting."
	GameState.sticks_state = GREETED.duplicate()
	GameState.sticks_changed.emit()
	var xp: int = GameState.skill_xp("uncertainty")
	MinigameSettings.set_mode(MinigameSettings.Mode.RELAXED)
	for day: int in [7, 8, 9, 20]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
		await world._frames(3)
		if page.button_for("log") == null or Text.new()._outside(page) != "":
			return "No room to log on day %d. %s" % [day, Text.new()._outside(page)]
		if page._count.text.contains("Yesterday") != (day == 9):
			return "Wrong line on the page: " + page._count.text
		page.button_for("log").grab_focus()
		await _press(world, day == 8)
		if day != 20:
			var gauge: HoldTheReading = page.get_node_or_null("HoldTheReading")
			if gauge == null or gauge.band() <= HoldTheReading.BASE_BAND or Text.new()._outside(gauge) != "":
				return "Expected the relaxed gauge."
			if day == 7:
				GameClock.elapsed_days += 1.0
				gauge.skip()
				if GameState.sticks_state != GREETED or not page._message.text.contains(SticksCase.line("urn_old")):
					return "Yesterday's gauge wrote a line."
				continue
			if gauge.result_line != "Reading taken.":
				return "The gauge claimed a log entry before the host agreed."
			if day == 8:
				await _press(world, true)
				if not gauge.is_held():
					return "A did not lift the bracket."
				for tick: int in 400:
					if gauge._stage == HoldTheReading.Stage.RESULT:
						break
					gauge.advance(0.5)
				if gauge._hint_label.text != SticksCase.line("urn_result") or SticksCase.line("urn_result").contains("smaller"):
					return "The shift log's gauge said '%s'." % gauge._hint_label.text
				gauge.advance(15.0)
			else:
				world._tree().root.push_input(world._press(KEY_ESCAPE))
		await world._frames(3)
		if "written" not in page._message.text.to_lower():
			return "No confirmation after the host logged the reading."
		xp += 30
		var again: Dictionary = GameState.sticks_step("log", day)
		if again.ok or again.line != SticksCase.line("urn_again") or GameState.skill_xp("uncertainty") != xp:
			return "Only the first reading should pay. %s" % again
		if not page._count.text.contains("Today") or page.button_for("log") != null or GameState.sticks_state.step != 5:
			return "Wendell lost the line or moved the story."
		if day == 9:
			MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
	return Text.new()._outside(page)


func test_the_third_story_round_and_later_evenings() -> String:
	return await Text.new()._at(1.25, func() -> String:
		return await Beds.new()._in_the_house("beds", _doors))


func _doors(world: World, scene: WalkAreaScene) -> String:
	var book: Dictionary = Book.new()._book()
	GameState.burrow_end_state = book
	GameState.burrow_end_changed.emit()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 20.0)
	var ui: Doors = Doors.new()
	var page: BurrowBookUI = await ui._open(world, scene, "bays")
	if page == null:
		return "The doors never opened."
	var xp: int = GameState.skill_xp("husbandry")
	for day: int in [7, 8, 9, 10, 11, 22]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 20.0)
		await world._frames(3)
		var seen: int = BurrowBook.at_home(KIND, 6, day)
		if day > 9:
			if day == 10:
				page._buttons.more.grab_focus()
				await _press(world, false)
				page._buttons.write.grab_focus()
				GameClock.elapsed_days += 1.0
				await _press(world, true)
				if page._choice != -1 or not page._message.text.contains("over") or book.has("doors_day"):
					return "A count crossed into the next evening."
				GameClock.elapsed_days -= 1.0
				await world._frames(3)
			var held: Dictionary = book.duplicate(true)
			if GameState.burrow_round(KIND, day - 1, seen).ok or GameState.burrow_round(KIND, day, (seen + 1) % 7).ok or book != held:
				return "A stale or wrong count wrote in the book."
		page._buttons.more.grab_focus()
		for i: int in seen + 1:
			await _press(world, day % 2 == 0)
		if page._buttons.write.disabled or page._choice != seen:
			return "No pencil for day %d." % day
		page._buttons.write.grab_focus()
		await _press(world, day % 2 == 0)
		if ui._fits(page) != "" or book.stage != ("walkout" if day < 9 else "counted"):
			return "The count changed the story or did not fit on day %d. %s" % [day, ui._fits(page)]
		if day > 9:
			xp += 30
			if book.day != 9 or book.rounds[KIND].size() != 3 or book.rounds[KIND].back().day != day:
				return "The three rows or story date moved."
			if not page._buttons.more.disabled or page._message.text != PlayerText.glue(BurrowCase.line("round/logged")):
				return "The book must say it is done."
			if GameState.burrow_round(KIND, day, seen).ok:
				return "The same doors were accepted twice."
		if GameState.skill_xp("husbandry") != xp:
			return "Wrong XP for count on day %d." % day
	# By day the buttons wait, and the book says why. At dusk the line goes.
	GameClock.elapsed_days = GameClock.elapsed_at_hour(23, 12.0)
	await world._frames(3)
	page._choose(0)
	var dusk: String = PlayerText.glue(BurrowCase.line("round/dusk"))
	if page._up or not page._buttons.write.disabled or page._message.text != dusk or ui._fits(page) != "":
		return "No word on why the doors wait. '%s' %s" % [page._message.text, ui._fits(page)]
	GameClock.elapsed_days = GameClock.elapsed_at_hour(23, 20.0)
	await world._frames(3)
	if not page._up or page._message.text == dusk:
		return "The dusk line stayed up after dusk."
	return ""


static func piece_for(seed_value: int, day: int, featured: bool = true) -> Dictionary:
	var want: String = CurioCase.featured(seed_value, day)
	for index: int in CurioCase.finds_per_day():
		var piece: Dictionary = CurioCase.find(seed_value, day, index)
		if (piece.kind == want) == featured:
			return piece
	return {}


func test_bench_by_keys_and_pad() -> String:
	var ui: Bench = Bench.new()
	return await Text.new()._at(1.25, func() -> String:
		return await ui._run(func() -> void:
			GameState.hullabaloo_state = {"stage": "shelved", "clock_done": true}
			var story: Dictionary = GameState.hullabaloo_state.duplicate(true)
			var xp: int = GameState.skill_xp("calibration")
			ConversationUI.open_for(ui._holder, Hullabaloo.BUNTING)
			await ui._frames()
			var talk: Node = ui._tree.get_first_node_in_group(ConversationUI.GROUP)
			if talk == null:
				ui._problems.append("Bunting did not answer.")
				return
			var callout: String = CurioCase.announcement(Bench.SEED, 7, true)
			if not preload("res://tests/test_hullabaloo_people.gd").new()._conv_text(talk).contains(PlayerText.glue(callout)):
				ui._problems.append("Bunting missed the featured box.")
			talk.free()
			ui._open()
			if not ui._text().contains(CurioCase.announcement(Bench.SEED, 7)):
				ui._problems.append("An empty bench needs the sign too.")
			for day: int in [7, 8, 19]:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 9.0)
				GameState.shuttle_trips[GameState.local_player_id].ends_at = GameClock.elapsed_days + 0.5
				var piece: Dictionary = piece_for(Bench.SEED, day)
				var test_id: String = CurioCase.kind(piece.kind).test
				GameState.curios = CurioCase.with_carried(GameState.curios, piece.curio, GameState.local_player_id)
				ui._open()
				ui._button(test_id).grab_focus()
				ui._key(KEY_ENTER)
				ui._type(ui._solve(piece).answer, piece.kind)
				if day == 7:
					var before: Dictionary = GameState.curios.duplicate(true)
					GameClock.elapsed_days += 1.0
					GameClock.guest_time_shown.emit()
					ui._pad(JOY_BUTTON_A)
					if GameState.curios != before or not ui._text().contains(CurioCase.line("fresh")):
						ui._problems.append("The stale test was not returned.")
					GameClock.elapsed_days -= 1.0
					ui._open()
					ui._press(test_id)
					ui._type(ui._solve(piece).answer, piece.kind)
				if day == 8:
					ui._key(KEY_ENTER)
				else:
					ui._pad(JOY_BUTTON_A)
				await ui._frames()
				xp += 30
				var again: Dictionary = GameState.test_curio(piece.curio, test_id, ui._solve(piece).answer)
				if again.ok or GameState.skill_xp("calibration") != xp or not ui._text().contains(CurioCase.line("tested")):
					ui._problems.append("Wrong pay or receipt on day %d. %s" % [day, ui._text()])
				if day == 7 and not ui._screen._boasts.text.begins_with("1 Boast "):
					ui._problems.append("Wrong singular: " + ui._screen._boasts.text)
				if GameState.hullabaloo_state != story:
					ui._problems.append("The daily box changed Otto's story.")
				await ui._check_fit(1.25, piece)
				if day == 19:
					# Let a friend's receipt reach _ask before the shelf update.
					GameState.curios = CurioCase.with_carried({}, piece.curio, GameState.local_player_id)
					ui._open()
					ui._press(test_id)
					FarmCommands.remote = func(_action: StringName, _args: Array) -> Dictionary:
						return {"ok": false, "reason": CurioCase.line("already")}
					FarmCommands.guest = true
					ui._screen._ask(test_id, ui._solve(piece).answer)
					FarmCommands.guest = false
					if ui._screen._featured.text != CurioCase.line("already"):
						ui._problems.append("Repeated featured box: " + ui._screen._featured.text)
					await ui._check_fit(1.25, piece)))


func test_other_kind_and_a_full_boast_card() -> String:
	return preload("res://tests/test_curio_case.gd").new()._on_moon(func(farm: Farm) -> String:
		var day: int = GameClock.get_day_index()
		var xp: int = farm.skill_xp("calibration")
		farm.boasts = {"total": 6, "day": day, "today": 6}
		for match_kind: bool in [false, true]:
			var piece: Dictionary = piece_for(farm.world_seed, day, match_kind)
			if piece.is_empty() or farm.take_hullabaloo_find(piece.id, day) != "":
				return "Need a real box of each kind."
			var test_id: String = CurioCase.kind(piece.kind).test
			var answer: float = CurioCase.solve(piece.kind, piece.readings, piece.claim).answer
			if farm.test_curio(piece.curio, test_id, answer + 55.5).get("right", true) or farm.skill_xp("calibration") != xp:
				return "A wrong answer paid."
			var reply: Dictionary = farm.test_curio(piece.curio, test_id, answer)
			if not reply.right or reply.boast != 0 or farm.boasts.total != 6:
				return "The stamp or cap changed."
			if farm.skill_xp("calibration") != xp + (30 if match_kind else 0):
				return "Only the featured kind should pay, even after six Boasts."
		# An older gadget can have a fresh test. It still gets its ordinary stamp.
		for earlier: int in range(1, day):
			for index: int in CurioCase.finds_per_day():
				var next: Dictionary = CurioCase.find(farm.world_seed, earlier, index)
				if next.kind != CurioCase.featured(farm.world_seed, day):
					continue
				farm.curios = CurioCase.with_carried(farm.curios, next.curio, farm.local_player_id)
				var solved: Dictionary = CurioCase.solve(next.kind, next.readings, next.claim)
				var stamped: Dictionary = farm.test_curio(next.curio, CurioCase.kind(next.kind).test, solved.answer)
				if not stamped.right or not stamped.text.contains(CurioCase.line("already")) or farm.skill_xp("calibration") != xp + 30:
					return "A second box of the same kind must still get its stamp, without XP."
				return ""
		return "Need another box of the same kind.")


func test_a_year_of_possible_jobs() -> String:
	var held: float = GameClock.elapsed_days
	var why: String = _year()
	GameClock.elapsed_days = held
	return why


func _year() -> String:
	var rng := RandomNumberGenerator.new()
	var kinds: Dictionary = {}
	for day: int in range(1, 366):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 20.0)
		var count: int = 0
		for door: int in range(1, 7):
			count += int(not BurrowBook.is_closed(KIND, door, day))
		if count != BurrowBook.at_home(KIND, 6, day) or SpiderHabits.part_now(KIND) == SpiderHabits.Part.DAY:
			return "No count on day %d." % day
		var piece: Dictionary = piece_for(706, day)
		if piece.is_empty() or not CurioCase.announcement(706, day, true).ends_with("!"):
			return "Bunting advertised a missing box on day %d." % day
		kinds[piece.kind] = true
		rng.seed = SticksCase.gauge_seed(706, day)
		if rng.seed == SticksCase.gauge_seed(707, day) or rng.seed == SticksCase.gauge_seed(706, day - 1):
			return "The gauge ignored the farm or day."
		var phases: Array[float] = []
		for wave: int in HoldTheReading.WAVE_HZ.size():
			phases.append(rng.randf())
		for tick: int in 121:
			if absf(HoldTheReading.reading_at(tick * 0.1, tick / 120.0, phases)) > 1.0:
				return "The gauge left the scale."
	return "" if kinds.has_all(CurioCase.KINDS) else "The feature never changed."


func test_old_single_combined_and_broken_days() -> String:
	var bridge: Bridge = Bridge.new()
	return bridge._first._with_farm(func(farm: Farm, walkers: Node) -> String:
		var why: String = bridge._to(farm, walkers, "misfit")
		if why != "":
			return why
		farm.burrow_end_state = Book.new()._counted()
		farm.boasts = {"day": 0, "today": 1, "total": 1}
		var clean: Dictionary = farm.farm_to_dict()
		var keys: Dictionary = {"sticks_state": "logged_day", "burrow_end_state": "doors_day", "boasts": "featured_day"}
		for mask: int in 16:
			var save: Dictionary = clean.duplicate(true)
			if not (mask & 8):
				save.sticks_state.erase(BridgeCase.KEY)
			var bit: int = 1
			for field: String in keys:
				if mask & bit:
					save[field][keys[field]] = 0
				bit *= 2
			why = farm.farm_from_dict(bytes_to_var(var_to_bytes(save)))
			for field: String in keys:
				if why != "" or farm.get(field) != save[field]:
					return "Lost %s on load %d. %s" % [field, mask, why]
		for field: String in keys:
			for bad: Variant in [false, -1, 1.0, null, "2", []]:
				var broken: Dictionary = clean.duplicate(true)
				broken[field][keys[field]] = bad
				if farm.farm_from_dict(broken) == "":
					return "Accepted %s in %s." % [bad, field]
		return "")


func test_one_group_is_enough_for_the_whole_farm() -> String:
	return preload("res://tests/test_burrow_homes.gd").new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		var book: Dictionary = Book.new()._counted()
		book.homes[Book.OTHER] = {"count": 4, "day": 1, "walk": 2.5}
		farm.burrow_end_state = book
		GameClock.elapsed_days = GameClock.elapsed_at_hour(21, 20.0)
		var first: Dictionary = farm.burrow_round(Book.OTHER, 21, BurrowBook.at_home(Book.OTHER, 4, 21))
		var held: Dictionary = book.duplicate(true)
		var again: Dictionary = farm.burrow_round(KIND, 21, BurrowBook.at_home(KIND, 6, 21))
		if not first.ok or again.ok or held != book or farm.skill_xp("husbandry") != 30:
			return "Different bays paid or wrote twice. %s %s" % [first, again]
		return "")


## The gauge's result text and score ("text|score") at the end of a run, with `said` as its override.
func _gauge_result(said: String) -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var gauge: HoldTheReading = preload("res://ui/minigames/hold_the_reading.tscn").instantiate()
	root.add_child(gauge)
	gauge.result_line = said
	gauge.play(0.5, MinigameSettings.Mode.RELAXED, 7)
	gauge.hold(true)
	for tick: int in 400:
		if gauge._stage == HoldTheReading.Stage.RESULT:
			break
		gauge.advance(0.5)
	var shown: String = gauge._hint_label.text
	var score: int = gauge._score
	gauge.free()
	return "%s|%d" % [shown, score]


func test_the_calibration_gauge_keeps_its_own_result_text() -> String:
	var result: String = _gauge_result("")
	var shown: String = result.get_slice("|", 0)
	var score: int = int(result.get_slice("|", 1))
	if shown != MinigameScore.result_text(score, MinigameScore.HOLD_THE_READING) or not shown.contains("score"):
		return "The calibration use lost its result text: '%s'" % shown
	var urn: String = _gauge_result(SticksCase.line("urn_result")).get_slice("|", 0)
	if urn != SticksCase.line("urn_result") or urn.contains("smaller") or urn == "":
		return "The shift log says '%s'." % urn
	return ""


func test_a_clock_set_back_repays_none_of_the_three() -> String:
	return preload("res://tests/test_burrow_homes.gd").new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		# Check a rewind across the story rounds and another after them.
		for today: int in [10, 21]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(today, 12.0)
			for ahead: int in [-3, 0, 1]:
				farm.sticks_state = GREETED.duplicate()
				farm.sticks_state.logged_day = today + ahead
				farm.burrow_end_state = Book.new()._counted()
				farm.burrow_end_state.doors_day = today + ahead
				farm.boasts = {"total": 1, "day": 0, "today": 1, "featured_day": today + ahead}
				farm.update_quests_on_load()
				var want: int = mini(today + ahead, today)
				if farm.sticks_state.logged_day != want or farm.burrow_end_state.doors_day != want or farm.boasts.featured_day != want:
					return "Days %d, %d and %d, not %d, after a clock set back by %d." % [farm.sticks_state.logged_day, farm.burrow_end_state.doors_day, farm.boasts.featured_day, want, -ahead]
		# Day 22 was paid before winding back to day 21.
		var current: int = GameClock.get_day_index()
		for day: int in [current, current + 1]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 20.0)
			var why: String = _try_jobs(farm, day, day == current + 1)
			if why != "":
				return why
		return "")


func _try_jobs(farm: Farm, day: int, pay: bool) -> String:
	var walkers: Node = farm._walkers()
	var who: String = farm.local_player_id
	farm.player_places.erase(who)
	walkers.on_moon.erase(who)
	var at: Vector3 = WalkArea.get_area(BShift.ID).cell_to_world(BShift.CELLS.book)
	walkers.enter_area(who, BShift.ID, [at.x, at.y, at.z, 0.0, 0.0])
	var urn: Dictionary = farm.sticks_step("log", day)
	Book.HomesTest.new()._stand(walkers, who, "bays")
	var doors: Dictionary = farm.burrow_round(KIND, day, BurrowBook.at_home(KIND, 6, day))
	walkers.leave_area(who)
	farm.player_places[who] = [Shuttle.HULLABALOO, 0]
	at = HullabalooTown.spot(HullabalooHub.READ_AT.Bench)
	walkers.on_moon[who] = {"moon": Shuttle.HULLABALOO, "pose": [at.x, at.y, at.z, 0.0, 0.0]}
	var piece: Dictionary = piece_for(farm.world_seed, day)
	if piece.is_empty():
		return "No featured box on day %d." % day
	# A repeat of the very same box is refused. A different one can still get a stamp.
	if pay:
		farm.curios = CurioCase.with_carried(farm.curios, piece.curio, who)
	else:
		farm.curios = CurioCase.with_shelved({}, farm.world_seed, piece.curio)[0]
	var answer: float = CurioCase.solve(piece.kind, piece.readings, piece.claim).answer
	var box: Dictionary = farm.test_curio(piece.curio, CurioCase.kind(piece.kind).test, answer)
	if not pay and [urn.line, doors.line, box.get("reason")] != [SticksCase.line("urn_again"), BurrowCase.line("round/logged"), CurioCase.line("already")]:
		return "Wrong refusal after winding back: %s %s %s" % [urn, doors, box]
	if [urn.ok, doors.ok, box.ok] != [pay, pay, pay] or (pay and not box.right):
		return "Wrong result on day %d: %s %s %s" % [day, urn, doors, box]
	for skill: String in ["uncertainty", "husbandry", "calibration"]:
		if farm.skill_xp(skill, who) != (30 if pay else 0):
			return "Wrong %s pay on day %d." % [skill, day]
	if [farm.sticks_state.logged_day, farm.burrow_end_state.doors_day, farm.boasts.featured_day] != [day, day, day]:
		return "The three jobs did not record day %d." % day
	return ""
