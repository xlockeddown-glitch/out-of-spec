extends RefCounted
## Old cards, new controls. Use the real farm loader and the same arguments guests send.

const Air := preload("res://tests/test_groundfall.gd")
const Ring := preload("res://tests/test_ring_case.gd")
const World := preload("res://tests/test_claim_world.gd")
const Size := preload("res://tests/test_text_size.gd")
const HATCH: Array[Array] = [["meet"], ["shelter"], ["zero"], ["span"], ["fit", "gain", 0], ["here"], ["card"], ["why", "pressure", 0], ["sign"]]
const GUEST: String = "player_2"


func test_old_air_cards_finish_from_every_step() -> String:
	var air := Air.new()
	return air._first._with_farm(func(farm: Node, walkers: Node) -> String:
		for at: int in HATCH.size() + 1:
			air._called(farm, walkers)
			for i: int in HATCH.size() + 1:
				if i == at:
					var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
					farm.groundfall_state = {}
					if farm.farm_from_dict(saved) != "" or farm.groundfall_state != saved.groundfall_state:
						return "Lost the old Air Card at step %d." % i
					air._at_hatch(walkers, Air.HOST)
				if i < HATCH.size():
					var job: Array = HATCH[i]
					var reply: Dictionary = farm.groundfall_step(job[0]) if job.size() == 1 else farm.callv("groundfall_answer", job)
					if not reply.ok:
						return "From %d, stuck on %s." % [at, job]
			if farm.groundfall_stage != "landed" or farm.groundfall_state.air != 3990:
				return "Missing signed result."
		return ""
	)


func test_old_ring_cards_keep_scrub_and_finish_from_every_step() -> String:
	var ring := Ring.new()
	return ring._first._with_farm(func(farm: Node, walkers: Node) -> String:
		for at: int in Ring.PLAY.size() + 1:
			var stage: String = "called" if at == 0 else Ring.PLAY[at - 1][1]
			var why: String = ring._called(farm, walkers, stage)
			if why != "":
				return why
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			if at >= 5:
				saved.groundfall_state.ring.doubt = 6  # An old choice the new card would never write.
			farm.groundfall_state = {}
			why = farm.farm_from_dict(saved)
			if why != "" or farm.ring_stage != stage or farm.groundfall_state != saved.groundfall_state:
				return "Lost %s on load. %s" % [stage, why]
			if stage == "days_given" and RingUI.page_of(farm.ring_stage) != "scrub":
				return "Old card should reopen on scrub."
			walkers.stand(Ring.HOST, Vector3(RingCase.RADIO_AT.x, 0, RingCase.RADIO_AT.y))
			for i: int in range(at, Ring.PLAY.size()):
				if not ring._do(farm, Ring.PLAY[i][0]).ok:
					return "From %s, stuck on %s." % [stage, Ring.PLAY[i][0]]
			var result: Dictionary = RingCase.state_of(farm)
			if farm.ring_stage != "told" or result.days != 35 or result.doubt != (6 if at >= 5 else 4) or result.scrub != 180 or result.places != 170:
				return "Wrong result from %s: %s" % [stage, result]
		return ""
	)


func test_wide_tilt_but_not_any_line() -> String:
	var ring := Ring.new()
	return ring._first._with_farm(func(farm: Node, walkers: Node) -> String:
		for tilt: int in [10, 60, 80, 90, 100, 110, 120, 150, 200]:
			var why: String = ring._called(farm, walkers, "wall_wrong")
			if why != "":
				return why
			var reply: Dictionary = farm.ring_answer("days", "", tilt)
			if reply.ok != (tilt >= 80 and tilt <= 120) or reply.get("sound") != ("good" if reply.ok else "bad"):
				return "Unexpected tilt %d: %s" % [tilt, reply]
			if reply.ok and (farm.groundfall_state.ring.days != 35 or farm.groundfall_state.ring.doubt != 4):
				return "Every close line gets the same forecast."
		return ""
	)


func test_guest_picks_pay_once_and_bad_arguments_are_free() -> String:
	var air := Air.new()
	var ring := Ring.new()
	return air._first._with_farm(func(farm: Node, walkers: Node) -> String:
		CoopSession.players.assign([Air.HOST, GUEST])
		air._called(farm, walkers)
		air._at_hatch(walkers, GUEST)
		var why: String = air._reads(farm, ["meet", "shelter", "zero", "span", "here", "card"])
		for question: String in ["fit", "why", "sort", "days", "scrub", "places"]:
			if why != "":
				return why
			var wrong: Array = []
			var bad: Array = []
			var action: StringName = &"groundfall_answer"
			if question in RingCase.ASKED_AT:
				action = &"ring_answer"
				why = ring._called(farm, walkers, RingCase.ASKED_AT[question])
				if why != "":
					return why
				walkers.stand(GUEST, Vector3(RingCase.RADIO_AT.x, 0, RingCase.RADIO_AT.y))
			match question:
				"fit":
					wrong = [["offset", 0, "fit_offset"]]
					bad = [["gain", 3990], ["other", 0], ["gain", -1]]
				"why":
					if not farm.groundfall_answer("fit", "gain").ok:
						return "Couldn't reach the pressure bars."
					wrong = [["battery", 0, "why_battery"], ["ground", 0, "why_ground"]]
					bad = [["pressure", 1], ["gain", 0]]
				"sort":
					wrong = [["room_room", 0, "sort_room_room"], ["unit_unit", 0, "sort_unit_unit"], ["unit_room", 0, "sort_unit_room"]]
					bad = [["room_unit", 1, 0], ["room_unit", 0, 1], ["", 0, 0]]
				"days":
					wrong = [["", 10, "slope_low"], ["", 200, "slope_high"]]
					bad = [["", 0, 0], ["", 210, 0], ["", 99, 0], ["", 100, 4], ["x", 100, 0]]
				"scrub":
					wrong = [["in", 0, "scrub_in"], ["out", 0, "scrub_out"]]
					bad = [["caught", 180, 0], ["", 180, 0], ["x", 0, 0]]
				"places":
					wrong = [["", 160, "places_few"], ["", 180, "places_middle"], ["", 190, "places_best"], ["", 240, "places_most"]]
					bad = [["", 171, 0], ["", -10, 0], ["", 250, 0], ["x", 170, 0]]
			var radio: bool = action == &"ring_answer"
			var state: Dictionary = RingCase.state_of(farm) if radio else farm.groundfall_state
			var held: Dictionary = state.duplicate(true)
			var before: float = GameClock.elapsed_days
			for args: Array in bad:
				var refused: Dictionary = air._first._commands.execute(GUEST, action, [question] + args + [state.step])
				if refused.ok or refused.has("sound") or state != held or GameClock.elapsed_days != before:
					return "Bad %s reached the card: %s" % [question, args]
			for row: Array in wrong:
				before = GameClock.elapsed_days
				var args: Array = [question, row[0], row[1]] + ([0] if radio else []) + [state.step]
				var hint: String = RingCase.line(row[2]) if radio else GroundfallCase.line(row[2])
				var fill: String = {"sort_room_room": "1800", "sort_unit_unit": "1300", "places_few": "10"}.get(row[2], "")
				var first: Dictionary = air._first._commands.execute(GUEST, action, args)
				var again: Dictionary = air._first._commands.execute(GUEST, action, args)
				if first.get("sound") != "bad" or first.line != hint.replace("%s", fill) or again.ok or again.has("sound"):
					return "Wrong hint or replay for %s: %s, %s" % [row, first, again]
				if absf((GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY - 1.0) > 0.0001:
					return "Expected one hour for %s and its replay." % [row]
		return ""
	)


func test_all_pages_fit_and_finish_by_keyboard_or_pad() -> String:
	var world := World.new()
	var saved: Dictionary = world._saved()
	var root: Window = world._tree().root
	var scale: float = root.content_scale_factor
	var why: String = ""
	var ends: Dictionary = {}
	for size: float in [1.0, 1.25]:
		root.content_scale_factor = size
		for how: String in ["key", "pad", "mouse"]:
			if why == "":
				why = await _play(world, how)
				if why != "":
					why = "Scale %s, %s: %s" % [size, how, why]
				ends[how] = _end
			_close_all(world)
		if why == "" and (ends["pad"] != ends["key"] or ends["mouse"] != ends["key"]):  # Same card, same sums.
			why = "Scale %s: the mouse or pad ended somewhere else than the keys: %s." % [size, ends]
	root.content_scale_factor = scale
	world._put_back(saved)
	return why


func _close_all(world: World) -> void:
	for group: StringName in [GroundfallUI.GROUP, RingUI.GROUP]:
		for view: Node in world._tree().get_nodes_in_group(group):
			view.free()


## A real left click in the middle of the button, through the window.
func _click(root: Window, target: Button) -> void:
	var spot: Vector2 = target.get_global_rect().get_center()
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = spot
		click.global_position = spot
		root.push_input(click, true)


func _key(root: Window, pad: bool, code: Key, button: JoyButton) -> void:
	for down: bool in [true, false]:
		if pad:
			var press := InputEventJoypadButton.new()
			press.button_index = button
			press.pressed = down
			root.push_input(press)
		else:
			var key := InputEventKey.new()
			key.keycode = code
			key.pressed = down
			root.push_input(key)


## What both cards hold at the end, to compare how they were played.
var _end: Array = []  # The cards as they ended, not the clock: it ticks in real time.


## Plays both cards to the end. `how` is "key", "pad" or "mouse". With `phone`, the field phone
## sits on the farm underneath, as it does in the game.
func _play(world: World, how: String, phone: bool = false) -> String:
	var root: Window = world._tree().root
	var pad: bool = how == "pad"
	GameState.local_player_id = Air.HOST
	FarmCommands.guest = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameState.groundfall_state = {}
	for quest: String in [RingCase.QUEST, RingCase.STAY_QUEST, VoteCase.QUEST]:
		GameState.quest_state.erase(quest)
	GameState.quest_state[Air.QUEST] = Air.new()._entry([], -1)
	var layer := CanvasLayer.new()
	var hud: Control = null
	if phone:
		root.add_child(layer)
		hud = Size.HudScene.instantiate()
		layer.add_child(hud)
	var why: String = await _play_cards(world, root, how, pad, hud)
	layer.free()
	_end = [GameState.groundfall_state.duplicate(true)]
	return why


func _play_cards(world: World, root: Window, how: String, pad: bool, hud: Control) -> String:
	for radio: bool in [false, true]:
		await world._stand(RingCase.RADIO_AT if radio else GroundfallCase.HATCH_AT)
		var screen: CanvasLayer = RingUI.new() if radio else GroundfallUI.new()
		root.add_child(screen)
		var jobs: Array = ["meet", "shelter", "zero", "span", "gain", "here", "card", "pressure", "sign"]
		if radio:
			jobs = ["answer", "swap", "rooms_room", "units_unit", "sort", "span", "days", "caught", "places", "tell"]
		var last: String = "opening"
		for job: String in jobs + ["end"]:
			await world._frames(3)
			if not is_instance_valid(screen):
				return "The card closed after %s (%s, %s)." % [last, GroundfallUI.reach_problem(1.0), RingUI.reach_problem(1.0)]
			last = job
			var outside: String = Size.new()._outside(screen)
			if outside != "":
				return "Before %s: %s" % [job, outside]
			if hud != null:
				outside = _phone_problem(screen, hud)
				if outside != "":
					return "Before %s: %s" % [job, outside]
			if job == "end":
				break
			var target: Button = screen.button_for(job)
			if target == null or root.gui_get_focus_owner() == null:
				return "No target or focus for %s." % job
			if how == "mouse":
				if job in ["days", "places"]:
					for i: int in (4 if job == "days" else 7):
						var nudge: Button = screen.button_for("slope_10" if job == "days" else "places_-10")
						if nudge == null:
							return "No nudge button for %s." % job
						await _wheel_to(world, root, screen, nudge)
						_click(root, nudge)
				await _wheel_to(world, root, screen, target)
				if hud != null and not _in_view(screen, target):
					return "The wheel did not bring %s into view." % job
				_click(root, target)
				if not target.is_visible_in_tree() and root.gui_get_focus_owner() != screen._title:
					return "Unsafe landing after %s." % job
				continue
			if job in ["days", "places"]:
				for i: int in (4 if job == "days" else 7):
					_key(root, pad, KEY_RIGHT if job == "days" else KEY_LEFT, JOY_BUTTON_DPAD_RIGHT if job == "days" else JOY_BUTTON_DPAD_LEFT)
			for i: int in 10:
				if target.has_focus():
					break
				_key(root, pad, KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
			if not target.has_focus():
				return "Could not reach %s." % job
			GameState.groundfall_changed.emit()
			await world._frames(8)
			if hud != null and not _in_view(screen, target):
				return "The focused %s is scrolled out of sight: %s in %s." % [job, target.get_global_rect(), screen.get("_scroll").get_global_rect()]
			if not target.has_focus() or (target.get_theme_stylebox(&"focus") as StyleBoxFlat).shadow_size != 0:
				return "Refresh moved focus or a shadow covers %s." % job
			_key(root, pad, KEY_ENTER, JOY_BUTTON_A)
			if not target.is_visible_in_tree() and root.gui_get_focus_owner() != screen._title:
				return "Unsafe landing after %s." % job
		if how == "mouse":
			_click(root, screen._close)
		else:
			_key(root, pad, KEY_ESCAPE, JOY_BUTTON_B)
		await world._frames()
		if is_instance_valid(screen):
			return "Could not close the card."
	return "" if GameState.ring_stage == "told" and GameState.groundfall_stage == "landed" else "Never finished."


## The phone lies under the card's own dark cover, so it can't show through or take a click.
func _phone_problem(screen: CanvasLayer, hud: Control) -> String:
	var shade: Control = screen.get_child(0)
	if screen.layer <= (hud.get_parent() as CanvasLayer).layer or shade.mouse_filter != Control.MOUSE_FILTER_STOP:
		return "The card is not over the phone."
	if not shade.get_global_rect().encloses(hud.get_global_rect()) or not hud.get_viewport_rect().grow(1.0).encloses(hud.get_global_rect()):
		return "The phone %s is not under the cover %s." % [hud.get_global_rect(), shade.get_global_rect()]
	var panel: Control = screen.get("_panel")
	var window: ScrollContainer = screen.get("_scroll") as ScrollContainer  # Only the body scrolls.
	if window == null or window.get_parent() == null or window.get_parent().get_parent() != panel or window.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED or not window.follow_focus:
		return "The body is not a scroll between the title and the footer."
	var view: Rect2 = hud.get_viewport_rect().grow(1.0)
	var parts: Dictionary = { "card": panel, "title": screen.get("_title"), "reply": screen.get("_message"), "Close": screen.get("_close"), "body": window }
	for part: String in parts:
		var control: Control = parts[part]
		if not control.is_visible_in_tree() or not view.encloses(control.get_global_rect()):
			return "The %s %s is not inside the window %s." % [part, control.get_global_rect(), view.size]
	if window.get_global_rect().position.y < panel.get_global_rect().position.y or window.get_global_rect().end.y > screen.get("_close").get_global_rect().end.y:
		return "The body is not between the title and the footer."
	return _sideways(window, window.get_child(0))


## "" or the first control in the body that runs past the body's sides.
func _sideways(window: ScrollContainer, node: Node) -> String:
	var box: Rect2 = window.get_global_rect().grow(1.0)
	for child: Node in node.get_children():
		if child is Control and (child as Control).is_visible_in_tree() and (child.get_global_rect().position.x < box.position.x or child.get_global_rect().end.x > box.end.x):
			return "%s '%s' %s is clipped sideways by the body %s." % [child.get_class(), str(child.get("text")).left(24), child.get_global_rect(), box]
		var inner: String = _sideways(window, child)
		if inner != "":
			return inner
	return ""


## The middle of the control, where a click lands, is inside what the body shows, or the control is not in the body.
func _in_view(screen: CanvasLayer, target: Control) -> bool:
	var window: ScrollContainer = screen.get("_scroll") as ScrollContainer
	return not window.is_ancestor_of(target) or window.get_global_rect().has_point(target.get_global_rect().get_center())


## Turns the mouse wheel over the body until `target` shows.
func _wheel_to(world: World, root: Window, screen: CanvasLayer, target: Control) -> void:
	var window: ScrollContainer = screen.get("_scroll") as ScrollContainer
	for i: int in 60:
		if _in_view(screen, target):
			await world._frames(3)  # The scroll glides; the click goes where the button comes to rest.
			if _in_view(screen, target):
				return
		var at: Vector2 = window.get_global_rect().get_center()
		var up: bool = target.get_global_rect().get_center().y < window.get_global_rect().position.y
		for down: bool in [true, false]:  # A real wheel turn is a press and a release.
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = down
			wheel.position = at
			wheel.global_position = at
			root.push_input(wheel, true)
		await world._frames(1)


func test_paid_hint_survives_close_but_not_a_load_or_late_reply() -> String:
	var world := World.new()
	var saved: Dictionary = world._saved()
	GameState.local_player_id = Air.HOST
	FarmCommands.guest = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameState.groundfall_state = { "step": 4, "reads": ["shelter", "zero", "span"], "air": 0, "why": false, "day": -1 }
	await world._stand(GroundfallCase.HATCH_AT)
	var card := GroundfallUI.new()
	world._tree().root.add_child(card)
	card.button_for("offset").pressed.emit()
	var hour: float = GameClock.elapsed_days
	var hint: String = card._message.text
	card.free()
	card = GroundfallUI.new()
	world._tree().root.add_child(card)
	var why: String = ""
	if card._message.text != hint or hint != PlayerText.glue(GroundfallCase.line("fit_offset")):
		why = "Reopening lost the paid hint."
	card.button_for("offset").pressed.emit()
	if GameClock.elapsed_days != hour:
		why = "Reopening charged the same pick again."
	card._ask(func() -> Dictionary:
		GameState.farm_loaded.emit()
		return { "sound": "bad", "line": "Old reply", "step": 5 }, "old")
	if not card._closing or not card._wrong.is_empty() or card._message.text == "Old reply":
		why = "A load should dismiss the card and forget the old farm."
	await world._frames()
	world._put_back(saved)
	return why


## The largest text on a 1280 by 720 window, with the phone on the farm underneath. The keys play it,
## then the mouse, which turns the wheel to reach buttons and closes with Close.
func test_largest_text_fits_every_page_with_the_phone_open() -> String:
	var world := World.new()
	var saved: Dictionary = world._saved()
	var root: Window = world._tree().root
	var size_before: Vector2i = root.size
	var scale_before: float = root.content_scale_factor
	var path_before: String = GameSettings.path
	GameSettings.path = Size.TEMP
	DirAccess.remove_absolute(Size.TEMP)
	GameSettings.reset()
	root.size = Vector2i(1280, 720)
	GameSettings.set_text_size(1.25)
	var why: String = ""
	if not is_equal_approx(root.content_scale_factor, 1.25):
		why = "The window did not grow its text."
	# A test window may refuse to be 1280 wide. Scale up so the screen holds what 1280x720 holds at 1.25.
	var text_scale: float = root.content_scale_factor
	root.content_scale_factor = root.get_visible_rect().size.x * text_scale / 1024.0
	var view: Vector2 = root.get_visible_rect().size
	if why == "" and not (absf(view.x - 1024.0) < 1.0 and absf(view.y - 576.0) < 1.0):
		why = "The screen is %s, not 1024x576." % view
	var ends: Dictionary = {}
	for how: String in ["key", "mouse"]:
		if why == "":
			why = await _play(world, how, true)
			if why != "":
				why = "%s: %s" % [how, why]
			ends[how] = _end
		_close_all(world)
	if why == "" and ends["mouse"] != ends["key"]:
		why = "The mouse ended somewhere else than the keys: %s." % [ends]
	root.content_scale_factor = scale_before
	root.size = size_before
	GameSettings.path = path_before
	GameSettings.reset()
	DirAccess.remove_absolute(Size.TEMP)
	world._put_back(saved)
	return why


## A guest's host never answers: what the page says, keeps and sends again.
func test_a_lost_reply_unlocks_keeps_the_work_and_charges_once() -> String:
	var world := World.new()
	var saved: Dictionary = world._saved()
	var why: String = await _lost_air(world)
	if why == "":
		why = await _lost_ring(world)
	_close_all(world)
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	await world._frames(3)  # The walkers forget a farm we left as a guest; let them, before the put-back.
	world._put_back(saved)
	return why


## "lost": the press never reaches the host. "done": it does, and only the reply is lost.
## Anything else: the host answers.
## "late": the host acts and the reply is lost, and this player's card has not heard yet.
## "stale": a press from that old card reaches the host, which keeps its own card.
var _host_card: Dictionary = {}


func _host_says(mode: Array, sent: Array) -> void:
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		sent.append(args.duplicate())
		if mode[0] == "lost":
			return null
		if mode[0] == "late" or mode[0] == "stale":
			var here: Dictionary = GameState.groundfall_state.duplicate(true)
			if mode[0] == "stale":
				GameState.groundfall_state = _host_card.duplicate(true)
			FarmCommands.guest = false
			var answered: Variant = FarmCommands.execute(Air.HOST, action, args)
			FarmCommands.guest = true
			_host_card = GameState.groundfall_state.duplicate(true)
			GameState.groundfall_state = here
			return null if mode[0] == "late" else answered
		FarmCommands.guest = false  # The host's own farm does the work.
		var reply: Variant = FarmCommands.execute(Air.HOST, action, args)
		FarmCommands.guest = true
		return null if mode[0] == "done" else reply


func _hours_since(before: float) -> float:
	return (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY


func _said_lost(text: String) -> bool:
	return text.contains("No reply") and text.contains("may have been spent") and text != FarmCommands.WAITING_TEXT


func _lost_air(world: World) -> String:
	GameState.local_player_id = Air.HOST
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameState.groundfall_state = { "step": 4, "reads": ["shelter", "zero", "span"], "air": 0, "why": false, "day": -1 }
	await world._stand(GroundfallCase.HATCH_AT)
	var mode: Array = ["lost"]
	var sent: Array = []
	_host_says(mode, sent)
	var card := GroundfallUI.new()
	world._tree().root.add_child(card)
	var held: Dictionary = GameState.groundfall_state.duplicate(true)
	var hour: float = GameClock.elapsed_days
	card.button_for("offset").pressed.emit()
	await world._frames(2)
	if sent.size() != 1 or card._busy or card.button_for("offset") == null or card.button_for("gain") == null:
		return "Air: a lost reply must unlock the card."
	if not _said_lost(card._message.text):
		return "Air: say plainly it may have been spent: %s" % card._message.text
	if GameState.groundfall_state != held or GameClock.elapsed_days != hour or not card._wrong.is_empty():
		return "Air: a try that never arrived changed the card or the clock."
	mode[0] = "real"
	card.button_for("offset").pressed.emit()
	await world._frames(2)
	if sent.size() != 2 or absf(_hours_since(hour) - 1.0) > 0.0001 or card._message.text != PlayerText.glue(GroundfallCase.line("fit_offset")):
		return "Air: the retry should cost one hour and give the hint: %s." % card._message.text
	card.button_for("offset").pressed.emit()
	await world._frames(2)
	if sent.size() != 2 or absf(_hours_since(hour) - 1.0) > 0.0001:
		return "Air: the paid hint was charged again."
	# The host did it and only the reply was lost: the card moves on once and a late press changes nothing.
	GameState.groundfall_state = held.duplicate(true)
	GroundfallUI._wrong.clear()
	hour = GameClock.elapsed_days
	mode[0] = "done"
	sent.clear()
	card.button_for("gain").pressed.emit()
	await world._frames(2)
	var done: Dictionary = GameState.groundfall_state.duplicate(true)
	if sent.size() != 1 or done.air <= 0 or card._busy or not _said_lost(card._message.text):
		return "Air: a lost reply after the host acted should say so and show the new card: %s." % card._message.text
	var credits: int = GameState.credits
	mode[0] = "real"
	var again: Button = card.button_for("gain")  # The new card has no such button to press.
	if again != null:
		again.pressed.emit()
		await world._frames(2)
		if sent.size() != 1:
			return "Air: the card sent a second message for the same pick."
	card._answer("fit", "gain")  # Even if one went out, the host keeps its card and takes nothing.
	await world._frames(2)
	if GameState.groundfall_state != done or GameClock.elapsed_days != hour or GameState.credits != credits:
		return "Air: pressing again after a lost reply paid or rewarded twice."
	# The host did it, the reply is lost, and the card has not heard: a press from it is refused.
	GameState.groundfall_state = held.duplicate(true)
	GameState.groundfall_changed.emit()
	GroundfallUI._wrong.clear()
	hour = GameClock.elapsed_days
	mode[0] = "late"
	sent.clear()
	card.button_for("gain").pressed.emit()
	await world._frames(2)
	var host_done: Dictionary = _host_card.duplicate(true)
	if sent.size() != 1 or host_done.get("air", 0) <= 0 or GameState.groundfall_state != held or card._busy or not _said_lost(card._message.text):
		return "Air: a lost reply before the news arrived should unlock the card and say so: %s." % card._message.text
	credits = GameState.credits
	hour = GameClock.elapsed_days
	mode[0] = "stale"
	card.button_for("gain").pressed.emit()
	await world._frames(2)
	if sent.size() != 2 or _host_card != host_done or GameClock.elapsed_days != hour or GameState.credits != credits:
		return "Air: an old press after the host acted paid or rewarded twice."
	card.free()
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	return ""


func _lost_ring(world: World) -> String:
	GameState.local_player_id = Air.HOST
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameState.groundfall_state = Ring.LANDED.duplicate(true)
	RingUI._wrong.clear()
	await world._stand(RingCase.RADIO_AT)
	GameState.quest_state[RingCase.QUEST] = Ring.new()._entry([], -1)
	await world._stand(RingCase.RADIO_AT)
	for play: Array in Ring.PLAY.slice(0, 4):
		var job: Array = play[0]
		var action: StringName = &"ring_step" if job.size() == 1 else &"ring_answer"
		var reply: Dictionary = FarmCommands.execute(Air.HOST, action, job + [RingCase.step_of(GameState)])
		if not reply.ok:
			return "Ring: could not reach the plot at %s: %s" % [job, reply]
	var mode: Array = ["lost"]
	var sent: Array = []
	_host_says(mode, sent)
	var card := RingUI.new()
	world._tree().root.add_child(card)
	card.button_for("slope_-10").pressed.emit()
	var held: Dictionary = GameState.groundfall_state.duplicate(true)
	var hour: float = GameClock.elapsed_days
	card.button_for("days").pressed.emit()
	await world._frames(2)
	if sent.size() != 1 or card._busy or card.button_for("days") == null or card.button_for("slope_10") == null:
		return "Ring: a lost reply must unlock the card."
	if not _said_lost(card._message.text) or card._dial.slope != 50:
		return "Ring: say it plainly and keep the line: %s, %s" % [card._message.text, card._dial]
	if GameState.groundfall_state != held or GameClock.elapsed_days != hour:
		return "Ring: a try that never arrived changed the card or the clock."
	mode[0] = "real"
	card.button_for("days").pressed.emit()
	await world._frames(2)
	if sent.size() != 2 or absf(_hours_since(hour) - 1.0) > 0.0001 or card._message.text != PlayerText.glue(RingCase.line("slope_low")):
		return "Ring: the retry should cost one hour and say why: %s." % card._message.text
	card.button_for("days").pressed.emit()
	await world._frames(2)
	if sent.size() != 2 or absf(_hours_since(hour) - 1.0) > 0.0001:
		return "Ring: the paid wrong line was charged again."
	for i: int in 5:
		card.button_for("slope_10").pressed.emit()
	hour = GameClock.elapsed_days
	mode[0] = "done"
	sent.clear()
	card.button_for("days").pressed.emit()
	await world._frames(2)
	var done: Dictionary = GameState.groundfall_state.duplicate(true)
	if sent.size() != 1 or RingCase.state_of(GameState).days != 35 or card._busy or not _said_lost(card._message.text):
		return "Ring: a lost reply after the host acted should say so: %s." % card._message.text
	var credits: int = GameState.credits
	mode[0] = "real"
	var again: Button = card.button_for("days")
	if again != null:
		again.pressed.emit()
		await world._frames(2)
		if sent.size() != 1:
			return "Ring: the card sent a second message for the same reading."
	card._send("days")  # Even if one went out, the host keeps its card and takes nothing.
	await world._frames(2)
	if GameState.groundfall_state != done or GameClock.elapsed_days != hour or GameState.credits != credits:
		return "Ring: pressing again after a lost reply paid or rewarded twice."
	# The host did it, the reply is lost, and the card has not heard: a press from it is refused.
	var held_days: Dictionary = held.duplicate(true)
	GameState.groundfall_state = held_days.duplicate(true)
	GameState.groundfall_changed.emit()
	RingUI._wrong.clear()
	for i: int in 5:
		card.button_for("slope_10").pressed.emit()
	hour = GameClock.elapsed_days
	mode[0] = "late"
	sent.clear()
	card.button_for("days").pressed.emit()
	await world._frames(2)
	var host_done: Dictionary = _host_card.duplicate(true)
	if sent.size() != 1 or card._busy or GameState.groundfall_state != held_days or not _said_lost(card._message.text):
		return "Ring: a lost reply before the news arrived should unlock the card and say so: %s." % card._message.text
	credits = GameState.credits
	hour = GameClock.elapsed_days
	mode[0] = "stale"
	card.button_for("days").pressed.emit()
	await world._frames(2)
	if sent.size() != 2 or _host_card != host_done or GameClock.elapsed_days != hour or GameState.credits != credits:
		return "Ring: an old press after the host acted paid or rewarded twice."
	card.free()
	return ""
