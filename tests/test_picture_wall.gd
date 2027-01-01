extends RefCounted
## Slice 1018: Dado's Picture Wall. An average can be perfect while most single bricks don't fit.

const Q := preload("res://scripts/quest/picture_wall_quest.gd")
const H := preload("res://scripts/world/hairbreadth.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(844, 390)]
const HOST: String = GameState.HOST_PLAYER_ID
const ID := Q.ID
## Everything a player does, with the stage it leads to.
const ROUTE: Array = [[&"side_step", "talk", "asked"], [&"side_read", 0, "asked"], [&"side_read", 1, "asked"], [&"side_read", 2, "asked"],
	[&"side_read", 3, "asked"], [&"side_read", 4, "asked"], [&"side_answer", 250.0, "trying"], [&"side_step", "play", "trying"],
	[&"side_step", "play", "count"], [&"side_answer", 15.0, "more"], [&"side_step", "play", "why"], [&"side_read", 0, "why"],
	[&"side_answer", 1.0, "choice"], [&"side_choose", "sort", "kept"]]
## How many bricks stand in the wall and the crates after each of them.
const TRIED: Array[int] = [0, 0, 0, 0, 0, 0, 0, 5, 10, 10, 15, 15, 15, 15]

var keys := preload("res://tests/test_frostline_clock.gd").new()


## Puts someone where the next step is done.
func _stand(farm: Node, who: String, area: String = H.ID) -> void:
	var spot: String = "dado" if farm.side_state[ID].stage in ["", "choice"] else "pictures"
	var at: Vector3 = WalkArea.get_area(H.ID).cell_to_world(H.CELLS[spot])
	farm.player_places.erase(who)
	farm._walkers().on_moon.erase(who)
	farm._walkers().in_area[who] = {"area": area, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


## A farm that was just offered the quest.
func _on_farm(body: Callable) -> String:
	return keys._solo(func(farm: Node) -> String:
		Offers._before_pictures(farm)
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


func test_the_average_is_right_and_most_bricks_are_not() -> String:
	var second := Q.sizes("second")
	var old := Q.sizes("old")
	if Q.average(second.slice(0, Q.FIVE)) != 250.0 or Q.average(second) != 250.0 or not is_equal_approx(Q.average(old), 250.2):
		return "The averages are %s, %s and %s." % [Q.average(second.slice(0, Q.FIVE)), Q.average(second), Q.average(old)]
	if Q.fitting(second.slice(0, 10)) != 4 or Q.needed() != 15.0 or Q.fitting(old) != old.size():
		return "%d of the first ten fit, and %s are needed." % [Q.fitting(second.slice(0, 10)), Q.needed()]
	# The last brick fills the last opening, as the player worked out.
	if second.size() != 15 or Q.fitting(second) != Q.holes() or not Q.fits(second[-1]) or Q.holes() != PictureWall.PICTURES:
		return "%d of %d bricks fit %d openings." % [Q.fitting(second), second.size(), Q.holes()]
	# Dado gives the wrong bricks to Lintel: as many are too long as too short, give or take one.
	var long: int = second.filter(func(size: int) -> bool: return size > Q.tune().give).size()
	var longer: int = old.filter(func(size: int) -> bool: return size > 0).size()
	return "" if absi(2 * long - (second.size() - Q.holes())) <= 1 and longer > old.size() / 2.0 else "%d are too long, and %d old ones are long." % [long, longer]


func test_every_brick_has_its_own_place() -> String:
	var bricks := Q.sizes("second")
	var seen: Array[Vector3] = []
	var pictures: Array[int] = []
	for n: int in bricks.size():
		var to: Array = PictureWall.place(bricks, n)
		for other: Vector3 in seen:
			if other.distance_to(to[0]) < 0.35:
				return "Brick %d lies in another one." % n
		seen.append(to[0])
		if Q.fits(bricks[n]) != (to[1] >= 0):
			return "Brick %d is in the wrong place." % n
		if to[1] >= 0:
			pictures.append(to[1])
	return "" if pictures == [0, 1, 2, 3, 4, 5] else "The pictures are %s." % [pictures]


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
		for question: Array in [[6, {1250.0: "all_five", 251.0: "average", 250.2: "average"}],
				[9, {6.0: "every_brick", 5.0: "the_rest", 10.0: "multiply"}], [12, {2.0: "not_closer", 3.0: "not_shorter"}]]:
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


func test_what_stands_in_the_wall() -> String:
	return _on_farm(func(farm: Node) -> String:
		for n: int in ROUTE.size():
			var stuck := _go(farm, n + 1, n)
			if stuck != "" or Q.tried(farm.side_state[ID]) != Q.sizes("second").slice(0, TRIED[n]):
				return "%s After step %d: %s." % [stuck, n, Q.tried(farm.side_state[ID])]
		return "")


func test_only_offered_after_twenty_bricks() -> String:
	return keys._solo(func(farm: Node) -> String:
		Offers._before_bricks(farm)
		farm.side_quests()
		_stand(farm, HOST)
		if farm.quest_state.has(ID) or farm.side_step(ID, "talk").ok:
			return "Offered before Lintel's row was done."
		Offers._before_pictures(farm)
		farm.side_quests()
		return "" if Q.offered(farm) and farm.side_step(ID, "talk").ok else "Not offered after Lintel's row.")


func test_saves_in_the_middle_and_old_saves() -> String:
	for stop: int in [4, 8, 10, 12]:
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
		var stuck := _go(farm, 9)
		_stand(farm, HOST)
		if stuck != "" or farm.side_answer(ID, 6.0).ok:
			return "No wrong answer to save. " + stuck
		var save: Dictionary = Offers.new()._saved(farm)
		var tune: Dictionary = Q.tune()
		var held: Dictionary = tune.duplicate(true)
		tune.merge({"give": 2, "holes": 4, "second": held.second.slice(0, 12), "old": held.old.slice(0, 6)}, true)
		var loaded: String = farm.farm_from_dict(save)
		_stand(farm, HOST)
		var card := Q.card(farm.side_state[ID], false)
		var reply: Dictionary = farm.side_answer(ID, Q.needed())
		tune.merge(held, true)
		return "" if loaded == "" and reply.ok and not card.lines.is_empty() else "With other numbers: '%s', %s." % [loaded, reply])


func test_a_guest_does_it_all_and_the_host_checks() -> String:
	var net := preload("res://tests/test_burrow_coop.gd").new()
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_pictures(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		_stand(farm, who)
		for early: Array in [[&"side_answer", 250.0], [&"side_read", 0], [&"side_step", "play"], [&"side_choose", "sort"], [&"side_step", "open"]]:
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
			if step == [&"side_step", "play", "why"]:
				var late: Node = net._join()
				if late == null or Q.tried(late.commands.state.side_state[ID]) != Q.sizes("second"):
					return "A late guest sees another wall."
		return "" if QuestEngine.is_done(guest.commands.state, ID) else "The guest missed the ending.")


# --- In the town ---------------------------------------------------------------------

## The town with the quest offered and the player at Dado, who has not said hello yet.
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
		Offers._before_pictures(GameState)
		GameState.side_quests()
		var config: ConfigFile = GameSettings._config()
		var met: Array = config.get_value("met", GameState.local_player_id, [])
		config.set_value("met", GameState.local_player_id, met.filter(func(person: String) -> bool: return person != "hairbreadth:dado"))
		var town: WalkAreaScene = yard._scene(H.ID, H.CELLS.dado)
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
	var wall: PictureWall = town._root.find_child("PictureWall", true, false)
	var hint: Clickable = town._interactions["hairbreadth:pictures"][1]
	var answer := SideCase.words("answer")
	var clear := SideCase.words("clear")
	await _use(town, "pictures")
	if keys._page(town) != null or not _says(town, Q.line("ask_first")):
		return "The wall said '%s' before Dado asked." % town._hint.text
	var why: String = await _press(town, "dado", [Q.line("ask")], mode)
	if why == "" and not _only_says_where(keys._page(town)):
		why = "The page with Dado offers the work at the wall."
	_close(town)
	if why == "":
		var measure := Q.line("measure")
		why = await _press(town, "pictures", [measure, measure, measure, measure, measure,
			"1", "2", "5", "0", answer, clear, "2", "5", "0", answer], mode)
	_close(town)
	if why != "" or not wall._bricks.is_empty() or Q.line("see_try") not in hint.hint:
		return "Measuring: %s %d bricks, '%s'." % [why, wall._bricks.size(), hint.hint]
	for group: int in 2:
		await _use(town, "pictures")
		if keys._page(town) != null or wall._bricks.size() != (group + 1) * 5 or not _says(town, Q.line("so_far", {"fit": str([1, 4][group]), "count": str((group + 1) * 5)})):
			return "Trying: %d bricks, '%s'." % [wall._bricks.size(), town._hint.text]
	why = await _press(town, "pictures", ["6", answer, clear, "1", "5", answer], mode)
	_close(town)
	if why != "":
		return why
	await _use(town, "pictures")
	if keys._page(town) != null or wall._bricks.size() != 15 or not _says(town, Q.line("filled")):
		return "Filling: %d bricks, '%s'." % [wall._bricks.size(), town._hint.text]
	why = await _press(town, "pictures", [Q.line("measure_old"), Q.line("closer"), Q.line("alike")], mode)
	_close(town)
	if why == "":
		why = await _press(town, "dado", [Q.line(pick)], mode)
	_close(town)
	if why != "" or wall._end == null or Q.line("see_full") not in hint.hint or not QuestEngine.is_done(GameState, ID):
		return "The end: %s '%s'." % [why, hint.hint]
	await _use(town, "pictures")
	if keys._page(town) != null or not _says(town, Q.line("full")):
		return "The full wall said '%s'." % town._hint.text
	await _use(town, "dado")
	return "" if keys._page(town) == null and _says(town, Q.line("after_" + pick)) else "Dado said '%s'." % town._hint.text


## More bricks can be tried, by this player or another one, while the first ones are still on their way.
func test_trying_more_before_the_bricks_are_there() -> String:
	return await _in_town(SIZES[0], func(town: WalkAreaScene) -> String:
		var wall: PictureWall = town._root.find_child("PictureWall", true, false)
		for now: Array in [["trying", 1], ["count", 0], ["why", 0]]:
			GameState.side_state[ID].merge({"stage": now[0], "found": now[1]}, true)
			GameState.side_changed.emit()
		if wall._bricks.size() != 15 or wall._bricks[14].visible:
			return "The new bricks did not come out one after the other."
		await town.get_tree().create_timer(4.5).timeout
		for n: int in 15:
			var brick: MeshInstance3D = wall._bricks[n]
			var to: Array = PictureWall.place(wall._shown, n)
			if not brick.visible or not brick.position.is_equal_approx(to[0]) or brick.get_child_count() != int(to[1] >= 0):
				return "Brick %d is missing." % n
			if to[1] >= 0 and (not brick.get_child(0).visible or not brick.get_child(0).scale.is_equal_approx(Vector3.ONE)):
				return "Picture %d is missing." % to[1]
		return "")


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
		var said: Array = [Q.says(farm), Q.card(row).lines[0]]
		return "" if said == [Q.line("after_sort"), Q.line("end_sort")] else str(said))
