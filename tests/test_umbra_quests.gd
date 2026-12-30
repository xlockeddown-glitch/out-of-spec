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


func test_two_slips_at_once_cost_one_wait() -> String:
	return _meters._play(func(farm: Node, one: Node, two: Node) -> String:
		_blink(farm)
		for end: Node in [one, two]:
			_net._walk(_net._id(end), UmbraQuests.spot(UmbraQuests.HESTER))
		FarmCommands.guest = true
		var a: Array = _net._send(one, &"umbra_answer", [UmbraQuests.LOSS, 67.0, 0])
		var b: Array = _net._send(two, &"umbra_answer", [UmbraQuests.LOSS, 40.0, 0])
		FarmCommands.guest = false
		if not _net._both(func() -> bool: return not a.is_empty() and not b.is_empty()):
			return "Missed a reply."
		var first_one: bool = farm.umbra_state.by == [_net._id(one)]
		var first: Dictionary = a[0] if first_one else b[0]
		var late: Dictionary = b[0] if first_one else a[0]
		var hint: String = UmbraCase.hint("what_was_left" if first_one else "two_meters")
		if first.ok or late.ok or hint not in first.said or late.said != UmbraQuests.words("told"):
			return "Two slips: %s, %s." % [a, b]
		if farm.umbra_state.by.size() != 1 or UmbraQuests.last_hint(farm.umbra_state) != hint \
				or absf(farm.umbra_state.wait_until - GameClock.elapsed_days - 1.0 / 24.0) > 0.00001:
			return "The second slip changed the wait: %s." % farm.umbra_state
		return "")


func test_staying_to_watch_and_its_free_refusals() -> String:
	return _meters._alone(func(farm: Node, walkers: Node, heard: Array[int]) -> String:
		var who: String = farm.local_player_id
		var here: Vector2 = UmbraQuests.spot(UmbraQuests.HESTER)
		var pass_at: float = _meters._middle(31)
		var older := 30
		while UmbraSky.pass_of(older) <= 0:
			older -= 1
		farm.lab_xp = farm.xp_for_level(18)
		_offer(farm, UmbraQuests.PONCHO)
		farm.umbra_state.stage = "viewed"
		# Meter A has stood at the camp since before an older pass.
		farm.umbra_state.out = 1
		farm.umbra_state.since = _meters._middle(older) - 0.1
		var before: Dictionary = farm.umbra_state.duplicate(true)
		# [when, where, whether the second quest is open, the answer]
		for row: Array in [[pass_at, here, false, UmbraQuests.words("watch")], [pass_at - 0.2, here, true, UmbraQuests.words("watch")],
				[pass_at, Vector2.ZERO, true, UmbraMeters.line("too_far")]]:
			if row[2]:
				_offer(farm, UmbraQuests.BLINK)
			GameClock.elapsed_days = row[0]
			_meters._stand(walkers, who, row[1])
			heard[0] = 0
			var no: Dictionary = farm.umbra_do(UmbraQuests.WATCH)
			if no.ok or no.said != row[3] or farm.umbra_state != before or heard[0] != 0:
				return "Free refusal %s: %s." % [row, no]
		_meters._stand(walkers, who, here)
		var yes: Dictionary = farm.umbra_do(UmbraQuests.WATCH)
		var held: Dictionary = farm.umbra_state.duplicate(true)
		var at: int = held.strips.find(older)
		if not yes.ok or heard[0] != 1 or held.out != 3 or at < 0 or held.strip_posts[at] != 1 or 31 in held.strips:
			return "Watching beside a meter already out: %s, %s." % [yes, held]
		var twice: Dictionary = farm.umbra_do(UmbraQuests.WATCH)
		if twice.ok or twice.said != UmbraMeters.line("writing") or farm.umbra_state != held or heard[0] != 1:
			return "Watching twice: %s." % twice
		GameClock.elapsed_days = pass_at + 0.1
		return "" if UmbraQuests.paired(UmbraMeters.kept(farm.umbra_state, GameClock.elapsed_days)) else "The eyewitness has no pair.")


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
	# Slip again and go on with the same page: the next digits are a new number.
	for key: Key in [KEY_6, KEY_7]:
		_pages._root().push_input(_pages._world._press(key))
	page._hold_until = 0
	page._buttons["report"].grab_focus()
	_pages._press("key", Vector2.ZERO)
	if not UmbraQuests.waiting(GameState.umbra_state) or not page._wheels.keys[0].has_focus():
		return "No second wait."
	GameClock.elapsed_days = GameState.umbra_state.wait_until
	page._process(1.0)
	for i: int in 2:
		_pages._root().push_input(_pages._world._press(KEY_3))
	if absf(page._wheels.answer() - 33.0) > 0.01:
		return "Typed 33 after a slip and got %s." % page._wheels.answer()
	# A digit, one wheel to the right, a digit: each goes where the focus is.
	page._buttons["report"].grab_focus()
	_pages._root().push_input(_pages._world._press(KEY_3))
	page._wheels.keys[1].grab_focus()
	_push(JOY_AXIS_LEFT_X, 1.0)
	_pages._root().push_input(_pages._world._press(KEY_5))
	if page._wheels.keys[2].text != SP811.number(5, 0) or not page._wheels.keys[3].has_focus():
		return "The digit after a step to the side: %s." % page._wheels.answer()
	page._buttons["report"].grab_focus()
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


## Two presses by habit: the line just said stays, and only a later press closes the page.
func _closes_late(page: UmbraTalkUI, how: String, said: String) -> String:
	if not page._buttons["close"].has_focus():
		return "The focus should rest on Close."
	_pages._press(how, Vector2.ZERO)
	await _pages._world._frames(3)
	if not is_instance_valid(page) or page._closing or page._message.text != PlayerText.glue(said):
		return "The second press by %s took the line away: %s." % [how, page._message.text if is_instance_valid(page) else "closed"]
	page._hold_until = 0
	_pages._press(how, Vector2.ZERO)
	await _pages._world._frames(3)
	return "Close stayed open." if is_instance_valid(page) else ""


func _lines_stay() -> String:
	GameState.lab_xp = GameState.xp_for_level(15)
	for how: String in ["key", "pad"]:
		_pages._book("")
		GameState.quest_state.erase(UmbraQuests.PONCHO)
		_offer(GameState, UmbraQuests.PONCHO)
		if not UmbraTalkUI.open_for(_pages._root(), UmbraQuests.HESTER):
			return "No first talk."
		var page := _pages._world._tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraTalkUI
		var why: String = await _closes_late(page, how, UmbraQuests.words("hello") + " " + UmbraQuests.words("safety"))
		if why != "" or GameState.umbra_stage != "camped":
			return "First talk: " + why
		var marks := 0
		var through: Array = DataManager.get_value("umbra", "viewers/lux", [])
		for i: int in UmbraCase.VIEWERS:
			marks |= (UmbraMeters.SAFE if float(through[i]) <= UmbraCase.num("viewers/safe_lux") else UmbraMeters.UNSAFE) << (2 * i)
		_pages._book("camped", {"viewers": marks})
		page = await _open_talk()
		page._hold_until = 0
		page._buttons["report"].grab_focus()
		if not page._buttons["report"].has_focus():
			return "The marks cannot be told: ask %d, visible %s, off %s, passed %s." % [page._ask, page._buttons["report"].visible,
					page._buttons["report"].disabled, UmbraMeters.passed_list(GameState.umbra_state)]
		_pages._press(how, Vector2.ZERO)
		why = await _closes_late(page, how, UmbraQuests.words("shoes"))
		if why != "" or GameState.umbra_stage != "viewed":
			return "The marks: " + why
	# Escape is no habit press: it leaves at once.
	if not UmbraTalkUI.open_for(_pages._root(), UmbraQuests.HESTER):
		return "No talk to leave."
	_pages._root().push_input(_pages._world._press(KEY_ESCAPE))
	await _pages._world._frames(3)
	return "" if _pages._world._tree().get_first_node_in_group(UmbraPage.GROUP) == null else "Escape did not leave."


func test_a_second_press_keeps_the_line_just_said() -> String:
	return await _pages._play(false, "", UmbraQuests.spot(UmbraQuests.HESTER), _lines_stay)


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
		for step: Array in [[UmbraQuests.PONCHO, "camp"], [UmbraQuests.PONCHO, "viewers"], [UmbraQuests.BLINK, "pass"], [Q.LINE, "speed"]]:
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


const Offers := preload("res://tests/test_load_offers.gd")
const Q := preload("res://scripts/quest/umbra_quests.gd")


func _line(farm: Node) -> void:
	Offers._before_stand_in_a_line(farm)
	farm.quest_state.erase(Q.LINE)
	_offer(farm, Q.LINE)


func _pair(state: Dictionary, k: int, post: int, start: float, stop: float) -> Dictionary:
	return UmbraCase.with_press(UmbraCase.with_press(state, k, post, false, start), k, post, true, stop)


func test_line_gate_and_all_five_strips() -> String:
	return _meters._alone(func(farm: Node, w: Node, heard: Array[int]) -> String:
		farm.lab_xp = farm.xp_for_level(23)
		_offer(farm, Q.LINE)
		if farm.quest_state.has(Q.LINE):
			return "Offered before Blink."
		Offers._before_stand_in_a_line(farm)
		farm.lab_xp = farm.xp_for_level(22)
		_offer(farm, Q.LINE)
		if farm.quest_state.has(Q.LINE):
			return "Offered before level 23."
		_line(farm)
		if not _called(farm, "If it's going to disappoint us, I'd like to know how fast.") or Q.question(farm) != Q.SPEED:
			return "No call at level 23."
		var who: String = farm.local_player_id
		_meters._stand(w, who, UmbraMeters.rack_at())
		if not farm.umbra_match().ok or not farm.umbra_match().ok or not farm.umbra_set(0, true).ok:
			return "Could not repeat the poncho test and put A out."
		if farm.umbra_match().line != "One of the meters is still out in a field, dear.":
			return "Matched with A out."
		var area: String = UmbraStone.id_of(1)
		var pos: Vector3 = WalkArea.get_area(area).cell_to_world(UmbraStone.SHELF)
		w.enter_area(who, area, [pos.x, pos.y, pos.z, 0.0, 0.0])
		if not farm.umbra_set(1, true).ok:
			return "B stayed in."
		w.leave_area(who)
		_meters._stand(w, who, Q.spot(Q.HESTER))
		var deployed: Dictionary = farm.umbra_state.duplicate(true)
		# Sleep on a separate clock so the live test farm gets no dawn signals.
		var clock: Node = preload("res://scripts/autoload/GameClock.gd").new()
		clock.elapsed_days = _meters._middle(31) - 0.1
		clock.skip_to_next_morning()
		var slept: Dictionary = Q.reading(deployed, farm.world_seed, clock.elapsed_days)
		clock.free()
		if slept.get("k", -1) != 31 or deployed.now_pass != -1:
			return "Sleeping missed the strips or created phone marks."
		for k: int in [31, 33, 35, 44, 46]:
			GameClock.elapsed_days = _meters._middle(k) + 45.0 / 720.0
			var a: Dictionary = UmbraSky.read_strip(UmbraSky.strip(farm.world_seed, k, 0))
			var b: Dictionary = UmbraSky.read_strip(UmbraSky.strip(farm.world_seed, k, 1))
			var speed: float = 24.0 / ((b.up + b.down - a.up - a.down) / 2.0 - 2.4)
			for value: float in [speed, 1.93, 1.78, 2.08]:
				farm.umbra_state = deployed.duplicate(true)
				var read: Dictionary = Q.reading(farm.umbra_state, farm.world_seed, GameClock.elapsed_days)
				if read.k != k or absf(24.0 / read.gap - speed) > 0.00001 or absf(speed - 1.93) > 0.15:
					return "Wrong middle at %d." % k
				if not farm.umbra_answer(Q.SPEED, value, 0).ok or absf(farm.umbra_state.line_seconds - (a.up - a.down)) > 0.00001:
					return "Wrong speed or duration at %d." % k
				if not farm.umbra_answer(Q.SHADE, speed * (a.up - a.down), 0).ok or farm.umbra_state.out != 3:
					return "Width failed at %d." % k
		return "" if heard[0] > 0 else "No marks sent.")


func test_no_stitching_or_lost_earlier_pass() -> String:
	for post: int in [0, 1]:
		var book: Dictionary = UmbraCase.with_strip(UmbraCase.clean(), 7, 1 << post)
		book.matched = true
		book = _pair(book, 31, 1 - post, 0.0, 20.0)
		if not Q.reading(book, 560, 16.0).is_empty():
			return "Paired different seasons."
		book = UmbraCase.with_press(book, 31, post, false, -45.0)
		if not Q.reading(book, 560, 16.0).is_empty():
			return "Half a phone counted."
		book = UmbraCase.with_strip(book, 31, 1 << post)
		var mixed: Dictionary = Q.reading(book, 560, 16.0)
		if mixed.is_empty() or mixed.k != 31 or (mixed.camp.source == "A") != (post == 0) or (mixed.east.source == "B") != (post == 1):
			return "Lost a whole strip behind a half."
		var strip: Dictionary = UmbraSky.read_strip(UmbraSky.strip(560, 31, post))
		var center: float = (strip.down + strip.up) / 2.0 - UmbraSky.clock_offsets()[post]
		var gap: float = 10.0 - center if post == 0 else center - 10.0
		if absf(mixed.gap - gap) > 0.00001:
			return "Corrected the wrong clock at post %d." % post
		book.matched = false
		if not Q.reading(book, 560, 16.0).is_empty():
			return "A strip without a poncho."
	var held: Dictionary = UmbraCase.with_strip(UmbraCase.clean(), 7, 3)
	held.matched = true
	held = UmbraCase.with_press(held, 9, 0, false, 0.0)
	if Q.reading(held, 560, 11.0).k != 7:
		return "New half hid an old crossing."
	for stop: float in [0.001, 20.0]:
		var bad: Dictionary = _pair(_pair(UmbraCase.clean(), 7, 0, 0.0, stop), 7, 1, 2.0, 4.0)
		if not Q.reading(bad, 560, 11.0).is_empty():
			return "Impossible duration or gap."
	return ""


func test_locked_width_survives_new_evidence() -> String:
	return _meters._alone(func(farm: Node, w: Node, heard: Array[int]) -> String:
		_line(farm)
		_meters._stand(w, farm.local_player_id, Q.spot(Q.HESTER))
		var state: Dictionary = _pair(_pair(farm.umbra_state, 7, 0, -10.0, 10.0), 7, 1, 2.4, 22.4)
		for row: Array in [[1.62, "clocks_unmatched"], [1.40, "clock_wrong_way"], [1.07, "time_it_stayed"], [2.09, "near"]]:
			farm.umbra_state = state.duplicate(true)
			var before: float = GameClock.elapsed_days
			var no: Dictionary = farm.umbra_answer(Q.SPEED, row[0], 0)
			if no.ok or UmbraCase.hint(row[1]) not in no.said or absf(farm.umbra_state.wait_until - before - 1.0 / 24.0) > 0.000001:
				return "Wrong slip: %s." % no
			var save: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			if farm.farm_from_dict(save) != "" or Q.last_hint(farm.umbra_state) != UmbraCase.hint(row[1]):
				return "Forgot the paid hint."
			heard[0] = 0
			if farm.umbra_answer(Q.SPEED, 1.93, 0).ok or heard[0] or not is_equal_approx(GameClock.elapsed_days, before):
				return "Retry during wait changed something."
			GameClock.elapsed_days = farm.umbra_state.wait_until
		if not farm.umbra_answer(Q.SPEED, 2.08, 0).ok or Q.waiting(farm.umbra_state) or Q.last_hint(farm.umbra_state) != "":
			return "No retry after wait."
		farm.umbra_state = UmbraCase.with_strip(farm.umbra_state, 11, 3)
		farm.umbra_state.matched = true
		farm.umbra_state = _pair(_pair(farm.umbra_state, 22, 0, -15.0, 15.0), 22, 1, 2.4, 22.4)
		if farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict()))) != "" or "20.00" not in Q.say(farm, Q.HESTER):
			return "Lost the original 20 s."
		if not farm.umbra_answer(Q.SHADE, 34.74, 0).ok or farm.umbra_stage != "timed" or farm.umbra_state.line_seconds > 0.0:
			return "Width changed with the new 30 s pair or rounded speed."
		return "")


func _line_page() -> String:
	var earlier: Dictionary = SaveGame.snapshot().duplicate(true)
	for how: String in ["key", "pad", "mouse"]:
		_pages._root().content_scale_factor = {"key": 1.0, "pad": 1.15, "mouse": 1.25}[how]
		_pages._book("blinked", {"strips": [7], "strip_posts": [3], "matched": true})
		_line(GameState)
		var page: UmbraTalkUI = await _open_talk()
		if page == null or not page._dial.visible or "1.93" in _pages._words(page) or "+2.4" not in _pages._words(page):
			return "Wrong desk evidence."
		if not page.get_viewport().get_visible_rect().encloses(page._panel.get_global_rect()):
			return "The measurements ran off screen."
		page._wheels.keys[0].grab_focus()
		_push(JOY_AXIS_LEFT_X, 1.0)
		_push(JOY_AXIS_LEFT_Y, -1.0)
		if not is_equal_approx(page._wheels.answer(), 10.0):
			return "A stick push turned two wheels."
		for keys: Array in [[KEY_1, KEY_PERIOD, KEY_6, KEY_2], [KEY_1, KEY_PERIOD, KEY_9, KEY_3], [KEY_4, KEY_0]]:
			page._buttons.report.grab_focus()
			for digit: Key in keys:
				_pages._root().push_input(_pages._world._press(digit))
			page._hold_until = 0
			page._buttons.report.grab_focus()
			var at: Vector2 = page._buttons.report.get_global_rect().get_center()
			_pages._press(how, at)
			_pages._press(how, at)
			await _pages._world._frames(4)
			if not is_instance_valid(page):
				return "Second press closed the desk."
			if keys.back() == KEY_2:
				page.free()
				page = await _open_talk()
				if not page._buttons.report.disabled or UmbraCase.hint("clocks_unmatched") not in _pages._words(page):
					return "Lost the wait after 1.62."
				if not page.get_viewport().get_visible_rect().encloses(page._panel.get_global_rect()):
					return "The hint and wait ran off screen."
				GameClock.elapsed_days = GameState.umbra_state.wait_until
				page._process(1.0)
			elif keys.back() == KEY_3 and page._ask != Q.SHADE:
				return "No width question."
			if not page.get_viewport().get_visible_rect().encloses(page._panel.get_global_rect()):
				return "Desk ran off screen."
		if GameState.umbra_stage != "timed" or Q.line("finish") not in _pages._words(page) or page._buttons.close.has_focus():
			return "Lost Desmond or focused Close."
		if SaveGame.restore(earlier.duplicate(true)) != "":
			return "Could not restore the earlier book."
		await _pages._world._frames(3)
		if is_instance_valid(page):
			return "An old desk stayed open."
		await _pages._stand(Q.spot(0))
	return ""


func test_the_two_decimal_desk() -> String:
	return await _pages._play(false, "blinked", Q.spot(0), _line_page)


func _friend_at_the_desk() -> String:
	_blink(GameState)
	var page: UmbraTalkUI = await _open_talk()
	if page == null or page._wheels.keys.size() != 4:
		return "Blink needs tenths."
	_line(GameState)
	GameState.umbra_state.strips.clear()
	GameState.umbra_state.strip_posts.clear()
	GameState.umbra_changed.emit()
	if page._dial.visible or not page._buttons.name.has_focus():
		return "No safe stop while waiting for measurements."
	GameState.umbra_state = UmbraCase.with_strip(GameState.umbra_state, 7, 3)
	GameState.umbra_state.matched = true
	GameState.umbra_changed.emit()
	if page._ask != Q.SPEED or not page._dial.visible or not page._wheels.keys[0].has_focus():
		return "The arriving strips did not open the dial safely."
	for key: Key in [KEY_1, KEY_PERIOD, KEY_9, KEY_3]:
		_pages._root().push_input(_pages._world._press(key))
	if not is_equal_approx(page._wheels.answer(), 1.93):
		return "A friend finished Blink and left the speed dial in tenths."
	_push(JOY_AXIS_LEFT_X, -1.0)
	_pages._root().push_input(_pages._world._press(KEY_8))
	if not is_equal_approx(page._wheels.answer(), 1.83):
		return "Stepping back changed the wrong digit."
	page._hold_until = 0
	page._buttons.report.grab_focus()
	GameState.umbra_state.line_seconds = 20.0
	GameState.umbra_changed.emit()
	page._buttons.report.pressed.emit()
	if not page._wheels.keys[0].has_focus() or Q.waiting(GameState.umbra_state) or page._wheels.answer() != 0.0:
		return "The old Report press cost a wait on a friend's width page."
	return ""


func test_friend_changes_an_open_desk() -> String:
	return await _pages._play(false, "viewed", Q.spot(0), _friend_at_the_desk)


func _guest_slip() -> String:
	_pages._book("blinked", {"strips": [7], "strip_posts": [3], "matched": true})
	_line(_pages._host)
	GameState.quest_state = _pages._host.quest_state.duplicate(true)
	var page: UmbraTalkUI = await _open_talk()
	if page == null or page._ask != Q.SPEED:
		return "The guest could not report."
	for key: Key in [KEY_1, KEY_PERIOD, KEY_4, KEY_0]:
		_pages._root().push_input(_pages._world._press(key))
	page._hold_until = 0
	page._buttons.report.pressed.emit()
	await _pages._world._frames(4)
	var hint: String = UmbraCase.hint("clock_wrong_way")
	if hint not in _pages._words(page):
		return "The guest did not hear the slip."
	_pages._show()
	if _pages._words(page).count(hint) != 1 or not page._buttons.report.disabled:
		return "The synced wait repeated the slip."
	GameClock.elapsed_days = GameState.umbra_state.wait_until
	page._process(1.0)
	if page._buttons.report.disabled or "fold this poncho" in _pages._words(page):
		return "The guest still sees the old countdown."
	return ""


func test_guest_sees_one_wait_after_sync() -> String:
	return await _pages._play(true, "blinked", Q.spot(0), _guest_slip)


func test_fetch_b_after_a_late_ride_then_report_in_the_morning() -> String:
	return _meters._alone(func(farm: Node, w: Node, _heard: Array[int]) -> String:
		_line(farm)
		var who: String = farm.local_player_id
		var area: String = UmbraStone.id_of(UmbraSky.EAST)
		var shelf: Vector3 = WalkArea.get_area(area).cell_to_world(UmbraStone.SHELF)
		var k := 31
		while not Weather.storm_on(farm.world_seed, floori(_meters._middle(k)) + 1) and k < 511:
			k += UmbraSky.SEASON
		GameClock.elapsed_days = _meters._middle(k)
		_meters._stand(w, who, UmbraMeters.rack_at())
		if farm.umbra_do(Q.WATCH).ok or farm.umbra_state.out != 0:
			return "Watching at camp supplied meters after Blink."
		if not farm.umbra_set(0, true).ok:
			return "No A for the late ride."
		w.enter_area(who, area, [shelf.x, shelf.y, shelf.z, 0.0, 0.0])
		if not farm.umbra_set(1, true).ok:
			return "No B at East."
		GameClock.elapsed_days += 0.1
		if not UmbraMeters.kept(farm.umbra_state, GameClock.elapsed_days).strips.is_empty():
			return "A late arrival produced a strip."
		GameClock.elapsed_days = _meters._middle(k + 2) + 0.1
		w.leave_area(who)
		_meters._stand(w, who, UmbraMeters.rack_at())
		if not farm.umbra_set(0, false).ok or farm.umbra_match().line != Q.line("out"):
			return "The rack let B stay at East."
		w.enter_area(who, area, [shelf.x, shelf.y, shelf.z, 0.0, 0.0])
		if not farm.umbra_set(1, false).ok:
			return "Could not fetch B."
		w.leave_area(who)
		_meters._stand(w, who, UmbraMeters.rack_at())
		if not farm.umbra_match().ok:
			return "The rack still refused after fetching B."
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
		_meters._stand(w, who, Q.spot(Q.HESTER))
		var read: Dictionary = Q.reading(farm.umbra_state, farm.world_seed, GameClock.elapsed_days)
		if read.get("k", -1) != k + 2 or not farm.umbra_answer(Q.SPEED, snappedf(24.0 / read.gap, 0.01), 0).ok:
			return "The next morning lost the next pass."
		return "")
