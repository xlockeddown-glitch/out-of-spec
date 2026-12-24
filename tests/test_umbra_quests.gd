extends RefCounted

const Meters := preload("res://tests/test_umbra_meters.gd")
const Pages := preload("res://tests/test_umbra_pages.gd")
var _meters := Meters.new()
var _net := _meters._net
var _pages := Pages.new()


func _offer(farm: Node, id: String) -> void:
	var ids: Array[String] = [id]
	if QuestEngine.update(farm, farm.players_present(), true, {}, ids):
		farm.quests_changed.emit()


func _called(farm: Node, words: String) -> bool:
	return farm.letters.any(func(row: Dictionary) -> bool: return words in row.text)


## Who the message log says `words` are from, for every row that has them.
func _senders(farm: Node, words: String) -> Array:
	return farm.letters.filter(func(row: Dictionary) -> bool: return words in row.text).map(func(row: Dictionary) -> String: return row.who)


func _story(farm: Node, guest: Node, remote: bool, stay: bool) -> String:
	var end: Node = guest if remote else _net._host_end
	var copy: Node = guest.commands.state
	var who: String = _net._id(end)
	GameClock.elapsed_days = Meters.NOON
	farm.lab_xp = farm.xp_for_level(14)
	_offer(farm, UmbraQuests.PONCHO)
	if UmbraQuests.opened(farm):
		return "Camp before level 15."
	farm.lab_xp = farm.xp_for_level(18)
	var xp: int = farm.lab_xp
	var points: int = QuestEngine.points_of(farm, who)
	_offer(farm, UmbraQuests.BLINK)
	if farm.quest_state.has(UmbraQuests.BLINK):
		return "Blink before Poncho."
	_offer(farm, UmbraQuests.PONCHO)
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	if not _net._both(func() -> bool: return UmbraQuests.opened(copy)) or not _called(copy, "singing") or copy.umbra_stage != "":
		return "The first call did not open camp for everyone."
	_net._walk(who, UmbraQuests.spot(UmbraQuests.HESTER))
	var hello: Dictionary = _net._ask(end, &"umbra_do", [UmbraQuests.HESTER])
	if not hello.ok or UmbraQuests.words("safety") not in hello.said or farm.umbra_stage != "camped":
		return "The first talk: %s." % hello
	_net._walk(who, UmbraMeters.card_at())
	for i: int in 11:
		if not _net._ask(end, &"umbra_view", [i, i != 6, 0]).ok:
			return "Viewer %d was refused." % i
	_net._walk(who, UmbraQuests.spot(UmbraQuests.HESTER))
	var result: Dictionary = _net._ask(end, &"umbra_do", [UmbraQuests.MARKS])
	if not result.ok or "shoes" not in result.said or farm.umbra_state.viewers != 0 or farm.umbra_stage != "viewed" \
			or farm.lab_xp != xp + 60 or not _called(farm, "little case") or QuestEngine.points_of(farm, who) != points + 1:
		return "Poncho ending: %s, %s." % [result, farm.umbra_state]
	_offer(farm, UmbraQuests.BLINK)
	var pool: String = _net._ask(end, &"umbra_do", [UmbraQuests.BOARD]).said
	if not _called(farm, "chair") or "ALL OF IT" not in pool or not pool.ends_with("some") or pool.count("%") != 9:
		return "Missing call or pool."
	if stay:
		GameClock.elapsed_days = _meters._middle(31)
		if not _net._ask(end, &"umbra_do", [UmbraQuests.WATCH]).ok:
			return "An eyewitness got no strips."
	else:
		_net._walk(who, UmbraMeters.rack_at())
		for post: int in [0, 1]:
			if not _net._ask(end, &"umbra_set", [post, true]).ok:
				return "Could not set %d." % post
		_net._walk(who, Vector2.ZERO)
	GameClock.elapsed_days = _meters._middle(31) + 0.1
	if not _meters._sent(farm, [guest]) or not UmbraQuests.paired(copy.umbra_state):
		return "A guest lost the paired strips."
	_net._walk(who, UmbraQuests.spot(UmbraQuests.HESTER))
	if not _net._ask(end, &"umbra_answer", [UmbraQuests.LOSS, 33.0, 0]).ok or not _meters._sent(farm, [guest]) or UmbraQuests.question(copy) != UmbraQuests.MOON:
		return "The guest did not get the width question."
	var last: Dictionary = _net._ask(end, &"umbra_answer", [UmbraQuests.MOON, 22.0, 0])
	if not last.ok or not _meters._sent(farm, [guest]) or copy.umbra_stage != "blinked" or not _called(copy, "tarantulas") \
			or copy.lab_xp != xp + 130 or QuestEngine.points_of(copy, who) != points + 2:
		return "Blink ending: %s, %s." % [last, copy.umbra_state]
	for field: String in ["strips", "strip_posts", "out", "seen", "viewers"]:
		if copy.umbra_state[field] != UmbraCase.clean()[field]:
			return "Left in the book: " + field
	if copy.umbra_state.by != [who]:
		return "Wrong sender."
	for row: Array in [["singing", "Hester"], ["little case", "Hester"], ["a chair", "Hester"], ["being early", "Hester"], ["tarantulas", "Lin"]]:
		if _senders(copy, row[0]) != [row[1]]:
			return "'%s' is kept as from %s." % [row[0], _senders(copy, row[0])]
	var before: Dictionary = farm.umbra_state.duplicate(true)
	var late: Dictionary = _net._ask(end, &"umbra_answer", [UmbraQuests.MOON, 12.7, 0])
	return "" if not late.ok and late.said == UmbraQuests.words("told") and farm.umbra_state == before else "A late width counted."


func test_calls_to_rewards_here_and_away_host_and_guest() -> String:
	for remote: bool in [false, true]:
		for stay: bool in [false, true]:
			var why: String = _net._play(_story.bind(remote, stay))
			if why != "":
				return "Guest %s, stayed %s: %s" % [remote, stay, why]
	return ""


func _blink(farm: Node) -> void:
	farm.lab_xp = farm.xp_for_level(18)
	farm.umbra_state.stage = "viewed"
	_offer(farm, UmbraQuests.PONCHO)
	_offer(farm, UmbraQuests.BLINK)
	farm.umbra_state = UmbraCase.with_strip(farm.umbra_state, 7, 3)


func test_free_refusals_edges_and_slips_survive_a_reload() -> String:
	return _meters._alone(func(farm: Node, walkers: Node, heard: Array[int]) -> String:
		var who: String = farm.local_player_id
		_meters._stand(walkers, who, UmbraQuests.spot(UmbraQuests.HESTER))
		if farm.umbra_do(UmbraQuests.HESTER).ok or farm.umbra_do(-1).ok or heard[0] != 0:
			return "A closed camp changed."
		_blink(farm)
		var state: Dictionary = farm.umbra_state.duplicate(true)
		walkers.out.erase(who)
		if farm.umbra_answer(UmbraQuests.LOSS, 33.0, 0).ok:
			return "An answer from a rover."
		_meters._stand(walkers, who, UmbraQuests.spot(UmbraQuests.HESTER))
		for args: Array in [[UmbraQuests.LOSS, NAN, 0], [UmbraQuests.LOSS, INF, 0], [UmbraQuests.MOON, 22.0, 0], [99, 33.0, 0], [UmbraQuests.LOSS, 33.0, 2]]:
			if farm.callv("umbra_answer", args).ok or farm.umbra_state != state:
				return "Free refusal: %s." % [args]
		farm.umbra_state.strip_posts = [1]
		farm.umbra_state = UmbraCase.with_strip(farm.umbra_state, 9, 2)
		if farm.umbra_answer(UmbraQuests.LOSS, 33.0, 0).ok or UmbraQuests.waiting(farm.umbra_state):
			return "Two different passes counted."
		farm.umbra_state = state.duplicate(true)
		for edge: Array in [[31.0, 20.0], [35.0, 24.0]]:
			if not farm.umbra_answer(UmbraQuests.LOSS, edge[0], 0).ok or not farm.umbra_answer(UmbraQuests.MOON, edge[1], 0).ok:
				return "Refused %s." % [edge]
			farm.umbra_state = state.duplicate(true)
		for row: Array in [[40.0, "two_meters"], [26.0, "two_meters"], [67.0, "what_was_left"], [30.9, "near"], [12.7, "width_not_area"], [24.1, "near"]]:
			if row[0] < 13.0:
				if not farm.umbra_answer(UmbraQuests.LOSS, 33.0, 0).ok:
					return "Still waiting."
			var what: int = UmbraQuests.question(farm)
			var no: Dictionary = farm.umbra_answer(what, row[0], 0)
			var until: float = farm.umbra_state.wait_until
			if no.ok or UmbraCase.hint(row[1]) not in no.said or "60 min" not in no.said or absf(until - GameClock.elapsed_days - 1.0 / 24.0) > 0.00001:
				return "Wrong slip or cost: %s." % no
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			farm.umbra_state = UmbraCase.clean()
			var fault: String = farm.farm_from_dict(saved)
			if fault != "" or UmbraQuests.question(farm) != what or UmbraQuests.last_hint(farm.umbra_state) != UmbraCase.hint(row[1]):
				return "Lost progress: %s." % fault
			GameClock.elapsed_days = until - 0.001
			_meters._stand(walkers, who, UmbraQuests.spot(UmbraQuests.HESTER))
			var held: Dictionary = farm.umbra_state.duplicate(true)
			if farm.umbra_answer(what, 33.0 if what == UmbraQuests.LOSS else 22.0, 0).ok or farm.umbra_state != held:
				return "Wait changed on refusal."
			GameClock.elapsed_days = until
		return "" if farm.umbra_answer(UmbraQuests.MOON, 22.0, 0).ok else "Wait never ended.")


func test_viewer_hints_and_no_sun() -> String:
	return _meters._alone(func(farm: Node, walkers: Node, _heard: Array[int]) -> String:
		farm.lab_xp = farm.xp_for_level(15)
		_offer(farm, UmbraQuests.PONCHO)
		_meters._stand(walkers, farm.local_player_id, UmbraQuests.spot(UmbraQuests.HESTER))
		GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 23.0)
		if UmbraQuests.words("later") not in farm.umbra_do(UmbraQuests.HESTER).said:
			return "Sent to the Sun at night."
		var day := 13
		while not Weather.storm_on(farm.world_seed, day):
			day += 1
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
		if farm.umbra_do(UmbraQuests.HESTER).said != UmbraQuests.words("later") or farm.umbra_do(UmbraQuests.MARKS).ok or UmbraQuests.waiting(farm.umbra_state):
			return "Sent to the Sun in a storm or charged for missing marks."
		_meters._stand(walkers, farm.local_player_id, UmbraMeters.card_at())
		var dusty: Dictionary = farm.umbra_view(0, true, 0)
		if dusty.ok or dusty.line != UmbraMeters.line("no_sun") or farm.umbra_state.viewers != 0:
			return "The card took a mark in a storm that Hester calls no Sun: %s." % dusty
		_meters._stand(walkers, farm.local_player_id, UmbraQuests.spot(UmbraQuests.HESTER))
		for hint: String in ["none_pass", "all_pass", "near"]:
			var marks: int = 0
			for i: int in 11:
				var safe: bool = UmbraCase.viewer_lux(i) <= UmbraCase.num("viewers/safe_lux") if hint == "none_pass" else hint == "all_pass" or i != 4
				marks |= (3 if safe else 1) << (2 * i)
			farm.umbra_state.viewers = marks
			var result: Dictionary = farm.umbra_do(UmbraQuests.MARKS)
			if UmbraQuests.say(farm, UmbraQuests.DESMOND) != UmbraQuests.words("desmond/marks") or "60 min" not in UmbraQuests.say(farm, UmbraQuests.HESTER):
				return "Missing wait dialogue."
			if result.ok or UmbraCase.hint(hint) not in result.said or farm.umbra_state.viewers != marks or not UmbraQuests.waiting(farm.umbra_state):
				return "Viewer hint %s: %s." % [hint, result]
			GameClock.elapsed_days = farm.umbra_state.wait_until
		return "")


func test_guests_race_one_answer() -> String:
	return _meters._play(func(farm: Node, one: Node, two: Node) -> String:
		_blink(farm)
		var args: Array = [UmbraQuests.LOSS, 33.0, 0]
		FarmCommands.guest = true
		var before: Dictionary = farm.umbra_state.duplicate(true)
		var straight: Dictionary = farm.umbra_answer(UmbraQuests.LOSS, 33.0, 0)
		FarmCommands.guest = false
		if straight.said != UmbraMeters.line("not_host") or farm.umbra_state != before:
			return "A direct guest write was not refused."
		_net._walk(_net._id(one), Vector2.ZERO)
		if _net._ask(one, &"umbra_answer", args).said != UmbraMeters.line("too_far") or UmbraQuests.waiting(farm.umbra_state):
			return "A guest answered from home."
		for end: Node in [one, two]:
			_net._walk(_net._id(end), UmbraQuests.spot(UmbraQuests.HESTER))
		FarmCommands.guest = true
		var a: Array = _net._send(one, &"umbra_answer", args)
		var b: Array = _net._send(two, &"umbra_answer", args)
		FarmCommands.guest = false
		if not _net._both(func() -> bool: return not a.is_empty() and not b.is_empty()):
			return "Missed a reply."
		var late: Dictionary = b[0] if a[0].ok else a[0]
		if a[0].ok == b[0].ok or late.said != UmbraQuests.words("told") or UmbraQuests.waiting(farm.umbra_state) or UmbraQuests.question(farm) != UmbraQuests.MOON:
			return "Two answers: %s, %s." % [a, b]
		return "" if farm.umbra_state.by == [_net._id(one if a[0].ok else two)] else "Wrong author.")


func _open_talk() -> UmbraTalkUI:
	if not UmbraTalkUI.open_for(_pages._root(), UmbraQuests.HESTER):
		return null
	await _pages._world._frames(4)
	return _pages._world._tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraTalkUI


func _push(axis: JoyAxis, direction: float) -> void:
	for value: float in [0.4, 0.7, 0.9, 1.0, 0.0]:
		var push := InputEventJoypadMotion.new()
		push.axis = axis
		push.axis_value = direction * value
		_pages._root().push_input(push)


func _page() -> String:
	_blink(GameState)
	var page: UmbraTalkUI = await _open_talk()
	if page == null or UmbraTalkUI.open_for(_pages._root(), UmbraQuests.BOARD):
		return "Talk didn't open alone."
	if not page._dial.visible or page._paper.visible or "33" in _pages._words(page):
		return "Loss question: " + _pages._words(page)
	page._wheels.keys[0].grab_focus()
	_push(JOY_AXIS_LEFT_X, 1.0)
	_push(JOY_AXIS_LEFT_Y, -1.0)
	if not page._wheels.keys[1].has_focus() or absf(page._wheels.answer() - 10.0) > 0.01:
		return "One push did not change one digit once."
	var wheel: Rect2 = page._wheels.keys[2].get_global_rect()
	_pages._press("mouse", wheel.get_center() - Vector2(0, 20))
	if absf(page._wheels.answer() - 11.0) > 0.01:
		return "Mouse missed the units wheel."
	page._buttons["report"].grab_focus()
	for key: Key in [KEY_6, KEY_7]:
		_pages._root().push_input(_pages._world._press(key))
	page._hold_until = 0
	page._buttons["report"].grab_focus()
	_pages._press("key", Vector2.ZERO)
	if not UmbraQuests.waiting(GameState.umbra_state):
		return "No wait after typing 67."
	page.free()
	page = await _open_talk()
	if UmbraCase.hint("what_was_left") not in _pages._words(page) or not page._buttons["report"].disabled:
		return "Paid hint or wait lost on reopening."
	GameClock.elapsed_days = GameState.umbra_state.wait_until
	page._process(1.0)
	for i: int in 2:
		_pages._root().push_input(_pages._world._press(KEY_3))
	page._hold_until = 0
	page._buttons["report"].grab_focus()
	_pages._press("pad", Vector2.ZERO)
	_pages._press("pad", Vector2.ZERO)
	await _pages._world._frames(4)
	if not is_instance_valid(page) or not page._paper.visible or not page._harmless().has_focus() or UmbraQuests.waiting(GameState.umbra_state):
		return "The second press cost something or closed the width question."
	if page._unit.get_line_count() != 1 or page._unit.size.x < page._unit.get_minimum_size().x or page._unit.get_minimum_size().x < 20.0:
		return "The unit is broken over lines: %s." % page._unit.size
	var words: String = _pages._words(page)
	if "22 km" in words or "22.0 km" in words:
		return "The page gave away the width."
	var sizes: Array = DataManager.get_value(UmbraCase.TABLE, "society/moons", [])
	if sizes.size() != 5:
		return "Missing paper moons."
	for i: int in sizes.size():
		var km: float = sizes[i]
		var button: Button = page._buttons[str(km)]
		button.grab_focus()
		_pages._press(["mouse", "key", "pad"][i % 3], button.get_global_rect().get_center())
		var share: String = SP811.number(100.0 * pow(km / 38.1, 2.0), 1)
		if absf(page._diameter - km) > 0.01 or share not in page._cover.text:
			return "Paper moon %d: %s." % [i, page._cover.text]
	return ""


func test_number_wheels_and_paper_moons() -> String:
	return await _pages._play(false, "viewed", UmbraQuests.spot(0), _page)


func test_an_old_save_and_each_step_at_the_camp() -> String:
	return _meters._alone(func(farm: Node, walkers: Node, _heard: Array[int]) -> String:
		var old: Dictionary = farm.farm_to_dict()
		old.erase("umbra_state")
		if farm.farm_from_dict(old) != "" or UmbraQuests.opened(farm):
			return "An old farm should load with pegs."
		farm.lab_xp = farm.xp_for_level(15)
		_offer(farm, UmbraQuests.PONCHO)
		for stage: String in ["", "camped"]:
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var other: Node = _meters._farm()
			var fault: String = other.farm_from_dict(saved)
			var open: bool = UmbraQuests.opened(other) and other.umbra_stage == stage and other.umbra_state.viewers == farm.umbra_state.viewers
			other.free()
			if fault != "" or not open:
				return "Lost the camp after loading %s: %s." % [stage, fault]
			if stage == "":
				_meters._stand(walkers, farm.local_player_id, UmbraQuests.spot(0))
				farm.umbra_do(UmbraQuests.HESTER)
				_meters._stand(walkers, farm.local_player_id, UmbraMeters.card_at())
				if not farm.umbra_view(0, true, 0).ok:
					return "No first mark."
		return "")


func test_a_late_guest_a_leaver_and_a_stranger() -> String:
	return _meters._play(func(farm: Node, one: Node, _two: Node) -> String:
		_blink(farm)
		_net._walk(_net._id(one), UmbraQuests.spot(UmbraQuests.HESTER))
		if _net._ask(one, &"umbra_answer", [UmbraQuests.LOSS, 67.0, 0]).ok:
			return "67 was taken."
		var held: Dictionary = farm.umbra_state.duplicate(true)
		var late: Node = _net._join()
		if late == null:
			return "The late guest did not join."
		var copy: Node = late.commands.state
		if not _meters._sent(farm, [late]) or not UmbraQuests.opened(copy) or not UmbraQuests.waiting(copy.umbra_state) \
				or UmbraQuests.last_hint(copy.umbra_state) != UmbraCase.hint("what_was_left"):
			return "The late guest has another camp: %s." % copy.umbra_state
		GameClock.elapsed_days = held.wait_until
		_net._host_walkers().out.erase(_net._id(one))
		var gone: Dictionary = _net._ask(one, &"umbra_answer", [UmbraQuests.LOSS, 33.0, 0])
		var stranger: Dictionary = farm.umbra_answer(UmbraQuests.LOSS, 33.0, 0, "nobody")
		if gone.ok or gone.said != UmbraMeters.line("on_foot") or stranger.ok or stranger.said != UmbraMeters.line("players_only") or farm.umbra_state != held:
			return "Answers from nobody at the desk: %s, %s." % [gone, stranger]
		return "")


func test_later_stages_load_with_the_camp_and_the_guide_leads_there() -> String:
	return _meters._alone(func(farm: Node, _walkers: Node, _heard: Array[int]) -> String:
		_blink(farm)
		for stage: String in ["viewed", "blinked"]:
			farm.umbra_state.stage = stage
			var other: Node = _meters._farm()
			var fault: String = other.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			var same: bool = UmbraQuests.opened(other) and other.umbra_state == farm.umbra_state
			# A farm whose quest list was lost still has its camp.
			other.quest_state = {}
			same = same and UmbraQuests.opened(other)
			other.free()
			if fault != "" or not same:
				return "Stage %s did not load as it was: %s." % [stage, fault]
		for step: Array in [[UmbraQuests.PONCHO, "camp"], [UmbraQuests.PONCHO, "viewers"], [UmbraQuests.BLINK, "pass"]]:
			var place: String = str(DataManager.get_value(QuestGuide.TABLE, "steps/%s/%s" % step, ""))
			var spot: Dictionary = QuestGuide.where_is(place)
			if spot.is_empty() or not UmbraCamp.covers(spot.at) or spot.at.distance_to(UmbraQuests.spot(UmbraQuests.HESTER)) > spot.within_m:
				return "The arrow of %s leads to %s." % [step, spot]
		return "")


func test_the_wait_at_the_first_hour_and_after_a_jump() -> String:
	return _meters._alone(func(farm: Node, walkers: Node, _heard: Array[int]) -> String:
		_blink(farm)
		_meters._stand(walkers, farm.local_player_id, UmbraQuests.spot(UmbraQuests.HESTER))
		farm.umbra_state.strips.clear()
		farm.umbra_state.strip_posts.clear()
		farm.umbra_state.stage = "camped"
		farm.quest_state[UmbraQuests.PONCHO].done = -1
		farm.umbra_state.viewers = (1 << 22) - 1  # All eleven marked safe.
		GameClock.elapsed_days = 0.0
		if farm.umbra_do(UmbraQuests.MARKS).ok or not UmbraQuests.waiting(farm.umbra_state) or _meters._saves(farm) != "":
			return "No wait at the first hour: %s." % farm.umbra_state
		GameClock.elapsed_days = 40.0
		var again: Dictionary = farm.umbra_do(UmbraQuests.MARKS)
		return "" if not again.ok and UmbraCase.hint("all_pass") in again.said else "Still waiting after forty days: %s." % again)
