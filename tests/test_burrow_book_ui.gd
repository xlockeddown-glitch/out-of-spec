extends RefCounted
## Real station pages, including a guest whose answer arrives before the next farm update.

const PageTest = preload("res://tests/test_burrow_bed_ui.gd")
const BookTest = preload("res://tests/test_burrow_book.gd")
const SoilTest = preload("res://tests/test_burrow_soil.gd")
const CaseTest = preload("res://tests/test_burrow_case.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const KIND: String = "curlyhair"

var _host: GameStateScript
var _answers: Array[StringName] = []


func _prepare() -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 20.0)
	_host.burrow_end_state = BookTest.new()._book()
	_host.burrow_end_state["order"] = BookTest.new()._card(1, KIND, 11)
	_host.pairing_state["slings"] = { KIND: 12 }
	_show()


func _show() -> void:
	if FarmCommands.guest:
		GameState.burrow_end_state = _host.burrow_end_state.duplicate(true)
		GameState.pairing_state["slings"] = _host.pairing_state["slings"].duplicate()
	GameState.burrow_end_changed.emit()
	GameState.pairing_changed.emit()


func _answered(action: StringName, _args: Array, _answer: Variant) -> void:
	if action in [&"burrow_round", &"burrow_order", &"burrow_sign"]:
		_answers.append(action)


func _play(world: ClaimWorld, scene: WalkAreaScene, guest: bool, body: Callable) -> String:
	var remote: Callable = FarmCommands.remote
	var speed: float = GameClock.seconds_per_day
	GameClock.seconds_per_day = 0.0
	_host = GameState
	if guest:
		_host = CaseTest.new()._farm()
		SoilTest.new()._walkers_for(_host)
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			await world._frames(1)
			FarmCommands.guest = false
			var answer: Variant = _host.callv(action, args)
			FarmCommands.guest = true
			return answer
		FarmCommands.guest = true
	_prepare()
	FarmCommands.answered.connect(_answered)
	var result: Variant = await body.call(world, scene)
	FarmCommands.answered.disconnect(_answered)
	for node: Node in world._tree().get_nodes_in_group(BurrowBedUI.GROUP):
		node.free()
	FarmCommands.guest = false
	FarmCommands.remote = remote
	GameClock.seconds_per_day = speed
	if guest:
		_host.walkers_node.free()
		_host.free()
	return result if result is String else "Page test stopped early."


func _open(world: ClaimWorld, scene: WalkAreaScene, station: String) -> BurrowBookUI:
	if FarmCommands.guest:
		SoilTest.new()._at(_host, station)
	var beds: BurrowBedUI = await PageTest.new()._use(world, scene, station)
	if station == "bays":
		if beds == null or beds.button_for("doors") == null:
			return null
		beds.button_for("doors").grab_focus()
		world._tree().root.push_input(world._press(KEY_ENTER))
		await world._frames(5)
	return world._tree().get_first_node_in_group(BurrowBedUI.GROUP) as BurrowBookUI


func _fits(page: BurrowBookUI) -> String:
	if not is_instance_valid(page) or page._closing or not RoverController.input_blocked:
		return "The page closed or let the player walk."
	if page.get_viewport().gui_get_focus_owner() not in page._stops:
		return "The focus left the page."
	var window: Rect2 = page.get_viewport().get_visible_rect()
	if not window.encloses(page._panel.get_global_rect()):
		return "Page %s outside %s." % [page._panel.get_global_rect(), window]
	for label: Node in page.find_children("*", "Label", true, false):
		if (label as Label).text.contains("%d") or (label as Label).text.contains("%s"):
			return "Unfilled words: %s." % (label as Label).text
	return ""


func _press(world: ClaimWorld, how: String, at: Vector2) -> void:
	match how:
		"key":
			world._tree().root.push_input(world._press(KEY_ENTER))
		"pad":
			world._tree().root.push_input(PageTest.new()._pad(JOY_BUTTON_A))
		"mouse":
			for down: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = down
				click.position = at
				click.global_position = at
				world._tree().root.push_input(click, true)
	await world._frames(4)


## Keep the original pointer position or the focus the page itself chose.
func _twice(world: ClaimWorld, page: BurrowBookUI, key: String, how: String, expected: String) -> String:
	var button: Button = page._buttons[key]
	if button not in page._stops or button.disabled:
		return "%s is not available." % key
	var spot: Vector2 = button.get_global_rect().get_center()
	# A wrong count leaves Write on its number with the focus there: a second press says the same
	# words for nothing, where Taddy's help would show the answer.
	var wrong: bool = key == "write" and expected == BurrowCase.line("round/wrong")
	var number: int = page._choice
	var after: Button = page._buttons["help"]
	if wrong:
		after = page._buttons["write"]
	button.grab_focus()
	_answers.clear()
	await _press(world, how, spot)
	var why: String = _fits(page)
	if why != "":
		return why
	if page._message.text != PlayerText.glue(expected) or _answers.size() != 1 or not after.has_focus() or (wrong and page._buttons["write"].disabled):
		return "First %s by %s: %s, %s, focus %s." % [key, how, page._message.text, _answers, page.get_viewport().gui_get_focus_owner()]
	var book: Dictionary = _host.burrow_end_state.duplicate(true)
	var rack: Dictionary = _host.pairing_state["slings"].duplicate()
	var credits: int = _host.credits
	var now: float = GameClock.elapsed_days
	# Also exercise the guest's own delayed success arriving before the repeat.
	if expected in [BurrowCase.line("order/done") % 72, BurrowCase.line("order/already"), BurrowCase.line("paper/done"),
			BurrowCase.line("paper/already")] or key == "write":
		_show()
	await world._frames(3)
	await _press(world, how, spot)
	why = _fits(page)
	if why != "":
		return why
	if page._message.text != PlayerText.glue(expected) or _answers.size() != (2 if wrong else 1) or page._armed or page._choice != (number if wrong else -1) \
			or _host.burrow_end_state != book or _host.credits != credits or _host.pairing_state["slings"] != rack or GameClock.elapsed_days != now:
		return "Second %s by %s: %s, %s." % [key, how, page._message.text, _answers]
	return ""


func _rounds(world: ClaimWorld, scene: WalkAreaScene, how: String) -> String:
	_prepare()
	var page: BurrowBookUI = await _open(world, scene, "bays")
	if page == null or page._value.text != "-" or not page._buttons["write"].disabled:
		return "A walked bay needs a blank count and a disabled pencil."
	if page._detail.text.contains("Closed") or page._help.text != "" or page._buttons["help"].has_focus():
		return "The page may not tell the count before it is asked: %s." % page._detail.text
	var seen: int = BurrowBook.at_home(KIND, 6, 12)
	for reply: String in ["dusk", "day", "wrong", "done", "done", "written"]:
		var want: int = (seen + 1) % 7 if reply in ["wrong", "written"] else seen
		var by: int = want - page._choice
		for i: int in absi(by):
			page._buttons["more" if by > 0 else "less"].pressed.emit()
		if page._choice != want or page._message.text != "":
			return "The dial did not choose %d." % want
		var text: String = BurrowCase.line("round/" + reply)
		if reply == "done":
			text = text % seen
		# Move between drawing the page and pressing Write.
		if reply == "dusk":
			GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 12.0)
		elif reply == "day":
			GameClock.elapsed_days = GameClock.elapsed_at_hour(13, 20.0)
		var why: String = await _twice(world, page, "write", how, text)
		if why != "":
			return why
		GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 20.0)
		await world._frames(3)
		if reply == "wrong":
			if page._buttons["write"].disabled or page._value.text != str(want) or not page._buttons["write"].has_focus():
				return "A wrong count must keep Write, the number and the focus."
		elif not page._buttons["write"].disabled or page._value.text != "-":
			return "The answer did not retire Write."
	return ""


func _cards(world: ClaimWorld, scene: WalkAreaScene, how: String) -> String:
	_prepare()
	var page: BurrowBookUI = await _open(world, scene, "cards")
	if page == null or page._buttons["yes"].visible:
		return "Only Send six should be available."
	for reply: String in ["none", "changed", "short", "already", "done"]:
		_prepare()
		await world._frames(3)
		var send: Button = page._buttons["send"]
		var yes: Button = page._buttons["yes"]
		var old: Rect2 = send.get_global_rect()
		send.grab_focus()
		await _press(world, how, old.get_center())
		if not yes.is_visible_in_tree() or old.intersects(yes.get_global_rect()) or not send.has_focus():
			return "Yes must have its own spot and leave focus on Send six."
		await _press(world, how, old.get_center())
		if yes.is_visible_in_tree() or _host.burrow_end_state["sold"] != 0:
			return "A second Send six only takes Yes away."
		await _press(world, how, old.get_center())
		# A stale page can receive each of these replies from the host.
		match reply:
			"none":
				_host.burrow_end_state["order"] = {}
			"changed":
				_host.burrow_end_state["order"]["number"] += 1
			"short":
				_host.pairing_state["slings"][KIND] = 5
			"already":
				_host.burrow_end_state["order"]["filled"] = 12
		var text: String = BurrowCase.line("order/" + reply)
		var why: String = await _twice(world, page, "yes", how, text % 72 if reply == "done" else text)
		if why != "":
			return why
	return ""


func _inputs(world: ClaimWorld, scene: WalkAreaScene) -> String:
	for how: String in ["key", "pad", "mouse"]:
		var why: String = await _rounds(world, scene, how)
		if why != "":
			return "Rounds by %s: %s" % [how, why]
		why = await _cards(world, scene, how)
		if why != "":
			return "Cards by %s: %s" % [how, why]
	return ""


func test_yes_has_its_own_spot_and_no_answer_repeats() -> String:
	return await PageTest.new()._in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		for guest: bool in [false, true]:
			var why: String = await _play(world, scene, guest, _inputs)
			if why != "":
				return "Guest %s: %s" % [guest, why]
		return "")


func _friends(world: ClaimWorld, scene: WalkAreaScene) -> String:
	var page: BurrowBookUI = await _open(world, scene, "cards")
	if page == null:
		return "No card page."
	for change: String in ["counted", "sold", "changed"]:
		page._buttons["send"].pressed.emit()
		await world._frames(3)
		if not page._buttons["yes"].is_visible_in_tree():
			return "No confirmation before the friend's change."
		page._buttons["yes"].grab_focus()
		var expected: String
		var state: Dictionary = _host.burrow_end_state
		match change:
			"counted":
				state["rounds"][KIND] = [{ "day": 12, "seen": BurrowBook.at_home(KIND, 6, 12) }]
				expected = BurrowBookUI.line("counted")
			"sold":
				state["sold"] += 6
				_host.pairing_state["slings"][KIND] -= 6
				expected = BurrowBookUI.line("sold")
			"changed":
				state["order"] = BookTest.new()._card(2, BookTest.TREE, 12)
				expected = BurrowCase.line("order/changed")
		_show()
		await world._frames(3)
		if page._buttons["yes"].visible or not page._buttons["help"].has_focus() or page._message.text != PlayerText.glue(expected):
			return "A friend's %s left confirmation or lost its message: %s." % [change, page._message.text]
		await _press(world, "key", Vector2.ZERO)
		if page._armed or page._message.text != PlayerText.glue(expected):
			return "Enter after a friend's change must be harmless."
	page = await _open(world, scene, "bays")
	if page == null:
		return "No count page."
	for i: int in 5:
		page._buttons["more"].pressed.emit()
	page._buttons["less"].pressed.emit()
	for change: String in ["counted", "sold", "changed"]:
		var state: Dictionary = _host.burrow_end_state
		var expected: String
		match change:
			"counted":
				state["homes"][BookTest.OTHER] = { "count": 1, "day": 1, "walk": 2.5 }
				state["rounds"][BookTest.OTHER] = [{ "day": 12, "seen": 1 }]
				expected = BurrowBookUI.line("counted")
			"sold":
				state["sold"] += 6
				_host.pairing_state["slings"].clear()
				state["order"]["filled"] = 12
				expected = BurrowBookUI.line("sold")
			"changed":
				state["order"] = BookTest.new()._card(3, KIND, 12)
				expected = BurrowCase.line("order/changed")
		_show()
		if page._choice != 3 or page._value.text != "3" or page._message.text != PlayerText.glue(expected):
			return "A friend's %s disturbed the count: %s." % [change, page._message.text]
	return ""


func test_friends_cancel_yes_and_leave_the_dial_alone() -> String:
	return await PageTest.new()._in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		for guest: bool in [false, true]:
			var why: String = await _play(world, scene, guest, _friends)
			if why != "":
				return why
		return "")


func _layout(world: ClaimWorld, scene: WalkAreaScene) -> String:
	for size: float in [1.0, 1.15, 1.25]:
		world._tree().root.content_scale_factor = size
		_prepare()
		var book: Dictionary = GameState.burrow_end_state
		book["hatched"] = TankRoom.HABITS.keys()
		book["rounds"][KIND] = [{ "day": 6, "seen": 4 }, { "day": 8, "seen": 6 }, { "day": 10, "seen": 5 }]
		book["stage"] = "counted"
		var count: BurrowBookUI = await _open(world, scene, "bays")
		if count == null:
			return "No count at %s." % size
		count._buttons["help"].pressed.emit()
		await world._frames(4)
		var why: String = _fits(count)
		var closed: int = 6 - BurrowBook.at_home(KIND, 6, 12)
		if why != "" or not count._detail.text.contains(PlayerText.glue("Seen: 4 to 6 of 6. Closed tonight: %d." % closed)):
			return "Count at %s: %s, %s." % [size, why, count._detail.text]
		for door: int in range(1, 7):
			var word: String = "closed" if BurrowBook.is_closed(KIND, door, 12) else "at home"
			if not count._help.text.contains(("Door %d: %s." % [door, word]).replace(" ", "\u00a0")):
				return "Door %d not described: %s." % [door, count._help.text]
		var cards: BurrowBookUI = await _open(world, scene, "cards")
		if cards == null:
			return "No card at %s." % size
		cards._buttons["help"].pressed.emit()
		cards._buttons["send"].pressed.emit()
		await world._frames(4)
		why = _fits(cards)
		if why != "" or not cards._buttons["yes"].is_visible_in_tree() or not cards._detail.text.contains(PlayerText.glue("72 CR")) \
				or not cards._detail.text.contains("12") or not cards._summary.text.contains(PlayerText.glue(Substrates.species_name(BookTest.TREE))):
			return "Card at %s: %s, %s, %s." % [size, why, cards._summary.text, cards._detail.text]
		world._tree().root.push_input(world._press(KEY_ESCAPE))
		await world._frames(3)
		if is_instance_valid(cards) or RoverController.input_blocked:
			return "Escape did not give walking back."
	return ""


func test_board_before_walkout_and_both_faces_at_every_text_size() -> String:
	return await PageTest.new()._in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		await PageTest.new()._use(world, scene, "cards")
		if world._tree().get_first_node_in_group(BurrowBedUI.GROUP) != null \
				or scene._hint.text != PlayerText.glue(BurrowCase.station_line(GameState, "cards")):
			return "Before walkout the board should still say today's line."
		var was: float = world._tree().root.content_scale_factor
		var why: String = await _play(world, scene, false, _layout)
		world._tree().root.content_scale_factor = was
		return why)


func _next_evening(world: ClaimWorld, scene: WalkAreaScene) -> String:
	var page: BurrowBookUI = await _open(world, scene, "bays")
	if page == null:
		return "No count page."
	page._buttons["help"].pressed.emit()
	page._buttons["more"].pressed.emit()
	if page._help.text == "" or not page._detail.text.contains("Closed"):
		return "Taddy's list tells every door: %s." % page._detail.text
	GameClock.elapsed_days = GameClock.elapsed_at_hour(13, 20.0)
	await world._frames(3)
	if page._choice != -1 or not page._buttons["write"].disabled or page._help.text != "" or page._detail.text.contains("Closed") \
			or page._message.text != PlayerText.glue(BurrowCase.line("round/day")):
		return "Last evening's number and list may not stay: %d, %s, %s." % [page._choice, page._help.text, page._message.text]
	return _fits(page)


func test_a_count_does_not_carry_into_the_next_evening() -> String:
	return await PageTest.new()._in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		for guest: bool in [false, true]:
			var why: String = await _play(world, scene, guest, _next_evening)
			if why != "":
				return why
		return "")


func test_guest_sees_a_sale_while_waiting_for_a_count_reply() -> String:
	return await PageTest.new()._in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		return await _play(world, scene, true, _sale_during_count))


func _sale_during_count(world: ClaimWorld, scene: WalkAreaScene) -> String:
	var page: BurrowBookUI = await _open(world, scene, "bays")
	if page == null:
		return "No count page."
	page._buttons["more"].pressed.emit()
	page._buttons["write"].pressed.emit()
	if not page._busy:
		return "The guest should be waiting."
	_host.burrow_end_state["sold"] += 6
	_host.pairing_state["slings"][KIND] -= 6
	_show()
	await world._frames(4)
	var both: String = BurrowCase.line("round/wrong") + " " + BurrowBookUI.line("sold")
	if page._busy or page._message.text != PlayerText.glue(both):
		return "The count reply and the friend's sale should both be shown: %s." % page._message.text
	return ""
