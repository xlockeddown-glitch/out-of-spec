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
	for size: float in [1.0, 1.25]:
		root.content_scale_factor = size
		for pad: bool in [false, true]:
			if why == "":
				why = await _play(world, pad)
				if why != "":
					why = "Scale %s, pad %s: %s" % [size, pad, why]
			for group: StringName in [GroundfallUI.GROUP, RingUI.GROUP]:
				for view: Node in world._tree().get_nodes_in_group(group):
					view.free()
	root.content_scale_factor = scale
	world._put_back(saved)
	return why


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


func _play(world: World, pad: bool) -> String:
	var root: Window = world._tree().root
	GameState.local_player_id = Air.HOST
	FarmCommands.guest = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameState.groundfall_state = {}
	for quest: String in [RingCase.QUEST, RingCase.STAY_QUEST, VoteCase.QUEST]:
		GameState.quest_state.erase(quest)
	GameState.quest_state[Air.QUEST] = Air.new()._entry([], -1)
	for radio: bool in [false, true]:
		await world._stand(RingCase.RADIO_AT if radio else GroundfallCase.HATCH_AT)
		var screen: CanvasLayer = RingUI.new() if radio else GroundfallUI.new()
		root.add_child(screen)
		var jobs: Array = ["meet", "shelter", "zero", "span", "gain", "here", "card", "pressure", "sign"]
		if radio:
			jobs = ["answer", "swap", "rooms_room", "units_unit", "sort", "span", "days", "caught", "places", "tell"]
		for job: String in jobs + ["end"]:
			await world._frames(3)
			var outside: String = Size.new()._outside(screen)
			if outside != "":
				return "Before %s: %s" % [job, outside]
			if job == "end":
				break
			var target: Button = screen.button_for(job)
			if target == null or root.gui_get_focus_owner() == null:
				return "No target or focus for %s." % job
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
			if not target.has_focus() or (target.get_theme_stylebox(&"focus") as StyleBoxFlat).shadow_size != 0:
				return "Refresh moved focus or a shadow covers %s." % job
			_key(root, pad, KEY_ENTER, JOY_BUTTON_A)
			if not target.is_visible_in_tree() and root.gui_get_focus_owner() != screen._title:
				return "Unsafe landing after %s." % job
		_key(root, pad, KEY_ESCAPE, JOY_BUTTON_B)
		await world._frames()
		if is_instance_valid(screen):
			return "Could not close the card."
	return "" if GameState.ring_stage == "told" and GameState.groundfall_stage == "landed" else "Never finished."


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
