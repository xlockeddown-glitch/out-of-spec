extends "res://tests/gem_screen_rig.gd"
## The page of a lab visit: a whole visit by keyboard, controller and mouse at both sizes, with
## nothing cut off, the partner's half, and the door that opens it. With a window it saves pictures.

const Rules: GDScript = preload("res://tests/test_lab_visits.gd")
const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(844, 390)]
const FRIEND: String = "friend"

## Lets go of the answer a slow host is holding back.
signal answer_comes

var _problems: Array[String] = []
var _page: LabVisitUI
var _shots: String = ""


## The real farm with an open visit to `place_id`, the local player at that door.
func _at(place_id: String, dim: Vector2i, body: Callable, n: int = 1) -> String:
	_problems.clear()
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var kept: Array = [root.size, root.content_scale_size, RoverController.input_blocked, CoopWalkers.in_area.duplicate(true), CoopWalkers.on_moon.duplicate(true),
		CoopSession.players.duplicate()]
	var who: String = GameState.local_player_id
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		root.size = dim
		root.content_scale_size = GameSettings.units_for(dim)
		Rules.pass_audit(GameState, 1)
		GameState.burrow_end_state = BurrowCase.clean()
		GameState.burrow_end_state.merge({ "stage": "met", "day": 1, "hatched": ["curlyhair"] }, true)
		GameState.lab_visits = LabVisits.begin(0)
		var blank: Array[String] = []
		blank.resize(LabVisits.UNITS)
		blank.fill("")
		GameState.lab_visits.n = n
		GameState.lab_visits.open = { "place": place_id, "n": n, "day": 0, "hold": { "left": "", "right": "" }, "marks": blank, "pair": "", "signed": [], "rev": 0 }
		if place_id == BurrowEnd.ID:
			Rules.at_door(GameState, who)
		else:
			var spot: Array = LabVisits.place(place_id).spot
			GameState.player_places[who] = [place_id, 0]
			GameState.shuttle_trips[who] = { "moon": place_id, "ends_at": GameClock.elapsed_days + 1.0 }
			CoopWalkers.on_moon[who] = { "moon": place_id, "pose": [spot[0], 0.0, spot[1] + 1.0, 0.0, 0.0] }
		await _wait(2)
		if not LabVisitUI.open_for(root, place_id):
			return "The page did not open."
		_page = root.get_tree().get_first_node_in_group(LabVisitUI.GROUP)
		await body.call(root)
		if is_instance_valid(_page):
			_page.free()
		await _wait(2)
		return "\n".join(_problems))
	root.size = kept[0]
	root.content_scale_size = kept[1]
	RoverController.input_blocked = kept[2]
	CoopWalkers.in_area.assign(kept[3])
	CoopWalkers.on_moon.assign(kept[4])
	CoopSession.players.assign(kept[5])
	return problem


## Nothing is cut off, every word can be read, every key can be hit, and one key has the focus.
func _check(when: String) -> void:
	await _wait(4)
	var root: Window = _page.get_tree().root
	var all := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	var sheet: Rect2 = _page._page.get_global_rect()
	if not all.grow(1.0).encloses(sheet):
		_problems.append("%s: the page is %s on a screen of %s." % [when, sheet, all.size])
	for node: Node in _page._page.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or not (control is Label or control is Button or control is RichTextLabel):
			continue
		var words: String = control.text
		if not sheet.grow(1.0).encloses(control.get_global_rect()):
			_problems.append("%s: cut off: %s" % [when, words.left(40)])
		if "{" in words or "%s" in words or "%d" in words:
			_problems.append("%s: not filled in: %s" % [when, words])
		var tall: float = control.get_theme_font_size(&"normal_font_size" if control is RichTextLabel else &"font_size") * PhoneZoom.pixels()
		if words != "" and tall < (PhoneZoom.WORDS - 0.5 if PhoneZoom.is_small() else 14.5):
			_problems.append("%s: %.1f pixels high: %s" % [when, tall, words.left(40)])
		if control is Button and minf(control.size.x, control.size.y) * PhoneZoom.pixels() < (47.5 if PhoneZoom.is_small() else 39.5):
			_problems.append("%s: a small key: %s" % [when, control.get_meta(PadPlace.KEY, "?")])
		if control is Label and control.clip_text and control.get_theme_font(&"font").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size(&"font_size")).x > control.size.x + 1.0:
			_problems.append("%s: shortened: %s" % [when, words])
	# No two keys lie over each other.
	var keys: Array[Button] = _page.stops()
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			if keys[i].get_global_rect().grow(-1.0).intersects(keys[j].get_global_rect()):
				_problems.append("%s: %s lies over %s." % [when, keys[i].get_meta(PadPlace.KEY), keys[j].get_meta(PadPlace.KEY)])
	var on: Control = root.gui_get_focus_owner()
	if on == null or not _page.is_ancestor_of(on) or (on is Button and on.disabled):
		_problems.append("%s: no key has the focus." % when)
	if DisplayServer.get_name() != "headless" and _shots != "":
		while _page.room.is_moving():
			await _wait(1)
		await _wait(6)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.look/lv_%s_%s.png" % [_shots, when])


func _hit(root: Window, key: String, device: String) -> void:
	var button: Button = _page._find_key(key)
	if button == null or button.disabled:
		_problems.append("There is no %s key to press on %s." % [key, _page.stage])
		return
	if device == "mouse":
		var at: Vector2 = root.get_final_transform() * button.get_global_rect().get_center()
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = at
			click.global_position = at
			root.push_input(click)
		await _wait(3)
	elif not await _press(root, button, device):
		_problems.append("The %s can't reach %s on %s." % [device, key, _page.stage])


## One visit, from the door to the goodbye.
func _whole(root: Window, device: String) -> void:
	await _check("1start")
	await _hit(root, "take_left", device)
	await _check("2half")
	await _hit(root, "take_other", device)
	await _check("3room")
	var marks: Array[String] = Rules.best(GameState)
	await _hit(root, "unit_0", device)
	for i: int in LabVisits.UNITS:
		if _problems.size() > 3:
			return
		if _page.stage != "unit" or _page.unit != i:
			_problems.append("After one comes the next: %s %d, not %d." % [_page.stage, _page.unit, i])
			return
		await _check("4unit%d" % i)
		await _hit(root, marks[i], device)
	await _check("5looked")
	await _hit(root, "compare", device)
	await _check("6compare")
	await _hit(root, "numbers", device)
	await _check("7numbers")
	var pair: String = Rules.best_pair(GameState)
	if pair == LabVisits.NONE:
		await _hit(root, "none", device)
	else:
		for i: int in LabVisits.pair_of(pair):
			await _hit(root, "number_%d" % i, device)
		await _check("7numbers_picked")
		await _hit(root, "same", device)
	await _check("8sign")
	var credits: int = GameState.credits
	await _hit(root, "sign", device)
	if GameState.credits != credits + 400 or _page.stage != "result":
		_problems.append("Everything found pays 400 CR: %d, on %s." % [GameState.credits - credits, _page.stage])
		return
	await _check("9score")
	for i: int in _page._answer.rows.size() + 1:
		await _hit(root, "after", device)
		await _check("9told%d" % i)
	await _hit(root, "done", device)
	await _wait(2)
	if is_instance_valid(_page) and not _page.is_queued_for_deletion():
		_problems.append("The last key closes it.")


func test_a_visit_to_burrow_end_by_keyboard() -> String:
	_shots = "burrow_1280"
	return await _at(BurrowEnd.ID, SIZES[0], _whole.bind("keyboard"))


func test_a_visit_to_burrow_end_by_touch_on_a_phone() -> String:
	_shots = "burrow_844"
	return await _at(BurrowEnd.ID, SIZES[1], _whole.bind("mouse"), 3)


func test_a_visit_to_phobos_by_controller() -> String:
	_shots = "phobos_1280"
	return await _at("phobos", SIZES[0], _whole.bind("controller"), 2)


func test_a_visit_to_phobos_by_controller_on_a_phone() -> String:
	_shots = "phobos_844"
	return await _at("phobos", SIZES[1], _whole.bind("controller"), 5)


## Every kind of mistake, on every instrument that can have it, fits on the page.
func test_every_mistake_fits() -> String:
	_shots = ""
	for place: Dictionary in LabVisits.places():
		for dim: Vector2i in SIZES:
			var wrong: String = await _at(place.id, dim, func(_root: Window) -> void:
				await _page._take("left")
				await _page._take("right")
				var rng := RandomNumberGenerator.new()
				rng.seed = 7
				for i: int in LabVisits.UNITS:
					for fault: String in LabVisits.FAULTS:
						if not LabVisits.fits(place.units[i], fault) or _problems.size() > 4:
							continue
						_page._made.units[i] = LabVisits._unit(place, i, fault, "C-8888", 128, rng, false, false)
						_page._open_unit(i)
						await _check("%s %s with %s" % [dim, place.units[i].name, fault])
						_page._answer = { "rows": [{ "unit": i, "verdict": "noticed", "fact": LabVisits.fact(_page._made.units[i], 128), "says": place.says[fault], "extra": "" }], "found": 1, "faults": 4 }
						_page.stage = "result"
						_page.row = 1
						_page.refresh(true)
						await _check("%s telling %s with %s" % [dim, place.units[i].name, fault])
						_page.stage = "room")
			if wrong != "":
				return wrong
	return ""


func test_a_partner_writes_the_other_half() -> String:
	for dim: Vector2i in SIZES:
		_shots = "partner_%d" % dim.x
		var wrong: String = await _at(BurrowEnd.ID, dim, func(root: Window) -> void:
			CoopSession.players.assign([GameState.local_player_id, FRIEND] as Array[String])
			Rules.at_door(GameState, FRIEND)
			CoopWalkers._heard_at[FRIEND] = Time.get_ticks_msec() + 600000  # Their machine keeps talking.
			if not GameState.lab_visit_step("take", 1, 0, "right", FRIEND).ok:
				_problems.append("The friend takes the right half.")
			await _check("1start")
			if _page._find_key("take_right") == null or not _page._find_key("take_right").disabled:
				_problems.append("The right clipboard is gone.")
			await _hit(root, "take_left", "keyboard")
			var marks: Array[String] = Rules.best(GameState)
			GameState.lab_visit_step("mark", 1, 4, marks[4], FRIEND)
			await _check("2room")
			if _page._find_key("unit_4") != null or _page._find_key("take_other") != null or _page._message.text != LabVisitUI.ui("partner").format({ "n": 1 }):
				_problems.append("Only the own half, and how far the friend is: %s" % _page._message.text)
			for i: int in LabVisits.UNITS:
				GameState.lab_visit_step("mark", 1, i, marks[i], FRIEND if i >= 4 else GameState.local_player_id)
			await _wait()
			await _hit(root, "compare", "keyboard")
			GameState.lab_visit_step("pair", 1, 0, LabVisits.NONE, FRIEND)
			GameState.lab_visit_step("sign", 1, GameState.lab_visits.open.rev, "", FRIEND)
			await _check("3friend_signed")
			if _page._message.text != LabVisitUI.ui("partner_signed"):
				_problems.append("It should say that the friend signed: %s" % _page._message.text)
			# The friend changes one thing: both names go, and the page shows the new mark.
			GameState.lab_visit_step("mark", 1, 1, "use" if marks[1] != "use" else "book", FRIEND)
			await _hit(root, "sign", "keyboard")
			await _check("4signed")
			if GameState.lab_visits.open.is_empty():
				_problems.append("One name is not enough.")
				return
			# The friend's connection is gone: the page notices by itself.
			CoopSession.players.erase(FRIEND)
			CoopWalkers._heard_at.erase(FRIEND)
			_page._ask_again()
			await _wait()
			if _page.stage != "result" or GameState.lab_visits.last.is_empty():
				_problems.append("Nobody is left to wait for: %s" % GameState.lab_visits))
		if wrong != "":
			return wrong
	return ""


func test_closing_puts_the_clipboard_down_and_keeps_the_marks() -> String:
	_shots = ""
	return await _at(BurrowEnd.ID, SIZES[0], func(root: Window) -> void:
		await _hit(root, "take_left", "keyboard")
		await _hit(root, "unit_0", "keyboard")
		await _hit(root, "book", "keyboard")
		_send(root, KEY_ESCAPE, JOY_BUTTON_B, "controller")
		await _wait()
		if not is_instance_valid(_page) or _page.stage != "room":
			_problems.append("The first step back is to the room.")
			return
		_send(root, KEY_ESCAPE, JOY_BUTTON_B, "keyboard")
		await _wait()
		if is_instance_valid(_page):
			_problems.append("The second one closes the page.")
		var open: Dictionary = GameState.lab_visits.open
		if open.hold.left != "" or open.marks[0] != "book":
			_problems.append("The clipboard is down and the mark stays: %s" % open)
		if RoverController.input_blocked:
			_problems.append("The player can walk again.")
		if not LabVisitUI.open_for(root, BurrowEnd.ID) or LabVisitUI.open_for(root, "phobos") and root.get_tree().get_nodes_in_group(LabVisitUI.GROUP).size() > 1:
			_problems.append("It opens again, once.")
		_page = root.get_tree().get_first_node_in_group(LabVisitUI.GROUP))


## This page is a guest's. The host does `slow` at once, but its answer waits for answer_comes.
func _as_guest(slow: String, sent: Array) -> void:
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		sent.append([action, args])
		if action != &"lab_visit_step":
			return ""
		var answer: Dictionary = _on_the_host(args, GameState.local_player_id)
		if args[0] == slow:
			await answer_comes
		return answer


## The host's own book only changes on the host.
func _on_the_host(args: Array, who: String) -> Dictionary:
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	var answer: Dictionary = GameState.lab_visit_step(args[0], args[1], args[2], args[3], who)
	FarmCommands.guest = held
	return answer


func _as_host() -> void:
	FarmCommands.remote = Callable()
	FarmCommands.guest = false


## A guest who closes the page before the host's answer is there doesn't keep the clipboard.
func test_a_guest_who_closes_while_the_answer_is_on_its_way_keeps_no_clipboard() -> String:
	_shots = ""
	var was_remote: Callable = FarmCommands.remote
	var wrong: String = await _at(BurrowEnd.ID, SIZES[0], func(root: Window) -> void:
		var sent: Array = []
		_as_guest("take", sent)
		await _hit(root, "take_left", "keyboard")
		if GameState.lab_visits.open.hold.left != GameState.local_player_id or not _page._busy:
			_problems.append("Setup: the host gave the clipboard, and the answer is on its way.")
		if FarmCommands.local_refusal(&"lab_visit_step", ["take", 1, 0, "right"]) != FarmCommands.WAITING_TEXT:
			_problems.append("Anything but leaving waits for the answer.")
		_send(root, KEY_ESCAPE, JOY_BUTTON_B, "keyboard")
		await _wait()
		if is_instance_valid(_page):
			_problems.append("The page closes.")
		if sent.filter(func(row: Array) -> bool: return row[1][0] == "leave").size() != 1 or GameState.lab_visits.open.hold.left != "":
			_problems.append("The host hears that the guest left: %s, %s" % [sent, GameState.lab_visits.open.hold])
		answer_comes.emit()
		await _wait()
		if GameState.lab_visits.open.hold.left != "" or FarmCommands._waiting:
			_problems.append("The late answer changes nothing.")
		_as_host())
	FarmCommands.remote = was_remote
	FarmCommands.guest = false
	return wrong


## A list that changes after this player signed needs their name again, and the page says so: also
## when the change comes before the answer to the signing.
func test_a_changed_list_asks_for_the_name_again() -> String:
	var was_remote: Callable = FarmCommands.remote
	for dim: Vector2i in SIZES:
		for slow: bool in [false, true]:
			_shots = "" if slow else "changed_%d" % dim.x
			var wrong: String = await _at(BurrowEnd.ID, dim, func(root: Window) -> void:
				CoopSession.players.assign([GameState.local_player_id, FRIEND] as Array[String])
				Rules.at_door(GameState, FRIEND)
				CoopWalkers._heard_at[FRIEND] = Time.get_ticks_msec() + 600000
				GameState.lab_visit_step("take", 1, 0, "right", FRIEND)
				await _hit(root, "take_left", "keyboard")
				var marks: Array[String] = Rules.best(GameState)
				for i: int in LabVisits.UNITS:
					GameState.lab_visit_step("mark", 1, i, marks[i], FRIEND if i >= 4 else GameState.local_player_id)
				GameState.lab_visit_step("pair", 1, 0, LabVisits.NONE, FRIEND)
				await _wait()
				await _hit(root, "compare", "keyboard")
				if slow:
					_as_guest("sign", [])
				await _hit(root, "sign", "keyboard")
				if not slow and (_page._message.text != PlayerText.glue(LabVisits.line("signed_wait")) or not _page._find_key("sign").disabled):
					_problems.append("Signed: %s" % _page._message.text)
				_on_the_host(["mark", 1, 5, "use" if marks[5] != "use" else "book"], FRIEND)
				if slow:
					answer_comes.emit()
				await _check("1again")
				var again: String = LabVisitUI.ui("sign_again")
				if _page._message.text != again or _page._find_key("sign").disabled:
					_problems.append("The name is gone, so the page says to sign again: %s" % _page._message.text)
				# The partner's name under the new list doesn't hide it, and neither does a look at one thing.
				_on_the_host(["sign", 1, GameState.lab_visits.open.rev, ""], FRIEND)
				await _wait()
				await _hit(root, "unit_0", "keyboard")
				_page._step_back()
				await _wait()
				if _page._message.text != again:
					_problems.append("It still says so: %s" % _page._message.text)
				if slow:
					_as_host()
				await _hit(root, "sign", "keyboard")
				if _page.stage != "result":
					_problems.append("Both names are on the same list now: %s" % [GameState.lab_visits.open])
				CoopWalkers._heard_at.erase(FRIEND))
			FarmCommands.remote = was_remote
			FarmCommands.guest = false
			if wrong != "":
				return "%s, slow %s: %s" % [dim, slow, wrong]
	return ""


## A visit that runs past midnight keeps its own day, and no words on the page call that day today.
func test_a_visit_over_midnight_shows_the_day_of_the_visit() -> String:
	for dim: Vector2i in SIZES:
		_shots = "midnight_%d" % dim.x
		var days: float = GameClock.elapsed_days
		var wrong: String = await _at(BurrowEnd.ID, dim, func(root: Window) -> void:
			await _hit(root, "take_left", "keyboard")
			var day: int = GameState.lab_visits.open.day
			GameClock.elapsed_days += 1.0
			GameState.lab_visits_changed.emit()
			await _hit(root, "unit_0", "keyboard")
			await _check("1unit")
			if day != GameClock.get_day_index() - 1 or _page._today.text != "This visit is for Day %s" % SP811.integer(day):
				_problems.append("Visit of day %d, today is %d: %s" % [day, GameClock.get_day_index(), _page._today.text]))
		GameClock.elapsed_days = days
		if wrong != "":
			return wrong
	return ""


func test_nobody_asked_so_nothing_opens() -> String:
	var held: Dictionary = GameState.lab_visits
	GameState.lab_visits = {}
	var opened: bool = LabVisitUI.open_for((Engine.get_main_loop() as SceneTree).root, "phobos")
	GameState.lab_visits = held
	return "There is nothing to read there." if opened else ""
