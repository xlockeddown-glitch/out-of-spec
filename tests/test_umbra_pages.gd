extends RefCounted
## The viewers page and the strip page (slice 563), as host and as guest, and the way in to them.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const SoilTest = preload("res://tests/test_burrow_soil.gd")
const PadTest = preload("res://tests/test_burrow_bed_ui.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const Phone: GDScript = preload("res://tests/test_phone_readable.gd")
const NOON: float = 11.25

var _world: ClaimWorld = ClaimWorld.new()
var _host: GameStateScript  # The farm the commands land on.
var _answers: int = 0


func _root() -> Window:
	return _world._tree().root


func _middle(k: int) -> float:
	return UmbraSky.middle_h(k) / 24.0


func _plain(text: String) -> String:
	return text.replace(" ", " ")


func _show() -> void:
	if FarmCommands.guest:
		GameState.umbra_state = _host.umbra_state.duplicate(true)
	GameState.umbra_changed.emit()


func _book(stage: String, more: Dictionary = {}) -> void:
	var state: Dictionary = UmbraCase.clean()
	state["stage"] = stage
	state.merge(more, true)
	_host.umbra_state = state
	_show()


func _stand(at: Vector2) -> void:
	if FarmCommands.guest:
		_host.walkers_node.stand(_host.local_player_id, Vector3(at.x, 0.0, at.y))
	await _world._stand(at)


func _answered(action: StringName, _args: Array, _answer: Variant) -> void:
	if action in [&"umbra_view", &"umbra_set"]:
		_answers += 1


## Runs `body` on a camp at noon, as the host or as a guest, and puts everything back.
func _play(guest: bool, stage: String, at: Vector2, body: Callable) -> String:
	var saved: Dictionary = _world._saved()
	var speed: float = GameClock.seconds_per_day
	var remote: Callable = FarmCommands.remote
	var scale: float = _root().content_scale_factor
	var screen: Vector2i = _root().content_scale_size
	_root().content_scale_size = Vector2i(1536, 864)
	GameClock.seconds_per_day = 0.0
	GameClock.elapsed_days = NOON
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.set_world_seed(560)
	_host = GameState
	if guest:
		_host = GameStateScript.new()
		_host.build_registry()
		_host.set_world_seed(560)
		_host.local_player_id = "player_1"
		SoilTest.new()._walkers_for(_host)
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			await _world._frames(1)
			FarmCommands.guest = false
			var answer: Variant = _host.callv(action, args)
			FarmCommands.guest = true
			return answer
		FarmCommands.guest = true
	_book(stage)
	FarmCommands.answered.connect(_answered)
	await _stand(at)
	var got: Variant = await body.call()
	FarmCommands.answered.disconnect(_answered)
	for node: Node in _world._tree().get_nodes_in_group(UmbraPage.GROUP):
		node.free()
	if guest:
		# Leaving a guest farm clears its walkers on the next tick.
		FarmCommands.guest = false
		await _world._frames(1)
		_host.walkers_node.free()
		_host.free()
	_root().content_scale_factor = scale
	_root().content_scale_size = screen
	GameClock.seconds_per_day = speed
	FarmCommands.remote = remote
	_world._put_back(saved)
	return got if got is String else "The page test stopped early."


func _both_ways(stage: String, at: Vector2, body: Callable) -> String:
	for guest: bool in [false, true]:
		var why: String = await _play(guest, stage, at, body)
		if why != "":
			return "Guest %s: %s" % [guest, why]
	return ""


func _open(kind: String) -> UmbraPage:
	for node: Node in _world._tree().get_nodes_in_group(UmbraPage.GROUP):
		node.free()
	if kind == "viewers":
		UmbraMeterUI.open_for(_root())
	else:
		UmbraStripUI.open_for(_root())
	await _world._frames(4)
	return _world._tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraPage


## Does not wait, so that two of these land in one frame.
func _press(how: String, at: Vector2) -> void:
	match how:
		"key":
			_root().push_input(_world._press(KEY_ENTER))
		"pad":
			_root().push_input(PadTest.new()._pad(JOY_BUTTON_A))
		"mouse":
			for down: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = down
				click.position = at
				click.global_position = at
				_root().push_input(click, true)


## Every word on the page, buttons too or not.
func _words(page: UmbraPage, buttons: bool = true) -> String:
	var out := PackedStringArray()
	for node: Node in page.find_children("*", "Control", true, false):
		if (node is Label or (buttons and node is Button)) and (node as Control).is_visible_in_tree():
			out.append(str(node.get(&"text")))
		if node is UmbraStripUI.Plot and node.is_visible_in_tree():
			out.append_array(node.words())
	return _plain("\n".join(out))


# --- The viewers page -------------------------------------------------------------------

func _readings() -> String:
	var page: UmbraMeterUI = await _open("viewers") as UmbraMeterUI
	if page == null:
		return "No viewers page."
	for cap: bool in [false, true]:
		page._buttons["cap_on" if cap else "cap_off"].pressed.emit()
		for i: int in UmbraCase.VIEWERS:
			page._buttons["viewer_%d" % i].pressed.emit()
			var lux: float = UmbraCase.num("viewers/cap_lux") if cap else UmbraCase.viewer_lux(i)
			var want: String = _plain(UmbraMeters.line("reading").format({ "value": SP811.number(lux, 1) }))
			if _plain(page._reading.text) != want:
				return "Viewer %d, cap %s: %s, not %s." % [i + 1, cap, page._reading.text, want]
			if not page._buttons["viewer_%d" % i].text.ends_with(UmbraMeters.line("mark_0")):
				return "An unmarked viewer says so: %s." % page._buttons["viewer_%d" % i].text
	page._buttons["cap_off"].pressed.emit()
	page._buttons["viewer_0"].pressed.emit()
	# The marks as they should be, and each one the other way round: the page says the same.
	var said: Array[String] = []
	for right: bool in [true, false]:
		var bits: int = 0
		for i: int in UmbraCase.VIEWERS:
			bits |= (UmbraMeters.SAFE if (i != 6) == right else UmbraMeters.UNSAFE) << (2 * i)
		_book("camped", { "viewers": bits })
		said.append(_words(page, false))
		if _plain(page._status.text) != UmbraMeters.line("all_marked"):
			return "All eleven are marked: '%s'." % page._status.text
	if said[0] != said[1]:
		return "The page tells right marks from wrong: %s / %s." % said
	for word: String in ["subtract", "take off", "taken off", "minus", "stray", "correct", "wrong"]:
		if _words(page).to_lower().contains(word):
			return "The page tells '%s'." % word
	GameClock.elapsed_days = 11.5  # 18:00
	await _world._frames(3)
	if _plain(page._reading.text) != UmbraMeters.line("no_sun"):
		return "After hours there is no number: %s." % page._reading.text
	_book("viewed")
	return "" if page._buttons["safe"].disabled and page._buttons["unsafe"].disabled else "Later the page is only for reading."


func test_the_meter_reads_and_gives_nothing_away() -> String:
	return await _both_ways("camped", UmbraMeters.card_at(), _readings)


# --- The strip page ---------------------------------------------------------------------

func _passes(stage: String, windows: Array) -> void:
	GameClock.elapsed_days = _middle(windows.back()) + 0.05
	_book(stage, { "strips": windows.duplicate(), "strip_posts": windows.map(func(_k: int) -> int: return 3) })


func _sides(page: UmbraStripUI, k: int, timed: bool) -> String:
	if page._buttons.now.visible != timed:
		return "NOW must first appear after Blink."
	for post: int in [UmbraSky.CAMP, UmbraSky.EAST]:
		var read: Dictionary = UmbraSky.read_strip(UmbraSky.strip(560, k, post))
		if read.is_empty() or not page._graphs[post].visible:
			return "Pass %d has no strip of meter %d." % [k, post]
		var side: String = _plain(page._sides[post].text)
		for key: String in ["steady", "bottom"]:
			var want: String = UmbraMeters.line("lowest" if key == "bottom" else key).format({ "lux": SP811.integer(roundi(read[key] / 10.0) * 10) })
			if not side.contains(_plain(want)):
				return "'%s' is not in '%s'." % [want, side]
		for key: String in ["down", "up"]:
			var want: String = UmbraMeters.line(key).format({ "s": SP811.number(read[key], 1) })
			if side.contains(_plain(want)) != timed:
				return "Times shown %s: '%s' in '%s'." % [timed, want, side]
		var written: Dictionary = UmbraSky.strip(GameState.world_seed, k, post)
		if page._plots[post].lux != written["lux"] or page._plots[post].seconds != written["s"]:
			return "A graph differs from the meter strip."
		if page._plots[post].marks != ([read["down"], read["up"]] if timed else []):
			return "The graph has the wrong marks."
		if page._plots[post].timed != timed:
			return "The graph's times should be %s." % timed
	var words: String = _words(page)
	if words.contains(UmbraMeters.line("axis_seconds")) != timed or not timed and RegEx.create_from_string("(?i)\\btime\\b").search(words) != null:
		return "Unexpected time axis: %s." % words
	if words.contains("%") or RegEx.create_from_string("(?i)(pass|eclipse)\\s*\\d").search(words) != null:
		return "A share or an eclipse number: %s." % words
	return "" if timed or RegEx.create_from_string("\\d ?s\\b").search(words) == null else "Seconds before 'blinked': %s." % words


func _strips() -> String:
	var page: UmbraStripUI = await _open("strips") as UmbraStripUI
	if page == null:
		return "Rack unavailable at %s." % ClaimCase.foot_of(GameState, GameState.local_player_id)
	for id: String in ["name_0", "name_1"]:
		if not page._buttons[id].flat or not page._buttons[id].get_theme_stylebox("normal") is StyleBoxEmpty:
			return "Meter heading %s still looks actionable." % id
	if not page._none.visible or _plain(page._none.text) != UmbraMeters.line("no_strip"):
		return "With no strip the page says so: %s." % _words(page)
	_book("viewed", { "out": 3, "since": NOON })
	GameClock.elapsed_days = _middle(31) + 0.1
	page._process(0.5)
	if page._chosen_k != 31 or not page._harmless().has_focus():
		return "An unattended strip should appear without moving focus."
	var why: String = _sides(page, 31, false)
	if why != "" or page._none.visible or page._graphs[2].visible:
		return "One pass, two meters: %s." % why
	_passes("viewed", [31, 33, 35, 44])
	for slot: int in 4:
		var day: int = floori(_middle([31, 33, 35, 44][slot])) + 1
		var button: Button = page._buttons["pass_%d" % slot]
		if not button.visible or not _plain(button.text).contains(UmbraMeters.line("day").format({ "day": day })):
			return "Pass %d goes by day %d: %s." % [slot, day, button.text]
	page._buttons["pass_1"].grab_focus()
	page._buttons["pass_1"].pressed.emit()
	_passes("viewed", [33, 35, 44, 46])
	if page._chosen_k != 33 or not page._buttons["pass_0"].has_focus():
		return "A new strip moved the chosen pass or the focus: %d." % page._chosen_k
	why = _sides(page, 33, false)
	if why != "":
		return why
	_passes("blinked", [33, 35, 44, 46])
	return _sides(page, 33, true)


func test_the_strips_show_times_only_from_blinked() -> String:
	return await _both_ways("viewed", UmbraMeters.rack_at(), _strips)


# --- Sizes, presses and the way in ------------------------------------------------------

func _fits(page: UmbraPage) -> String:
	var window: Rect2 = page.get_viewport().get_visible_rect()
	var panel: Rect2 = page._panel.get_global_rect()
	if not window.encloses(panel):
		return "%s is outside %s." % [panel, window]
	for node: Node in page.find_children("*", "Control", true, false):
		var control := node as Control
		if not (node is Label or node is Button) or not control.is_visible_in_tree():
			continue
		var short: bool = node is Label and (node as Label).get_visible_line_count() < (node as Label).get_line_count()
		if node is Label:
			var font: Font = control.get_theme_font(&"font")
			for word: String in (node as Label).text.replace("\n", " ").split(" "):
				if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size(&"font_size")).x > control.size.x + 0.5:
					return "Word too wide: '%s'." % word
		if short or control.size.x + 0.5 < control.get_minimum_size().x or not panel.grow(1.0).encloses(control.get_global_rect()):
			return "Cut: '%s' at %s." % [node.get(&"text"), control.get_global_rect()]
	for down: InputEvent in [_world._press(KEY_DOWN), PadTest.new()._pad(JOY_BUTTON_DPAD_DOWN)]:
		var reached: Dictionary = {}
		for i: int in page._stops().size():
			_root().push_input(down)
			reached[page.get_viewport().gui_get_focus_owner()] = true
		if not page._stops().all(func(stop: Button) -> bool: return reached.has(stop)):
			return "Not every stop is reached by %s." % down
	return ""


func _sizes() -> String:
	for size: float in [1.0, 1.15, 1.25]:
		_root().content_scale_factor = size
		for kind: String in ["viewers", "strips"]:
			if kind == "viewers":
				await _stand(UmbraMeters.card_at())
				_book("camped")
			else:
				await _stand(UmbraMeters.rack_at())
				_passes("blinked", [31, 33, 35, 44])
				_host.umbra_state["strip_posts"].fill(15)
				_show()
			var page: UmbraPage = await _open(kind)
			if page == null:
				return "No %s page at %s." % [kind, size]
			page._message.text = PlayerText.glue(UmbraMeters.line("writing"))  # The longest answer.
			await _world._frames(3)
			var why: String = _fits(page)
			if why != "":
				return "%s at %s: %s" % [kind, size, why]
			GameClock.elapsed_days = NOON
	return ""


func test_both_pages_fit_at_every_text_size() -> String:
	return await _play(false, "camped", UmbraMeters.card_at(), _sizes)


func _phone_bounds(page: UmbraStripUI) -> String:
	var root: Window = _root()
	var pixels: Transform2D = root.get_stretch_transform()
	var screen := Rect2(Vector2.ZERO, Vector2(root.size))
	var areas: Array[Node] = page.find_children("*", "ScrollContainer", true, false)
	if areas.is_empty() or not (areas[0] as ScrollContainer).is_visible_in_tree():
		return "The meter readings need a scroll area on the phone."
	var scroll := areas[0] as ScrollContainer
	var clip: Rect2 = scroll.get_global_rect()
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	if not bar.visible or bar.max_value <= bar.page:
		return "The four recordings should need scrolling and show a scrollbar."
	var scroll_key: Button = page._buttons.scroll
	if not scroll_key.is_visible_in_tree() or scroll_key.text != UmbraMeters.line("scroll_more"):
		return "The page does not show how to read what is below."
	var contents := Rect2(clip.position - Vector2(0, bar.value), Vector2(bar.position.x, bar.max_value))
	for node: Node in page.find_children("*", "Control", true, false):
		var it := node as Control
		if not it.is_visible_in_tree():
			continue
		var rect: Rect2 = it.get_global_rect()
		if scroll.is_ancestor_of(it) and it != bar:
			if not contents.grow(1.0).encloses(rect):
				return "%s at %s is outside the scroll content %s." % [it, rect, contents]
		elif not screen.grow(1.0).encloses(pixels * rect):
			return "%s at %s is outside the phone." % [it, pixels * rect]
		if it is Button and (pixels * rect).size.y < PhoneZoom.KEY - 0.5:
			return "%s is too short for touch at %s." % [(it as Button).text, pixels * rect]
	for down: InputEvent in [_world._press(KEY_DOWN), PadTest.new()._pad(JOY_BUTTON_DPAD_DOWN)]:
		var reached: Dictionary[Button, bool] = {}
		var stops: Array[Button] = page._stops()
		for i: int in stops.size():
			root.push_input(down)
			await _world._frames(2)
			var key := root.gui_get_focus_owner() as Button
			if key == null or (scroll.is_ancestor_of(key) and not clip.grow(1.0).encloses(key.get_global_rect())):
				return "The phone scroll did not follow the focused button."
			reached[key] = true
		if not stops.all(func(stop: Button) -> bool: return reached.has(stop)):
			return "The phone has a button that cannot be reached by %s." % down
	bar.value = 0.0
	while scroll_key.text == UmbraMeters.line("scroll_more"):
		var before: float = bar.value
		scroll_key.pressed.emit()
		if bar.value <= before:
			return "The scroll button did not bring more of the readings into view."
	await _world._frames(2)
	if not clip.grow(1.0).encloses(page._plots.back().get_global_rect()):
		return "The scroll button did not reach the last recording."
	scroll_key.pressed.emit()
	if bar.value != 0.0:
		return "The scroll button did not return to the top."
	return ""


## The window grows and comes back small: the focused day is still in view.
func _phone_regrown(page: UmbraStripUI) -> String:
	var day: Button = page._buttons["pass_3"]
	day.grab_focus()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		_root().size = size
		var late: String = await Phone._until_the_phone_looks([page])
		if late != "":
			return late
	if not day.has_focus() or not page._scroll.get_global_rect().grow(1.0).encloses(day.get_global_rect()):
		return "After the window changed size the focused day is out of view."
	return ""


func _phone_strips() -> String:
	var root: Window = _root()
	var saved_size: Vector2i = root.size
	var saved_aspect: Window.ContentScaleAspect = root.content_scale_aspect
	root.size = Vector2i(844, 390)
	GameSettings.fill(root)
	var zoom := PhoneZoom.new()
	root.add_child(zoom)
	_passes("blinked", [31, 33, 35, 44])
	_host.umbra_state["strip_posts"].fill(15)
	_show()
	var why: String = ""
	for factor: float in [GameSettings.TEXT_SIZES[0], GameSettings.TEXT_SIZES.back()]:
		root.content_scale_factor = factor
		var page := await _open("strips") as UmbraStripUI
		if page == null:
			why = "The rack did not open at text size %s." % factor
			break
		page._message.text = PlayerText.glue(UmbraMeters.line("writing"))
		var late: String = await Phone._until_the_phone_looks([page])
		why = late if late != "" else await _phone_bounds(page)
		if why.is_empty():
			why = await _phone_regrown(page)
		page.free()
		if not why.is_empty():
			why = "Text size %s: %s" % [factor, why]
			break
	zoom.free()
	root.size = saved_size
	root.content_scale_aspect = saved_aspect
	return why


func test_the_strips_fit_a_phone_with_normal_and_large_text() -> String:
	return await _play(false, "blinked", UmbraMeters.rack_at(), _phone_strips)


func _friend() -> String:
	var page: UmbraStripUI = await _open("strips") as UmbraStripUI
	page._buttons["put_0"].grab_focus()
	_book("viewed", { "out": 1, "since": NOON })
	if not page._harmless().has_focus():
		return "A friend put it out: the focus stays on a dead key."
	GameClock.elapsed_days = _middle(31) + 0.1
	page._process(0.5)
	page._buttons["pass_0"].grab_focus()
	_book("viewed", { "strips": [31], "strip_posts": [1] })
	var reads: bool = page._chosen_k == 31 and page._graphs[0].visible and page._buttons["pass_0"].has_focus()
	return "" if reads else "A friend took the meter in, and the strip being read went away."


func test_a_friend_at_the_same_rack_disturbs_nothing() -> String:
	return await _both_ways("viewed", UmbraMeters.rack_at(), _friend)


func _stick() -> String:
	var page: UmbraPage = await _open("viewers")
	for step: int in [1, 2]:
		for value: float in [0.4, 0.7, 0.9, 1.0, 0.0]:
			var push := InputEventJoypadMotion.new()
			push.axis = JOY_AXIS_LEFT_X
			push.axis_value = value
			_root().push_input(push)
		if not page._buttons["viewer_%d" % step].has_focus():
			return "Push %d of the stick should move the focus one step: %s." % [step, _root().gui_get_focus_owner()]
	return ""


func test_one_push_of_the_stick_is_one_step() -> String:
	return await _play(false, "camped", UmbraMeters.card_at(), _stick)


## `key` twice in one frame, then `other` at once: one command. After the hold, `other` works.
func _twice(kind: String, how: String, key: String, other: String, said: String) -> String:
	var page: UmbraPage = await _open(kind)
	if page == null:
		return "No %s page." % kind
	var button: Button = page._buttons[key]
	button.grab_focus()
	_answers = 0
	var spot: Vector2 = button.get_global_rect().get_center()
	_press(how, spot)
	_press(how, spot)
	await _world._frames(4)
	_show()
	await _world._frames(2)
	if _answers != 1 or page._message.text != PlayerText.glue(said):
		return "Twice in one frame by %s: %d, '%s'." % [how, _answers, page._message.text]
	if not page._harmless().has_focus() or page._buttons["close"].has_focus():
		return "After %s the focus should rest on a harmless key." % how
	var held: Dictionary = _host.umbra_state.duplicate(true)
	var back: Button = page._buttons[other]
	back.grab_focus()
	_press(how, back.get_global_rect().get_center())
	await _world._frames(4)
	if _answers != 1 or _host.umbra_state != held or page._message.text != PlayerText.glue(said):
		return "Within the hold by %s: %d, '%s', %s." % [how, _answers, page._message.text, _host.umbra_state]
	OS.delay_msec(int(UmbraMeters.num("hold_ms")) + 50)
	back.grab_focus()
	_press(how, back.get_global_rect().get_center())
	await _world._frames(4)
	return "" if _answers == 2 else "After the hold %s by %s should answer: %d." % [other, how, _answers]


func _presses() -> String:
	var letter: String = UmbraStripUI._post_word(UmbraSky.CAMP, "meter")
	for how: String in ["key", "pad", "mouse"]:
		await _stand(UmbraMeters.card_at())
		_book("camped")
		var why: String = await _twice("viewers", how, "safe", "unsafe",
			UmbraMeters.line("marked").format({ "n": 1, "mark": UmbraMeters.line("mark_3") }))
		if why != "":
			return why
		await _stand(UmbraMeters.rack_at())
		_book("viewed")
		why = await _twice("strips", how, "put_0", "take_0", UmbraMeters.line("put_out").format({ "letter": letter }))
		if why != "":
			return why
		# A refused key stays live where it is: only the hold stops the second press.
		GameClock.elapsed_days = _middle(31) - 10.0 / GameClock.DEFAULT_SECONDS_PER_DAY
		_book("viewed", { "out": 1, "since": _middle(31) - 0.1 })
		why = await _twice("strips", how, "take_0", "take_0", UmbraMeters.line("writing"))
		if why != "":
			return why
		GameClock.elapsed_days = NOON
	return ""


func test_a_second_press_by_habit_does_nothing() -> String:
	return await _both_ways("camped", UmbraMeters.card_at(), _presses)


func _way_in(farm: Node) -> String:
	var card: Vector2 = UmbraMeters.card_at()
	var rack: Vector2 = UmbraMeters.rack_at()
	_host = GameState
	_book("")
	await _world._stand(card)
	if not farm._umbra_target().is_empty():
		return "Before the camp there is nothing to use."
	# [stage, where, what E takes]
	for row: Array in [["camped", card, "card"], ["camped", rack + Vector2(0.0, 0.5), "card"],
			["viewed", rack + Vector2(0.0, 1.2), "rack"], ["viewed", card + Vector2(0.0, -1.2), "card"]]:
		_book(row[0])
		await _world._stand(row[1])
		if farm._umbra_target().get("umbra", "") != row[2]:
			return "At %s, %s: %s." % [row[0], row[1], farm._umbra_target()]
	for row: Array in [[card, "card", UmbraMeterUI], [rack, "rack", UmbraStripUI]]:
		await _world._stand(row[0])
		if farm.verb_target().get("umbra", "") != row[1]:
			return "The %s should take E: %s." % [row[1], farm.verb_target()]
		_root().push_input(_world._press(KEY_E))
		await _world._frames(4)
		var pages: Array[Node] = _world._tree().get_nodes_in_group(UmbraPage.GROUP)
		if pages.size() != 1 or not is_instance_of(pages[0], row[2]) or not RoverController.input_blocked:
			return "E at the %s should open its page: %s." % [row[1], pages]
		if UmbraStripUI.open_for(farm) or UmbraMeterUI.open_for(farm):
			return "An open page keeps another from opening."
		await _world._stand(row[0] + Vector2(10.0, 0.0))
		await _world._frames(3)
		if not _world._tree().get_nodes_in_group(UmbraPage.GROUP).is_empty() or RoverController.input_blocked:
			return "Walking away should close the page and give input back."
		await _world._stand(row[0])
		_root().push_input(PadTest.new()._pad(JOY_BUTTON_A))
		await _world._frames(3)
		if not is_instance_of(_world._tree().get_first_node_in_group(UmbraPage.GROUP), row[2]):
			return "Pad did not open the %s." % row[1]
		_root().push_input(_world._press(KEY_ESCAPE))
		await _world._frames(3)
		if RoverController.input_blocked or _world._tree().get_first_node_in_group(UmbraPage.GROUP) != null:
			return "Cancel did not give walking back."
	return ""


func test_the_card_and_the_rack_open_their_pages_and_walking_away_closes() -> String:
	var saved: Dictionary = _world._saved()
	var farm: Node = await _world._open_farm()
	var got: Variant = await _way_in(farm)
	for node: Node in _world._tree().get_nodes_in_group(UmbraPage.GROUP):
		node.free()
	_world._end_farm(farm)
	_world._put_back(saved)
	return got if got is String else "The way-in test stopped early."


func _now_page() -> String:
	for how: String in ["key", "mouse", "pad"]:
		_book("blinked")
		GameClock.elapsed_days = _middle(31)
		var rack: UmbraPage = await _open("strips")
		rack._buttons.now.pressed.emit()
		await _world._frames(5)
		var page := _world._tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraPage
		if page == null or not page._buttons.has("match") or not page._harmless().has_focus():
			return "The rack did not open NOW safely."
		var key: Button = page._buttons.now
		key.pressed.emit()
		if _host.umbra_state.now_pass != -1:
			return "An opening click counted."
		var target: Rect2 = key.get_global_rect()
		page._hold_until = 0
		page._buttons["match"].pressed.emit()
		await _world._frames(3)
		_show()
		await _world._frames(3)
		if key.get_global_rect() != target:
			return "The clock notes moved NOW from %s to %s." % [target, key.get_global_rect()]
		if not _host.umbra_state.matched or "+2.4" not in _words(page) or "−1.7" not in _words(page) or "+0.9" not in _words(page):
			return "The poncho notes are missing."
		for up: bool in [false, true]:
			page._hold_until = 0
			key.grab_focus()
			for i: int in 2:
				_press(how, key.get_global_rect().get_center())
			await _world._frames(4)
			if FarmCommands.guest and not up and not key.disabled:
				return "Armed up before the shared down arrived."
			_show()
			if _host.umbra_state.now[int(up)] == UmbraCase.EMPTY or not page._harmless().has_focus():
				return "Missed the %s press by %s." % [up, how]
			if key.get_global_rect() != target:
				return "The phone marks moved NOW."
			if not up:
				if _host.umbra_state.now[1] != UmbraCase.EMPTY:
					return "A double press made a pair."
				GameClock.elapsed_days += 20.0 / 720.0
		var reply: String = page._message.text
		_host.umbra_state = UmbraCase.with_press(_host.umbra_state, 31, 1, false, 2.35, "other")
		_host.umbra_state.out = 1
		_show()
		if "2.35" not in _words(page) or not page._message.text == reply or "+2.4" not in _words(page):
			return "Another phone changed our reply or hid the notes."
		for scale: float in [1.0, 1.15, 1.25]:
			_root().content_scale_factor = scale
			await _world._frames(4)
			var why: String = _fits(page)
			if why != "":
				return why
		GameClock.elapsed_days = _middle(35) + 0.2
		await _world._frames(3)
		if _host.umbra_state.now_pass != 31:
			return "Jumping the clock made a mark."
	return ""


func test_now_from_rack_on_both_sides() -> String:
	return await _both_ways("blinked", UmbraMeters.rack_at(), _now_page)


func _delayed_press() -> String:
	_book("blinked")
	var middle: float = _middle(31)
	GameClock.elapsed_days = middle - 10.0 / 720.0
	if not UmbraNowUI.open_for(_root(), UmbraSky.CAMP):
		return "No timing page."
	var page := _world._tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraNowUI
	page._hold_until = 0
	page._buttons.now.grab_focus()
	_press("pad", Vector2.ZERO)
	# The host will receive the request five seconds after the needle crossed.
	GameClock.elapsed_days = middle - 5.0 / 720.0
	await _world._frames(4)
	if absf(_host.umbra_state.now[0] + 10.0) > 0.00001 or not page._buttons.now.disabled:
		return "Receipt replaced the local stamp or armed a second press before sync."
	_show()
	if page._buttons.now.disabled or not page._up:
		return "The shared down never armed the same thumb."
	var before: Dictionary = GameState.umbra_state.duplicate(true)
	page._hold_until = 0
	page._buttons.now.pressed.emit()
	GameState.umbra_state = UmbraCase.clean()
	GameState.farm_loaded.emit()
	await _world._frames(5)
	if is_instance_valid(page) or GameState.umbra_state != UmbraCase.clean() or _host.umbra_state == before:
		return "The late rising reply reached the loaded farm, or never came."
	return ""


func test_local_button_at_a_delayed_host_and_load() -> String:
	return await _play(true, "blinked", UmbraMeters.rack_at(), _delayed_press)


## A friend drops the poncho at the rack: seen and heard on the camp's page only.
func _friends_poncho() -> String:
	for post: int in [UmbraSky.CAMP, UmbraSky.EAST]:
		_book("blinked")
		var page := UmbraNowUI.new()
		page._post = post
		_root().add_child(page)
		page._sounds._hush_s = 0.0
		var heard: Array[StringName] = []
		page._sounds.played.connect(func(sound: StringName) -> void: heard.append(sound))
		page._refresh()
		_host.umbra_state = _host.umbra_state.merged({"matched": true}, true)
		_show()
		page._refresh()
		page._sounds._process(0.01)
		var here: bool = post == UmbraSky.CAMP
		var now: Array = _host.umbra_state.now.duplicate()
		now[2 * post] = 5.0
		_host.umbra_state = _host.umbra_state.merged({"now": now}, true)
		_show()
		page._refresh()
		for i: int in 20:
			page._sounds._process(0.1)
		if StringName("now_%d" % post) not in heard:
			return "Post %d: a press made no click, heard %s" % [post, heard]
		if (page._drop > 0.0) != here or (&"poncho" in heard) != here:
			return "Post %d: drop %.2f, heard %s" % [post, page._drop, heard]
		var shown := ""
		for label: Label in page.find_children("*", "Label", true, false):
			if label.is_visible_in_tree():
				shown += label.text + "\n"
		for sound: StringName in [&"now_0", &"poncho"]:
			var words: String = DataManager.get_value(UmbraCase.TABLE, UmbraSounds.HEARD[sound])
			if (here or sound == &"now_0") and words.get_slice("{", 0).strip_edges() not in shown:
				return "Post %d: no words on screen for %s in %s" % [post, sound, shown]
		page.free()
	return ""


func test_a_friends_poncho_is_only_on_the_camp_page() -> String:
	return await _both_ways("blinked", UmbraMeters.rack_at(), _friends_poncho)
