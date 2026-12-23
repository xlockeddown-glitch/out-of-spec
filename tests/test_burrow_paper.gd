extends RefCounted
## Slice 514: the Dealer Agreement, on the farm and on the page. test_burrow_coop.gd signs it over
## the wire.

const HomesTest = preload("res://tests/test_burrow_homes.gd")
const SoilTest = preload("res://tests/test_burrow_soil.gd")
const BookTest = preload("res://tests/test_burrow_book.gd")
const PageTest = preload("res://tests/test_burrow_bed_ui.gd")
const UiTest = preload("res://tests/test_burrow_book_ui.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const KIND: String = "curlyhair"
const FIVE: Array[String] = ["curlyhair", "crystal_weaver", "mexican_redknee", "terracotta_knee", "cobalt_sentinel"]
const LONG: Array[String] = ["Wilhelmina Overt", "Bartholomew Wump", "Montgomery Mowwm", "Gwendolyn Wammow"]

var _ui := UiTest.new()


## Everything the paper asks of the book, and a card and a rack to sell from.
func _ready_book() -> Dictionary:
	var book: Dictionary = BookTest.new()._book()
	book["hatched"] = FIVE.duplicate()
	book["sold"] = 40
	book["order"] = BookTest.new()._card(1, KIND, 11)
	return book


func _trust(farm: GameStateScript) -> void:
	farm.credibility = farm._cred_bands()[farm._band_index_named(BurrowPaper.BAND)]["min_points"]


func _with_ready(body: Callable) -> String:
	return HomesTest.new()._with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		farm.burrow_end_state = _ready_book()
		_trust(farm)
		SoilTest.new()._at(farm, "cards")
		return body.call(farm, walkers))


func _all_of(farm: GameStateScript) -> Dictionary:
	return farm.farm_to_dict().duplicate(true)


# --- Signing ---------------------------------------------------------------------------------

func test_refusals_come_in_order_and_are_free() -> String:
	return _with_ready(func(farm: GameStateScript, _walkers: Node) -> String:
		var told: Array[int] = []
		farm.burrow_end_changed.connect(func() -> void: told.append(1))
		var book: Dictionary = farm.burrow_end_state
		# Everything is wrong at first, and each step puts one thing right.
		book.merge({ "stage": "beds", "hatched": FIVE.slice(0, 3), "sold": 12 }, true)
		farm.credibility = 0
		SoilTest.new()._at(farm, "bays")
		var said := BookTest.new()
		var before: Dictionary = _all_of(farm)
		FarmCommands.guest = true
		var guest: Dictionary = farm.burrow_sign(9)
		FarmCommands.guest = false
		if not said._said(guest, "not_host") or not said._said(farm.burrow_sign(9), "too_far_cards"):
			return "First the host, then the reach."
		SoilTest.new()._at(farm, "cards")
		if not said._said(farm.burrow_sign(9), "paper/before") or _all_of(farm) != before:
			return "Before the walk the board isn't in use, free."
		book.merge({ "stage": "walkout", "signed": 5 }, true)
		before = _all_of(farm)
		if not said._said(farm.burrow_sign(9), "paper/already", true) or _all_of(farm) != before:
			return "Signed already comes before the conditions and the names, and writes nothing."
		book["signed"] = 0
		var trusted: int = farm._cred_bands()[farm._band_index_named(BurrowPaper.BAND)]["min_points"]
		# The band is one constant: its name and the one below it come from the farm's own table.
		var needed: String = BurrowPaper.line("band") % [farm._cred_bands()[0]["name"], BurrowPaper.BAND]
		var below: String = BurrowPaper.line("band") % [farm._cred_bands()[farm.credibility_band_index(trusted - 1)]["name"], BurrowPaper.BAND]
		var many: Array = FIVE.duplicate()
		for species: String in TankRoom.HABITS:
			if species not in many:
				many.append(species)
		if many.size() <= 10:
			return "The game has only %d kinds, too few to go past ten." % many.size()
		for row: Array in [
				[3, 12, 0, "Three kinds of five hatched. 12 sold of 40. " + needed],
				[4, 40, trusted, "Four kinds of five hatched."],
				[5, 39, trusted, "39 sold of 40."],
				[5, 40, trusted - 1, below],
				[1, 0, trusted, "One kind of five hatched. 0 sold of 40."],
				[6, 12, trusted, "12 sold of 40."],
				[many.size(), 39, trusted, "39 sold of 40."]]:
			book["hatched"] = many.slice(0, row[0])
			book["sold"] = row[1]
			farm.credibility = row[2]
			before = _all_of(farm)
			var answer: Dictionary = farm.burrow_sign(9)
			if answer != { "ok": false, "line": row[3] } or " ".join(BurrowPaper.missing(farm)) != row[3] or _all_of(farm) != before:
				return "Wanted '%s', got %s." % [row[3], answer]
			if row[0] >= 5 and BurrowPaper.terms(farm)[0] != { "line": "Five kinds of five hatched.", "met": true }:
				return "%d kinds read as %s." % [row[0], BurrowPaper.terms(farm)[0]]
		book["hatched"] = FIVE.duplicate()
		book["sold"] = 40
		farm.credibility = trusted
		before = _all_of(farm)
		var here: int = farm.players_present().size()
		for people: int in [here + 1, here - 1, -1]:
			if not said._said(farm.burrow_sign(people), "paper/people") or _all_of(farm) != before:
				return "%d names, with %d here, were not refused free." % [people, here]
		return "" if told.is_empty() else "A refusal sent a signal.")


func test_the_command_takes_one_whole_number() -> String:
	for args: Array in [[], [true], [1.0], ["1"], [1, "player_2"]]:
		if FarmCommands.problem(&"burrow_sign", args) == "":
			return "Bad signing accepted: %s." % [args]
	return FarmCommands.problem(&"burrow_sign", [1])


func test_signing_writes_the_day_and_nothing_else() -> String:
	return _with_ready(func(farm: GameStateScript, _walkers: Node) -> String:
		for audited: bool in [false, true]:
			farm.burrow_end_state["signed"] = 0
			farm.master_audit_passed = audited
			var told: Array[int] = []
			var tell: Callable = func() -> void: told.append(1)
			farm.burrow_end_changed.connect(tell)
			var wanted: Dictionary = _all_of(farm)
			wanted["burrow_end_state"]["signed"] = 12
			var now: float = GameClock.elapsed_days
			var phone: int = farm.phone_count
			var people: int = farm.players_present().size()
			if not BookTest.new()._said(farm.burrow_sign(people), "paper/done", true) or _all_of(farm) != wanted:
				return "Audited %s: only the day may be written." % audited
			if not BookTest.new()._said(farm.burrow_sign(people), "paper/already", true) or _all_of(farm) != wanted:
				return "Audited %s: a second signing writes nothing." % audited
			farm.burrow_end_changed.disconnect(tell)
			if told.size() != 1 or GameClock.elapsed_days != now or farm.phone_count != phone:
				return "Audited %s: one signal, no clock and no call." % audited
		return "")


func test_a_huge_day_still_signs_a_book_that_loads() -> String:
	return _with_ready(func(farm: GameStateScript, _walkers: Node) -> String:
		var was: float = GameClock.elapsed_days
		GameClock.elapsed_days = float(BurrowCase.MAX_DAY) * 50.0
		var answer: Dictionary = farm.burrow_sign(farm.players_present().size())
		var day: Variant = farm.burrow_end_state["signed"]
		var problem: String = BurrowCase.problem(farm.burrow_end_state)
		var mended: bool = BurrowPaper.mend(farm.burrow_end_state, GameClock.get_day_index())
		GameClock.elapsed_days = was
		if not answer["ok"] or day != BurrowCase.MAX_DAY or problem != "" or mended:
			return "A far-off day signs, capped, and the book still loads: %s, %s, '%s'." % [answer, day, problem]
		return "")


func test_sixty_ready_days_sign_nothing() -> String:
	return _with_ready(func(farm: GameStateScript, _walkers: Node) -> String:
		for day: int in range(13, 73):
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 6.0)
			farm._on_day_started(day)
			_trust(farm)
			if farm.burrow_end_state["signed"] != 0 or not BurrowPaper.missing(farm).is_empty():
				return "Day %d: %s, missing %s." % [day, farm.burrow_end_state["signed"], BurrowPaper.missing(farm)]
		return "")


# --- Saves -----------------------------------------------------------------------------------

func test_the_day_loads_mends_and_is_checked() -> String:
	return _with_ready(func(farm: GameStateScript, _walkers: Node) -> String:
		var save: Dictionary = _all_of(farm)
		# What the paper asks may change, so a book that no longer meets it still loads.
		var few: Dictionary = _ready_book()
		few.merge({ "hatched": [KIND], "sold": 0, "signed": 9 }, true)
		var ahead: Dictionary = _ready_book()
		ahead["signed"] = 30
		for row: Array in [[_ready_book(), 0], [few, 9], [ahead, 12]]:
			save["burrow_end_state"] = row[0]
			var why: String = HomesTest.new()._loaded(save, func(other: GameStateScript) -> String:
				var signed: Variant = other.burrow_end_state["signed"]
				return "" if signed is int and signed == row[1] else "Wanted day %d, got %s." % [row[1], signed])
			if why != "":
				return why
		var bad: Array[Dictionary] = []
		var with: SoilTest = SoilTest.new()
		for value: Variant in [1e300, INF, NAN, 1.0, 0.0, true, false, null, "1", [], -1, BurrowCase.MAX_DAY + 1]:
			bad.append(with._with(_ready_book(), "signed", value))
		for stage: String in ["none", "met", "beds"]:
			var early: Dictionary = with._book(stage)
			if BurrowCase.problem(early) != "":
				return "Setup: the %s book is good before it is signed." % stage
			bad.append(with._with(early, "signed", 5))
		var nine: Dictionary = _ready_book()
		nine.erase("order")
		nine.erase("signed")
		nine.erase("rogue_mornings")
		nine.erase("sign")
		bad.append(nine)
		bad.append(with._with(_ready_book(), "extra", 0))
		var no_order: Dictionary = _ready_book()
		no_order.erase("order")
		bad.append(no_order)  # Ten keys, but not the ten there were.
		var ten: Dictionary = BookTest.new()._counted()
		ten.erase("signed")
		ten.erase("rogue_mornings")
		ten.erase("sign")
		var words: Variant = DataManager._raw[BurrowCase.TABLE]
		var out: String = ""
		for empty: bool in [false, true]:
			if empty:
				DataManager._raw[BurrowCase.TABLE] = {}
			for book: Dictionary in [ten, few, with._with(_ready_book(), "signed", BurrowCase.MAX_DAY)]:
				if BurrowCase.problem(book) != "":
					out = "Good book refused: %s, %s." % [BurrowCase.problem(book), book]
			for book: Dictionary in bad:
				if BurrowCase.problem(book) == "":
					out = "Bad book accepted: %s." % book
		DataManager._raw[BurrowCase.TABLE] = words
		return out)


# --- The page --------------------------------------------------------------------------------

## Runs `body(world, scene)` solo and as a guest, and puts back who was here.
func _on_page(body: Callable, ways: Array = [false, true]) -> String:
	return await PageTest.new()._in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var players: Array[String] = CoopSession.players.duplicate()
		var why: String = ""
		for guest: bool in ways:
			why = await _ui._play(world, scene, guest, body)
			CoopSession.players.assign(players)
			if why != "":
				why = "Guest %s: %s" % [guest, why]
				break
		return why)


## Everything ready on both ends, and the page open on the paper.
func _fresh(world: ClaimWorld, scene: WalkAreaScene) -> BurrowBookUI:
	CoopSession.players.assign(["player_1"])
	for farm: GameStateScript in [_ui._host, GameState]:
		farm.burrow_end_state = _ready_book()
		farm.pairing_state["slings"] = { KIND: 12 }
		_trust(farm)
	_ui._show()
	var page: BurrowBookUI = await _ui._open(world, scene, "cards")
	if page != null:
		page._buttons["paper"].pressed.emit()
		await world._frames(3)
	return page


func _says(page: BurrowBookUI, key: String) -> bool:
	return page._message.text == PlayerText.glue(BurrowCase.line(key))


func _turning(world: ClaimWorld, scene: WalkAreaScene, how: String) -> String:
	var page: BurrowBookUI = await _fresh(world, scene)
	if page == null or not page._paper:
		return "The agreement did not open."
	page._message.text = "Kept."
	var turn: Button = page._buttons["paper"]
	var spots: Array[Rect2] = [turn.get_global_rect(), page._buttons["send"].get_global_rect()]
	for face: int in 4:
		_ui._answers.clear()
		page._buttons["send"].pressed.emit()
		await world._frames(3)
		if not page._buttons["yes"].is_visible_in_tree():
			return "Face %d: no Yes to take away." % face
		turn.grab_focus()
		await _ui._press(world, how, spots[0].get_center())
		if page._paper != (face % 2 == 1) or page._armed or page._buttons["yes"].visible or not _ui._answers.is_empty() \
				or page._message.text != "Kept." or not turn.has_focus():
			return "Turn %d: paper %s, armed %s, sent %s, '%s'." % [face, page._paper, page._armed, _ui._answers, page._message.text]
		if [turn.get_global_rect(), page._buttons["send"].get_global_rect()] != spots:
			return "Turn %d moved the buttons: %s, not %s." % [face, [turn.get_global_rect(), page._buttons["send"].get_global_rect()], spots]
		var words: Array[String] = [page._buttons["help"].text, turn.text, page._buttons["send"].text, page._buttons["yes"].text]
		var wanted: Array[String] = [BurrowBookUI.line("about"), BurrowPaper.line("turn"), BurrowBookUI.line("send"), BurrowBookUI.line("yes")]
		if page._paper:
			wanted = [BurrowPaper.line("about"), BurrowPaper.line("back"), BurrowPaper.line("sign"), BurrowPaper.line("yes")]
		if words != wanted:
			return "Turn %d: the buttons read %s." % [face, words]
	return "" if _ui._host.burrow_end_state["signed"] == 0 and _ui._host.burrow_end_state["sold"] == 40 else "Turning signed or sold."


func _signing(world: ClaimWorld, scene: WalkAreaScene, how: String) -> String:
	for reply: String in ["people", "missing", "already", "done"]:
		var page: BurrowBookUI = await _fresh(world, scene)
		if page == null:
			return "No page."
		var host: GameStateScript = _ui._host
		var sign_it: Button = page._buttons["send"]
		var yes: Button = page._buttons["yes"]
		var spot: Rect2 = sign_it.get_global_rect()
		# The first press asks and only the second says yes: the two never carry the same words.
		if sign_it.text == yes.text or sign_it.text.begins_with("Yes") or not yes.text.begins_with("Yes"):
			return "Sign it must not read like its own Yes: %s / %s." % [sign_it.text, yes.text]
		sign_it.grab_focus()
		_ui._answers.clear()
		await _ui._press(world, how, spot.get_center())
		if not yes.is_visible_in_tree() or spot.intersects(yes.get_global_rect()) or not sign_it.has_focus():
			return "Yes must have its own spot and leave the focus on Sign it."
		await _ui._press(world, how, spot.get_center())
		if yes.is_visible_in_tree() or not _ui._answers.is_empty() or host.burrow_end_state["signed"] != 0:
			return "A second Sign it only takes Yes away."
		await _ui._press(world, how, spot.get_center())
		# Nothing tells the page of these before the press.
		var expected: String = BurrowCase.line("paper/" + reply)
		match reply:
			"people":
				CoopSession.players.append("player_2")
			"missing":
				host.burrow_end_state["sold"] = 39
				expected = "39 sold of 40."
			"already":
				host.burrow_end_state["signed"] = 12
		var why: String = await _ui._twice(world, page, "yes", how, expected)
		if why != "":
			return "%s: %s" % [reply, why]
		if host.burrow_end_state["signed"] != (12 if reply in ["already", "done"] else 0):
			return "%s: signed is %s." % [reply, host.burrow_end_state["signed"]]
		if reply != "done":
			continue
		if not sign_it.disabled or yes.visible or not page._detail.text.contains(PlayerText.glue("Signed for the whole farm on day 12.")):
			return "Signed: Sign it stays grey and the day is shown: %s." % page._detail.text
		page._buttons["paper"].pressed.emit()
		page._buttons["send"].pressed.emit()
		await world._frames(3)
		why = await _ui._twice(world, page, "yes", how, BurrowCase.line("order/done") % 72)
		if why != "" or host.burrow_end_state["sold"] != 46:
			return "Selling six after signing: %s, sold %s." % [why, host.burrow_end_state["sold"]]
	return ""


func test_no_turn_and_no_answer_repeats_by_key_pad_or_mouse() -> String:
	return await _on_page(func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		for how: String in ["key", "pad", "mouse"]:
			var why: String = await _turning(world, scene, how)
			if why == "":
				why = await _signing(world, scene, how)
			if why != "":
				return "By %s: %s" % [how, why]
		return "")


## The page's own copy changes, as when an update arrives.
func _friend_signs() -> void:
	_ui._host.burrow_end_state["signed"] = 12
	_ui._show()


func _friends(world: ClaimWorld, scene: WalkAreaScene) -> String:
	for change: String in ["signs", "signs while selling", "joins", "swaps", "leaves"]:
		var page: BurrowBookUI = await _fresh(world, scene)
		if page == null:
			return "No page."
		if change in ["swaps", "leaves"]:
			CoopSession.players.assign(["player_1", "player_2"])
			await world._frames(3)
			if page._armed or page._message.text != "":
				return "%s: a name that comes without Yes out needs no message." % change
		if change == "signs while selling":
			page._buttons["paper"].pressed.emit()
		page._buttons["send"].pressed.emit()
		await world._frames(3)
		if not page._buttons["yes"].is_visible_in_tree():
			return "%s: no Yes first." % change
		page._buttons["yes"].grab_focus()
		_ui._answers.clear()
		var key: String = "paper/people"
		match change:
			"signs", "signs while selling":
				key = "paper/friend"
				_friend_signs()
			"joins":
				CoopSession.players.append("player_2")
			"swaps":
				CoopSession.players.assign(["player_1", "player_3"])
			"leaves":
				CoopSession.players.assign(["player_1"])
		await world._frames(3)
		if page._armed or page._buttons["yes"].visible or not page._buttons["help"].has_focus() or not _says(page, key):
			return "%s: Yes stayed, or '%s'." % [change, page._message.text]
		await _ui._press(world, "key", Vector2.ZERO)
		if not _ui._answers.is_empty() or page._armed or not _says(page, key):
			return "%s: Enter afterwards must be harmless." % change
		if change in ["joins", "swaps"] and not page._detail.text.contains(PlayerText.glue(CoopUI.player_name(CoopSession.players[-1]))):
			return "%s: the new name is missing: %s." % [change, page._detail.text]
	# Losing the farm's standing tells no signal of the book.
	var last: BurrowBookUI = await _fresh(world, scene)
	last._buttons["send"].pressed.emit()
	GameState.credibility = 0
	await world._frames(3)
	if last._armed or not last._buttons["send"].disabled or not last._detail.text.contains(BurrowPaper.line("band") % [GameState._cred_bands()[0]["name"], BurrowPaper.BAND]):
		return "A standing that falls greys Sign it."
	return ""


func test_a_friend_who_signs_joins_or_leaves_takes_yes_away() -> String:
	return await _on_page(_friends)


func _copy_first(world: ClaimWorld, scene: WalkAreaScene) -> String:
	for own_first: bool in [true, false]:
		var page: BurrowBookUI = await _fresh(world, scene)
		page._buttons["send"].pressed.emit()
		page._buttons["yes"].pressed.emit()
		if not page._busy:
			return "The guest should be waiting."
		if own_first:
			await world._frames(4)
			if not page._buttons["send"].disabled:
				return "Sign it stays grey until the copy comes."
		# Only this end's copy: the host may not have the answer ready yet.
		GameState.burrow_end_state["signed"] = 12
		GameState.burrow_end_changed.emit()
		await world._frames(4)
		if page._busy or not _says(page, "paper/done"):
			return "Your own signing isn't a friend's (answer first: %s): %s." % [own_first, page._message.text]
	return ""


func test_a_guests_own_signing_is_not_a_friends() -> String:
	return await _on_page(_copy_first, [true])


func _layout(world: ClaimWorld, scene: WalkAreaScene) -> String:
	var root: Window = world._tree().root
	for size: float in [1.0, 1.15, 1.25]:
		root.content_scale_factor = size
		for signed: int in [0, 12]:
			var page: BurrowBookUI = await _fresh(world, scene)
			if page == null:
				return "No page at %s." % size
			CoopSession.players.clear()
			for i: int in LONG.size():
				var id: String = "player_%d" % (i + 1)
				CoopSession.players.append(id)
				GameState.player_loadouts[id] = { "name": LONG[i] }
			GameState.burrow_end_state["signed"] = signed
			GameState.burrow_end_changed.emit()
			await world._frames(3)
			page._buttons["help"].pressed.emit()
			page._message.text = PlayerText.glue(BurrowPaper.line("people"))
			if signed == 0:
				page._buttons["send"].pressed.emit()
			await world._frames(4)
			var why: String = _ui._fits(page)
			if why != "" or page._buttons["yes"].visible != (signed == 0) or page._help.text != PlayerText.glue(BurrowPaper.line("help")):
				return "At %s, signed %d: %s" % [size, signed, why]
			for name: String in LONG:
				if signed == 0 and not page._detail.text.contains(PlayerText.glue(name)):
					return "At %s '%s' is missing: %s." % [size, name, page._detail.text]
			var send: Rect2 = page._buttons["send"].get_global_rect()
			page._buttons["paper"].pressed.emit()
			await world._frames(4)
			why = _ui._fits(page)
			if why != "" or page._buttons["send"].get_global_rect() != send:
				return "At %s the card's face: %s, the button %s, not %s." % [size, why, page._buttons["send"].get_global_rect(), send]
	return ""


func test_both_faces_fit_with_four_long_names() -> String:
	var body: Callable = func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var root: Window = world._tree().root
		var was_size: Vector2i = root.content_scale_size
		var was_factor: float = root.content_scale_factor
		var was_names: Dictionary = GameState.player_loadouts.duplicate(true)
		root.content_scale_size = Vector2i(1536, 864)
		var why: String = await _layout(world, scene)
		root.content_scale_size = was_size
		root.content_scale_factor = was_factor
		GameState.player_loadouts = was_names
		return why
	return await _on_page(body, [false])
