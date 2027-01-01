extends RefCounted
## Slice 1017: Twenty Bricks, the row that shows how small size errors add up.

const Q := preload("res://scripts/quest/brick_row_quest.gd")
const H := preload("res://scripts/world/hairbreadth.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(844, 390)]
const HOST: String = GameState.HOST_PLAYER_ID
const ID := Q.ID
## Everything a player does, with the stage it leads to.
const ROUTE: Array = [[&"side_step", "talk", "asked"], [&"side_read", 0, "asked"], [&"side_read", 1, "asked"], [&"side_read", 2, "asked"],
	[&"side_read", 3, "asked"], [&"side_read", 4, "asked"], [&"side_answer", 5004.0, "predicted"], [&"side_step", "play", "predicted"],
	[&"side_step", "play", "predicted"], [&"side_step", "play", "predicted"], [&"side_step", "play", "laid"], [&"side_answer", 6.0, "worst"],
	[&"side_read", 2, "worst"], [&"side_read", 0, "worst"], [&"side_read", 1, "worst"], [&"side_read", 3, "worst"], [&"side_read", 4, "worst"],
	[&"side_answer", 1.3, "likely"], [&"side_choose", "mixed", "kept"]]

var keys := preload("res://tests/test_frostline_clock.gd").new()


## Puts someone where the next step is done.
func _stand(farm: Node, who: String, area: String = H.ID) -> void:
	var spot: String = "lintel" if farm.side_state[ID].stage in ["", "likely"] else "bench"
	var at: Vector3 = WalkArea.get_area(H.ID).cell_to_world(H.CELLS[spot])
	farm.player_places.erase(who)
	farm._walkers().on_moon.erase(who)
	farm._walkers().in_area[who] = {"area": area, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


## A farm that was just offered the quest.
func _on_farm(body: Callable) -> String:
	return keys._solo(func(farm: Node) -> String:
		Offers._before_bricks(farm)
		farm.side_quests()
		return body.call(farm))


## Does the things on the route from number `from` up to `count`.
func _go(farm: Node, count: int, from: int = 0) -> String:
	for n: int in range(from, count):
		_stand(farm, HOST)
		var reply: Dictionary = farm.call(ROUTE[n][0], ID, ROUTE[n][1])
		if not reply.ok or farm.side_state[ID].stage != ROUTE[n][2]:
			return "Step %d, %s, gave %s at '%s'." % [n, ROUTE[n], reply, farm.side_state[ID].stage]
	return ""


func test_the_rows_add_up() -> String:
	var d: Dictionary = Q.tune()
	var lengths: Array = [Q.count(), Q.drawn_row(), Q.typical_row(), Q.most_mm(), Q.usual_mm()]
	if lengths != [20, 5000.0, 5004.0, 6.0, snappedf(sqrt(20.0) * 0.3, 0.1)]:
		return "Wrong lengths: %s." % [lengths]
	var first: Array[int] = Q.sizes("own").slice(0, Q.FIVE)
	if Q.sum(first) != Q.FIVE * int(d.typical) or first.max() != d.typical + d.give or first.min() != d.typical - d.give:
		return "The five measured bricks, %s, don't show the average and both ends." % [first]
	var off: Array[float] = []
	for row: Variant in ["own", 0, 1, 2, 3, 4]:
		var bricks := Q.sizes(row)
		for size: int in bricks:
			if absi(size - int(d.typical)) > d.give:
				return "Row %s has a brick of %d." % [row, size]
		if bricks.size() != Q.count():
			return "Row %s has %d bricks." % [row, bricks.size()]
		off.append(snappedf(Q.length_mm(bricks) - Q.typical_row(), 0.1))
	var want: Array[float] = [-0.1, 6.0, -6.0, 1.4, -1.3, -0.4]
	for n: int in want.size():
		if not is_equal_approx(off[n], want[n]):
			return "The rows are off by %s." % [off]
	# The question says most: two of the three mixed rows are within the usual amount, and two are off by more than one brick can be.
	var mixed: Array[float] = off.slice(3)
	var within: int = mixed.filter(func(mm: float) -> bool: return absf(mm) <= Q.usual_mm() + 0.001).size()
	return "" if within == 2 and mixed.filter(func(mm: float) -> bool: return absf(mm) > Q.give_mm() + 0.5).size() == 2 else "The mixed rows don't answer the question: %s." % [off]


## What Lintel is told has to be true for rows that nobody chose.
func test_most_random_rows_are_that_close() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1017
	var d: Dictionary = Q.tune()
	var usual: int = 0
	var fits: int = 0
	const MANY: int = 4000
	for n: int in MANY:
		var over: int = 0
		for brick: int in Q.count():
			over += rng.randi_range(int(d.typical - d.give), int(d.typical + d.give))
		usual += int(absf(over / 10.0 - 4.0) <= Q.usual_mm() + 0.001)
		fits += int(Q.drawn_row() + over / 10.0 <= d.gap_mm.mixed)
	if usual < MANY * 0.7 or usual > MANY * 0.97:
		return "%d of %d rows are within the usual amount." % [usual, MANY]
	return "" if fits > MANY * 0.97 and Q.length_mm(Q.sizes(0)) <= d.gap_mm.longest else "Only %d of %d rows fit." % [fits, MANY]


func test_each_ending_and_its_pay() -> String:
	for pick: String in Q.PICKS:
		var why: String = _on_farm(func(farm: Node) -> String:
			var before: Array = [farm.lab_xp, farm.credits, farm.quest_point_total(HOST), GameClock.elapsed_days]
			var stuck := _go(farm, ROUTE.size() - 1)
			if stuck != "":
				return stuck
			_stand(farm, HOST)
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.stage != "kept" or row.pick != pick or reply.line != Q.line("end_" + pick) or not QuestEngine.is_done(farm, ID) \
					or Q.says(farm) != Q.line("after_" + pick) or farm.side_choose(ID, pick).ok:
				return "Wrong ending for %s: %s." % [pick, reply]
			var now: Array = [farm.lab_xp - 80, farm.credits, farm.quest_point_total(HOST) - 1, GameClock.elapsed_days]
			return "" if now == before else "Pay for %s: %s, was %s." % [pick, now, before])
		if why != "":
			return why
	return ""


func test_wrong_answers_explain_and_cost_once() -> String:
	return _on_farm(func(farm: Node) -> String:
		var done: int = 0
		for question: Array in [[6, {5000.0: "drawing", 5010.0: "longest_only", 250.2: "whole", 5020.0: "average"}],
				[11, {0.3: "one_brick", 10.0: "from_drawing", 12.0: "both_ways", 5010.0: "whole_row", 4.0: "multiply"}],
				[17, {6.0: "too_far", 0.3: "too_close"}]]:
			var stuck := _go(farm, question[0], done)
			if stuck != "":
				return stuck
			done = question[0]
			for value: float in question[1]:
				_stand(farm, HOST)
				var time: float = GameClock.elapsed_days
				var reply: Dictionary = farm.side_answer(ID, value)
				var hint := Q.line(question[1][value])
				var again: Dictionary = farm.side_answer(ID, value)
				if reply.ok or again.ok or reply.line != hint or again.line != hint or hint != Q.card(farm.side_state[ID], false).get("notice", "") \
						or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
					return "%s got '%s', then '%s'." % [value, reply.line, again.line]
		return _go(farm, ROUTE.size(), done))


func test_what_lies_on_the_bench() -> String:
	return _on_farm(func(farm: Node) -> String:
		var own := Q.sizes("own")
		var want: Array = [0, 0, 0, 0, 0, 0, 0, 5, 10, 15, 20, 20, Q.sizes(2), Q.sizes(0), Q.sizes(1), Q.sizes(3), Q.sizes(4), Q.sizes(4)]
		var dots: Dictionary = {10: 1, 11: 1, 12: 2, 17: 6}
		for n: int in want.size():
			var stuck := _go(farm, n + 1, n)
			var here := Q.lying(farm.side_state[ID])
			if stuck != "" or here != (own.slice(0, want[n]) if want[n] is int else want[n]):
				return "%s After step %d: %s." % [stuck, n, here]
			if dots.has(n) and Q.dots(farm.side_state[ID]).size() != dots[n]:
				return "The dial has %d dots after step %d." % [Q.dots(farm.side_state[ID]).size(), n]
		var last := _go(farm, ROUTE.size(), want.size())
		own.sort()
		return last if last != "" or Q.lying(farm.side_state[ID]) == own else "The row was not sorted at the end.")


func test_only_offered_after_the_first_tower_brick() -> String:
	return keys._solo(func(farm: Node) -> String:
		farm.walk_areas[H.ID] = {}
		farm.side_quests()
		_stand(farm, HOST)
		if farm.quest_state.has(ID) or farm.side_step(ID, "talk").ok:
			return "Offered before anyone laid a brick."
		Offers._before_bricks(farm)
		farm.side_quests()
		return "" if Q.offered(farm) and farm.side_step(ID, "talk").ok else "Not offered after the first brick.")


func test_saves_in_the_middle_and_old_saves() -> String:
	for stop: int in [4, 8, 14, 17]:
		var why: String = _on_farm(func(farm: Node) -> String:
			var stuck := _go(farm, stop)
			if stuck != "":
				return stuck
			var save: Dictionary = Offers.new()._saved(farm)
			var row: Dictionary = farm.side_state[ID].duplicate()
			var loaded: String = farm.farm_from_dict(save.duplicate(true))
			if loaded != "" or farm.side_state[ID] != row:
				return "Lost the row on load: %s %s" % [farm.side_state[ID], loaded]
			stuck = _go(farm, ROUTE.size(), stop)
			if stuck != "":
				return stuck
			save.side_state.erase(ID)
			save.quest_state.erase(ID)
			save.quests_known.erase(ID)
			loaded = farm.farm_from_dict(save)
			return "" if loaded == "" and farm.side_state[ID] == SideCase.EMPTY else "An old save failed. " + loaded)
		if why != "":
			return "Stopped at %d: %s" % [stop, why]
	return ""


## The numbers are tuning, so a farm saved with other ones must still load and still finish.
func test_other_numbers_never_refuse_a_save() -> String:
	return _on_farm(func(farm: Node) -> String:
		var stuck := _go(farm, 17)
		_stand(farm, HOST)
		if stuck != "" or farm.side_answer(ID, 6.0).ok:
			return "No wrong answer to save. " + stuck
		var save: Dictionary = Offers.new()._saved(farm)
		var tune: Dictionary = Q.tune()
		var held: Dictionary = tune.duplicate(true)
		tune.merge({"give": 2, "typical": 1, "bricks": 12, "own": held.own.slice(0, 12), "mixed": held.mixed.map(func(row: Array) -> Array: return row.slice(0, 12))}, true)
		var loaded: String = farm.farm_from_dict(save)
		_stand(farm, HOST)
		var card := Q.card(farm.side_state[ID], false)
		var reply: Dictionary = farm.side_answer(ID, Q.usual_mm())
		tune.merge(held, true)
		return "" if loaded == "" and reply.ok and not card.lines.is_empty() else "With other numbers: '%s', %s." % [loaded, reply])


func test_a_guest_does_it_all_and_the_host_checks() -> String:
	var net := preload("res://tests/test_burrow_coop.gd").new()
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_bricks(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		_stand(farm, who)
		for early: Array in [[&"side_answer", 5004.0], [&"side_read", 0], [&"side_step", "play"], [&"side_choose", "mixed"], [&"side_step", "open"]]:
			var reply: Variant = net._ask(guest, early[0], [ID, early[1]])
			if (reply is Dictionary and reply.ok) or farm.side_state[ID].stage != "":
				return "Skipped ahead with %s." % [early]
		for step: Array in ROUTE:
			var before: Dictionary = farm.side_state[ID].duplicate()
			var tried: Array = []
			farm._walkers().in_area.erase(who)
			tried.append(net._ask(guest, step[0], [ID, step[1]]))
			_stand(farm, who, "aquifer_crawl")
			tried.append(farm.call(step[0], ID, step[1], who))
			_stand(farm, who)
			farm._walkers().in_area[who].pose[0] += 6
			tried.append(farm.call(step[0], ID, step[1], who))
			_stand(farm, who)
			farm._in_transit[who] = 1
			tried.append(farm.call(step[0], ID, step[1], who))
			farm._in_transit.erase(who)
			farm._campers[who] = true
			farm._beds().in_bed.append(who)
			tried.append(farm.call(step[0], ID, step[1], who))
			farm._beds().in_bed.erase(who)
			farm._campers.erase(who)
			for n: int in tried.size():
				if tried[n] is Dictionary and tried[n].ok:
					return "%s worked from the wrong place, number %d." % [step, n]
			if farm.side_state[ID] != before:
				return "%s from the wrong place changed the row." % [step]
			var reply: Variant = net._ask(guest, step[0], [ID, step[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != step[2] or farm.side_state[ID].by != who:
				return "The guest's %s gave %s." % [step, reply]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == farm.side_state[ID]):
				return "The guest missed the change after %s." % [step]
			if step == [&"side_read", 3, "worst"]:
				var late: Node = net._join()
				if late == null or Q.lying(late.commands.state.side_state[ID]) != Q.sizes(3):
					return "A late guest sees another row."
		return "" if QuestEngine.is_done(guest.commands.state, ID) else "The guest missed the ending.")


# --- In the town ---------------------------------------------------------------------

## The town with the quest offered and the player at Lintel, who has not said hello yet.
func _in_town(dim: Vector2i, body: Callable) -> String:
	var held := SaveGame.snapshot()
	var yard := Yard.new()
	var root: Window = yard._tree().root
	var kept: Array = [root.size, root.content_scale_size, root.content_scale_aspect, Controls.last_device, GameState.player_places.duplicate(true), GameClock.elapsed_days]
	var why: String = await yard._held(func() -> String:
		root.size = dim
		GameSettings.fill(root)
		GameClock.elapsed_days = 5.25
		GameState.side_state = SideCase.clean()
		GameState.quest_state.erase(ID)
		Offers._before_bricks(GameState)
		GameState.side_quests()
		var config: ConfigFile = GameSettings._config()
		var met: Array = config.get_value("met", GameState.local_player_id, [])
		config.set_value("met", GameState.local_player_id, met.filter(func(person: String) -> bool: return person != "hairbreadth:lintel"))
		var town: WalkAreaScene = yard._scene(H.ID, H.CELLS.lintel)
		_stand(GameState, HOST)
		await keys._physics()
		var wrong: String = await body.call(town)
		town.free()
		CoopWalkers.forget()
		config.set_value("met", GameState.local_player_id, met)
		return wrong)
	root.size = kept[0]
	root.content_scale_size = kept[1]
	root.content_scale_aspect = kept[2]
	Controls.last_device = kept[3]
	GameState.player_places = kept[4]
	GameClock.elapsed_days = kept[5]
	return why + SaveGame.restore(held)


func _use(town: WalkAreaScene, spot: String) -> void:
	town.walker.global_position = town.area.cell_to_world(H.CELLS[spot])
	await keys._physics()
	town._interactions["hairbreadth:" + spot][0].call()
	await keys._frames()


## Opens the page at `spot`, checks that it fits, and presses the buttons.
func _press(town: WalkAreaScene, spot: String, captions: Array, mode: String) -> String:
	await _use(town, spot)
	for n: int in captions.size():
		var page: SideCardUI = keys._page(town)
		if page == null:
			return "No page for '%s'." % captions[n]
		var why: String = await keys._fits(page) if n in [0, captions.size() - 1] else ""
		if why == "":
			why = await keys._use_button(page, captions[n], mode)
		if why != "":
			return why
		page = keys._page(town)
		for line: String in page._said if page != null else []:
			if line in page._shell.note.text:
				return "The page says '%s' twice." % line
	return ""


## The page where the quest was given, after that: where to go, and no key that the host would refuse from there.
func _only_says_where(page: SideCardUI) -> bool:
	return page != null and page._said == [PlayerText.glue(Q.line("way"))] and page._number == null and not page.drawing.visible \
		and page._actions.find_children("*", "Button", true, false).filter(func(key: Button) -> bool: return not key.is_queued_for_deletion()).is_empty()


func _close(town: WalkAreaScene) -> void:
	var page: SideCardUI = keys._page(town)
	if page != null:
		page.free()


func _says(town: WalkAreaScene, line: String) -> bool:
	return town._hint.text in [line, PlayerText.glue(line)]


func test_the_whole_quest_by_hand() -> String:
	for n: int in 3:
		var mode: String = ["mouse", "keys", "pad"][n]
		var dim: Vector2i = SIZES[n % 2]
		var why: String = await _in_town(dim, _by_hand.bind(mode, Q.PICKS[n]))
		if why != "":
			return "%s at %s: %s" % [mode, dim, why]
	return ""


func _by_hand(town: WalkAreaScene, mode: String, pick: String) -> String:
	var bench: BrickRow = town._root.find_child("BrickRow", true, false)
	var hint: Clickable = town._interactions["hairbreadth:bench"][1]
	var answer := SideCase.words("answer")
	var clear := SideCase.words("clear")
	await _use(town, "bench")
	if keys._page(town) != null or not _says(town, Q.line("ask_first")):
		return "The bench said '%s' before Lintel asked." % town._hint.text
	var why: String = await _press(town, "lintel", [Q.line("ask")], mode)
	if why == "" and not _only_says_where(keys._page(town)):
		why = "The page with Lintel offers the work at the bench."
	_close(town)
	if why == "":
		var measure := Q.line("measure")
		why = await _press(town, "bench", [measure, measure, measure, measure, measure,
			"5", "0", "0", "0", answer, clear, "5", "0", "0", "4", answer], mode)
	_close(town)
	if why != "" or not bench._bricks.is_empty() or Q.line("see_lay") not in hint.hint:
		return "Measuring: %s %d bricks, '%s'." % [why, bench._bricks.size(), hint.hint]
	for group: int in 4:
		await _use(town, "bench")
		if keys._page(town) != null or bench._bricks.size() != (group + 1) * 5 or SP811.number(Q.length_mm(Q.sizes("own").slice(0, bench._bricks.size())), 1) not in town._hint.text:
			return "Laying: %d bricks, '%s'." % [bench._bricks.size(), town._hint.text]
	why = await _press(town, "bench", ["6", answer], mode)
	_close(town)
	if why != "":
		return why
	for row: int in [2, 0, 1, 3, 4]:
		why = await _press(town, "bench", [Q.line("lay_" + Q.ROWS[row])], mode)
		if why != "" or keys._page(town) != null or RoverController.input_blocked or bench._shown != Q.sizes(row) or not _says(town, Q.row_line(row)):
			return "Row %d: %s '%s'." % [row, why, town._hint.text]
	why = await _press(town, "bench", [Q.line("about", {"mm": "6.0"}), Q.line("about", {"mm": "1.3"})], mode)
	_close(town)
	if why == "":
		why = await _press(town, "lintel", [Q.line(pick)], mode)
	_close(town)
	if why != "" or bench._end == null or Q.line("see_sorted") not in hint.hint or not QuestEngine.is_done(GameState, ID):
		return "The end: %s '%s'." % [why, hint.hint]
	await _use(town, "lintel")
	return "" if keys._page(town) == null and _says(town, Q.line("after_" + pick)) else "Lintel said '%s'." % town._hint.text


## A second group can be laid, by this player or another one, while the first group is still coming down.
func test_laying_again_before_the_bricks_are_down() -> String:
	return await _in_town(SIZES[0], func(town: WalkAreaScene) -> String:
		var bench: BrickRow = town._root.find_child("BrickRow", true, false)
		for found: int in [1, 3, 7]:
			GameState.side_state[ID].merge({"stage": "predicted", "found": found}, true)
			GameState.side_changed.emit()
		if bench._bricks[14].visible:
			return "The new bricks did not come down one after the other."
		await town.get_tree().create_timer(1.2).timeout
		for n: int in 15:
			if not bench._bricks[n].visible or not bench._bricks[n].position.is_equal_approx(BrickRow.place(n)):
				return "Brick %d is missing." % n
		return "" if bench._bricks.size() == 15 else "%d bricks." % bench._bricks.size())


## A damaged save can say that the quest is over without saying how. It loads, and nothing is blank.
func test_an_ending_without_a_choice() -> String:
	return _on_farm(func(farm: Node) -> String:
		var stuck := _go(farm, ROUTE.size())
		if stuck != "":
			return stuck
		var save: Dictionary = Offers.new()._saved(farm)
		save.side_state[ID].pick = ""
		var loaded: String = farm.farm_from_dict(save)
		var row: Dictionary = farm.side_state[ID]
		if loaded != "" or row.stage != "kept":
			return "It did not load: %s %s" % [loaded, row]
		var said: Array = [Q.says(farm), Q.card(row).lines[0], Q.sign_text(Q.kept_pick(row))]
		return "" if said == [Q.line("after_mixed"), Q.line("end_mixed"), Q.sign_text("mixed")] else str(said))


## Every brick in the row touches the next one, and the needle and the dots show the same length.
func test_the_row_and_the_dial_agree() -> String:
	return await _in_town(SIZES[0], func(town: WalkAreaScene) -> String:
		var bench: BrickRow = town._root.find_child("BrickRow", true, false)
		for row: int in Q.ROWS.size():
			GameState.side_state[ID].merge({"stage": "worst", "found": 1 << row, "value": float(row)}, true)
			GameState.side_changed.emit()
			await town.get_tree().create_timer(1.9).timeout
			for n: int in Q.count():
				var brick: MeshInstance3D = bench._bricks[n]
				if not brick.visible or not brick.position.is_equal_approx(BrickRow.place(n)) or brick.mesh != BrickRow._mesh(Q.sizes(row)[n]):
					return "Brick %d of row %d is at %s." % [n, row, brick.position]
			var turned: float = -rad_to_deg((bench._needle.get_node(^"Hand") as Node3D).rotation.z)
			if absf(turned - (Q.length_mm(Q.sizes(row)) - 5004.0) * BrickRow.TURN) > 0.1 or bench._dots.size() != 2 or bench._marks.mesh.get_surface_count() == 0:
				return "Row %d turned the needle %s degrees." % [row, turned]
		return "")
