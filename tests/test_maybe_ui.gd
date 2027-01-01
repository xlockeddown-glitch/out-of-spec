extends RefCounted
## The Maybe case screen (slice 376).

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const FarmScript := preload("res://scripts/autoload/GameState.gd")
const RoversScript := preload("res://scripts/autoload/CoopRovers.gd")
const OTHER := "player_2"
const DOOR_SUMMARY := "Door width: morning −0.5 mm, midday +0.7 mm. Door temperature: morning −8.0 °C, midday +12.0 °C."

signal answered

var _tree: SceneTree
var _holder: Button
var _screen: MaybeUI
var _problems: Array[String] = []
var _helper := StateHelper.new()


func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_areas := CoopWalkers.in_area
	var was_guest := CoopWalkers._was_guest
	CoopWalkers._was_guest = false
	var old_holder := GameState.maybe_holder
	var old_ending := GameState.maybe_ending
	var old_remote := FarmCommands.remote
	var old_guest := FarmCommands.guest
	var old_block := RoverController.input_blocked
	var old_seen := QuestSeen.path
	QuestSeen.path = "user://test_maybe_seen.cfg"
	DirAccess.remove_absolute(QuestSeen.path)
	QuestSeen.reset()
	CoopWalkers.in_area = {}
	for who: String in [GameState.local_player_id, OTHER]:
		CoopWalkers.in_area[who] = {"area": MaybeCase.AREA, "pose": [0.0, 0.0, 0.0, 0.0, 0.0]}
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	var result := await _helper._with_state(func() -> String:
		GameState.maybe_holder = ""
		GameState.maybe_state = MaybeCase.clean()
		GameState.maybe_ending = ""
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 8.0)
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		return "\n".join(_problems))
	_holder.free()
	CoopWalkers.in_area = old_areas
	CoopWalkers._was_guest = was_guest
	GameState.maybe_holder = old_holder
	GameState.maybe_ending = old_ending
	FarmCommands.remote = old_remote
	FarmCommands.guest = old_guest
	RoverController.input_blocked = old_block
	DirAccess.remove_absolute(QuestSeen.path)
	QuestSeen.path = old_seen
	QuestSeen.reset()
	return result


func _open(view: String) -> void:
	if is_instance_valid(_screen):
		_screen.free()
	if not MaybeUI.open_for(_holder, view):
		_problems.append("Couldn't open " + view)
	_screen = _tree.get_first_node_in_group(MaybeUI.GROUP) as MaybeUI


func _press(prefix: String) -> void:
	var button: Button = _helper._find_button(_screen, prefix)
	if button == null or button.disabled:
		_problems.append("Missing or disabled: " + prefix)
		return
	button.grab_focus()
	button.pressed.emit()


## Slice 378: how many "New clue" tags are on screen, and whether one sits in this button's own row.
func _new_clues() -> int:
	var count: int = 0
	for label: Label in _screen.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text == MaybeUI.NEW_CLUE:
			count += 1
	return count


func _tagged(button: Button) -> bool:
	for label: Label in button.get_parent().find_children("*", "Label", false, false):
		if label.is_visible_in_tree() and label.text == MaybeUI.NEW_CLUE:
			return true
	return false


func _shows(line: String) -> bool:
	for label: Label in _screen.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and line in label.text:
			return true
	return false


func test_views_and_focus() -> String:
	return await _run(_views)


func _views() -> void:
	if not MaybeUI.first_visit() or MaybeUI.first_visit():
		_problems.append("Expected one board hint.")
	for view: String in ["board", "bench", "machine", "tube", "wall"]:
		RoverController.input_blocked = view == "tube"
		var blocked := RoverController.input_blocked
		_open(view)
		MaybeUI.open_for(_holder, "bench")
		if _tree.get_nodes_in_group(MaybeUI.GROUP).size() != 1 or not QuestsUI.other_panel_open(_tree):
			_problems.append("Expected one modal.")
		if not RoverController.input_blocked or _tree.root.gui_get_focus_owner() != _screen._stops.front():
			_problems.append("Missing lock or first focus for " + view)
		if view == "bench":
			_screen._tea_button.grab_focus()
			GameState.maybe_changed.emit()
			if _tree.root.gui_get_focus_owner() != _screen._tea_button:
				_problems.append("Lost focus on refresh.")
		if view == "tube":
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_B
			pad.pressed = true
			_tree.root.push_input(pad)
		else:
			var key := InputEventKey.new()
			key.keycode = KEY_ESCAPE
			key.pressed = true
			_tree.root.push_input(key)
		await _tree.process_frame
		await _tree.process_frame
		if is_instance_valid(_screen) or RoverController.input_blocked != blocked or not _holder.has_focus():
			_problems.append("Didn't restore focus and input for " + view)
	_open("board")
	CoopWalkers.in_area.clear()
	await _tree.process_frame
	await _tree.process_frame
	if is_instance_valid(_screen) or MaybeUI.open_for(_holder, "board"):
		_problems.append("Board stayed open outside.")


func test_both_episodes_by_button() -> String:
	return await _run(_episodes)


func _episodes() -> void:
	var spoken: Array[String] = []
	var phones: Array[String] = []
	var before: Array[int] = []
	var ending_calls: int = GameState.phone_log.count(MaybeCase.ending().phone)
	for story: Dictionary in MaybeCase.episodes().slice(1):
		phones.append(story.phone)
		before.append(GameState.phone_log.count(story.phone))
	for story: Dictionary in MaybeCase.episodes():
		if story.id != "air_mail" and _shows(MaybeCase.line("building")):
			_problems.append("Tibby started building too early.")
		_open("board")
		_press("Open the case: " + story.title)
		if story.id == "seed_cannon":
			var local: String = GameState.local_player_id
			GameState.local_player_id = OTHER
			_open("board")
			if _screen._expanded:
				_press("Fold up")
			_press("What happened")
			GameState.local_player_id = local
		var opening: Array[String] = []
		for label: Label in _screen.find_children("*", "Label", true, false):
			if label.is_visible_in_tree() and label.text in story.opening:
				opening.append(label.text)
		if opening != story.opening:
			_problems.append("Missing or out of order: " + story.title)
		for line: String in opening:
			if not line.begins_with("Tibby:"):
				continue
			if line in spoken:
				_problems.append("A repeated opening: " + line)
			spoken.append(line)
		if not _shows(story.opening.back()) or not _shows(MaybeCase.needs_problem(GameState.maybe_state)):
			_problems.append("Missing opening or lock.")
		for card: Dictionary in story.causes:
			var locked := _helper._find_button(_screen, card.name)
			if locked == null or not locked.disabled:
				_problems.append("Early guess available.")
			else:
				locked.pressed.emit()
		if _screen._armed != "":
			_problems.append("Armed a locked card.")
		_open("tube")
		for witness: Dictionary in story.witnesses:
			_press(witness.name)
		for witness: Dictionary in story.witnesses:
			if not _shows(witness.line):
				_problems.append("Lost a witness.")
		if story.needs.has("day_parts"):
			# A fresh morning, so there is a midday to wait for (slice 378).
			GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + 1, 8.0)
		_open("machine")
		_press(story.tests[0].label)
		if story.needs.has("day_parts"):
			var parts: Array = story.needs.day_parts.keys()
			for id: String in parts.slice(1):
				_press(MaybeCase._find(story.tests, id).label)
			if _screen._summary(story, GameState.maybe_state.case.readings) != "":
				_problems.append("Summary before midday for " + story.id)
			_open("bench")
			_press("Have a cup")
			if not _shows(MaybeCase.line("tea")):
				_problems.append("Missing tea line.")
			_open("machine")
			for id: String in parts:
				_press(MaybeCase._find(story.tests, id).label)
			var times: String = {"air_mail": "Morning 0.00 kg, midday +0.30 kg.", "the_noon_door": DOOR_SUMMARY}[story.id]
			if not _shows(times):
				_problems.append("Missing times for " + story.id)
		else:
			for id: String in story.needs.tests:
				if id != story.tests[0].id:
					_press(MaybeCase._find(story.tests, id).label)
			var summary: String = {"second_nose": "From the left −1.2 mm, from the right +1.2 mm.",
				"hiccuping_heater": "Cup, first −0.4 °C, cup, warmer +0.4 °C.", "seed_cannon": _cannon_summary(),
				"the_great_turnip_duel": _duel_summary(), "everyone_agrees": _agree_summary()}[story.id]
			if not _shows(summary):
				_problems.append("Missing summary for " + story.id)
		_open("board")
		if _shows(story.opening.back()):
			_problems.append("Opening wasn't folded.")
		_open("machine")
		if _new_clues() != 0:
			_problems.append("A new-clue tag before any lead for " + story.id)
		_open("board")
		for deck: String in ["causes", "fixes"]:
			var right: Dictionary = story[deck].filter(func(card: Dictionary) -> bool: return card.get("right", false))[0]
			var wrong: Dictionary = story[deck][1] if story[deck][1] != right else story[deck][0]
			var time := GameClock.elapsed_days
			_press(wrong.name)
			if GameClock.elapsed_days != time or not _shows("costs an hour"):
				_problems.append("Missing confirmation.")
			_press("Confirm: " + wrong.name)
			if not _shows(wrong.wrong) or not _shows("OOPS") or not _helper._find_button(_screen, wrong.name).disabled:
				_problems.append("Wrong card or clue missing.")
			# Slice 378: the clue says which test to try, and the machine marks it.
			var lead: String = MaybeCase._find(story.tests, wrong.points_to).label
			if not _shows(MaybeUI.TRY % lead):
				_problems.append("No lead under %s." % wrong.id)
			# Slice 378: on the machine tab the tag sits in the lead test's own row, one per distinct lead.
			var leads: Array[String] = []
			for id: String in GameState.maybe_state.case.clues:
				var lead_id: String = MaybeCase._find(story.causes + story.fixes, id).get("points_to", "")
				if lead_id not in leads:
					leads.append(lead_id)
			_open("machine")
			var marked: Button = _helper._find_button(_screen, lead)
			if marked == null or not _tagged(marked) or _new_clues() != leads.size():
				_problems.append("Wrong new-clue marks for %s: %d of %d." % [wrong.points_to, _new_clues(), leads.size()])
			for test: Dictionary in story.tests:
				var button: Button = _helper._find_button(_screen, test.label)
				if button != null and _tagged(button) != (test.id in leads):
					_problems.append("Wrong new-clue mark on %s." % test.id)
			_open("board")
			_press(right.name)
			_press("Confirm: " + right.name)
			if not _shows(right.found if deck == "causes" else right.done):
				_problems.append("Missing right answer.")
		_press("Test again")
		if not _shows("YES") or not _shows(story.closing.back()) or not _shows(story.kit.name) or not _shows(story.changed):
			_problems.append("Missing ending for " + story.title)
		_press("Back to the board")
	if not _shows(MaybeCase.line("building")) or GameState.maybe_state.solved != ["air_mail", "second_nose", "hiccuping_heater", "seed_cannon",
			"the_noon_door", "the_great_turnip_duel", "everyone_agrees"]:
		_problems.append("Missing completed kit.")
	for i: int in phones.size():
		if GameState.phone_log.count(phones[i]) != before[i] + 1:
			_problems.append("Expected one more invitation: " + phones[i])
	if GameState.phone_log.count(MaybeCase.ending().phone) != ending_calls + 1:
		_problems.append("Expected one call about the form.")


func test_waiting_row_and_refusal() -> String:
	return await _run(_waiting_row)


func _waiting_row() -> void:
	_open("board")
	_press("Open the case")
	_open("bench")
	_press("Hold the other end")
	_open("machine")
	_press("Weigh nothing")
	if not _shows("Let go first"):
		_problems.append("Refusal wasn't on screen.")
	_open("bench")
	_press("Let go")
	GameState.maybe_hold_bench(true, OTHER)
	_open("machine")
	_press("Weigh it three times")
	var row: Dictionary = GameState.maybe_state.case.readings.back()
	var samples: PackedStringArray = []
	for sample: float in row.values:
		samples.append(SP811.number(sample, 2) + " kg")
	if not _shows(", ".join(samples)) or not _shows("Should read   —"):
		_problems.append("Wrong reader view.")
	row.by = OTHER
	row.with = GameState.local_player_id
	GameState.maybe_changed.emit()
	if not _shows("Chute scale   —") or not _shows("Should read   5.00 kg") or _shows(", ".join(samples)):
		_problems.append("Wrong holder view.")
	row.with = "player_3"
	GameState.maybe_changed.emit()
	if not _shows("Chute scale   —") or not _shows("Should read   —") or _shows(", ".join(samples)):
		_problems.append("Bystander saw a reading.")
	_press("Compare")
	if not _shows(", ".join(samples)) or not _shows("Should read   5.00 kg") or _shows("Difference   —"):
		_problems.append("Comparison missing.")


func test_close_before_host_answers() -> String:
	return await _run(_close_early)


func _close_early() -> void:
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _args: Array) -> String:
		await answered
		return ""
	_open("board")
	_press("Open the case")
	if not FarmCommands._waiting or not _screen._stops.front().disabled:
		_problems.append("Button live during request.")
	_screen.close()
	await _tree.process_frame
	await _tree.process_frame
	answered.emit()
	if is_instance_valid(_screen) or not _holder.has_focus() or FarmCommands._waiting:
		_problems.append("Didn't close during request.")


func test_phone_once_after_save() -> String:
	var guest := FarmCommands.guest
	FarmCommands.guest = false
	var farm := FarmScript.new()
	farm._set_up_farm(376)
	var rovers := RoversScript.new()
	rovers.start(CoopSession, farm)
	var pad := MaybeShed.PARK_AT
	var at := Transform3D(Basis.IDENTITY, Vector3(pad.x, 0, pad.y))
	var line: String = MaybeCase.episode("air_mail").phone
	rovers.moved(farm.ROVER, at, 0.0, true)
	rovers.moved(farm.ROVER, at, 0.0, true)
	var result := ""
	if farm.phone_log.count(line) != 1:
		result = "First stop should invite once."
	for i: int in farm.PHONE_LOG_MAX:
		farm.post_phone("Other news")
	var saved := farm.farm_to_dict()
	farm.maybe_invited = false
	if farm.farm_from_dict(saved) != "":
		result = "Couldn't load invitation."
	MaybeCase.invite(farm)
	if line in farm.phone_log or not farm.maybe_invited:
		result = "Repeated after load."
	rovers.free()
	farm.free()
	FarmCommands.guest = guest
	return result


func test_guest_hears_the_invitation_once() -> String:
	var old_guest := FarmCommands.guest
	var old_open := SaveGame.farm_open
	var host := FarmScript.new()
	var guest := FarmScript.new()
	FarmCommands.guest = false
	host._set_up_farm(376)
	guest.build_registry()
	var before := FarmSync.capture(host)
	MaybeCase.invite(host)
	var after := FarmSync.capture(host)
	var heard: Array[String] = []
	FarmCommands.guest = true
	var result := FarmSync.join(before, guest)
	guest.phone_message.connect(func(line: String) -> void: heard.append(line))
	for packet: PackedByteArray in [after, after]:
		if result == "":
			result = FarmSync.update(packet, guest)
	if result == "" and (heard != [MaybeCase.episode("air_mail").phone] or not guest.maybe_invited):
		result = "Guest missed the invitation or got a second copy."
	guest.free()
	host.free()
	SaveGame.farm_open = old_open
	FarmCommands.guest = old_guest
	return result


func test_keyboard_and_pad() -> String:
	return await _run(_keys)


func _keys() -> void:
	_open("board")
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	_tree.root.push_input(key)
	if GameState.maybe_state.open != "air_mail":
		_problems.append("Enter didn't open the case.")
		return
	_open("tube")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	_tree.root.push_input(tab)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	_tree.root.push_input(pad)
	if GameState.maybe_state.case.heard != ["lin"] or not _screen._stops[1].has_focus():
		_problems.append("Tab or pad accept missed the second witness.")
	_open("bench")
	_press("Have a cup")
	_press("Have a cup")
	if not _shows("tomorrow") or _helper._find_button(_screen, "Have a cup") != null:
		_problems.append("Tea still available in the evening.")


## The ten-shot summary, worked out from the shots the case recorded (they wobble by one step), not from fixed numbers.
func _cannon_summary() -> String:
	for row: Dictionary in GameState.maybe_state.case.readings:
		if row.values.size() > 1:
			var low: float = row.values.min() - row.reference
			var high: float = row.values.max() - row.reference
			var text: String = "Ten shots " + _signed(low)
			return text if is_equal_approx(low, high) else text + " to " + _signed(high)
	return "No ten shots recorded."


## Slice 379: the choir reads 12.0 high in the tea and in ice water, and the new spare reads true.
func _agree_summary() -> String:
	var high: String = SP811.signed(12.0, 1)
	return "Tea %s °C, ice water %s °C, new spare %s °C." % [high, high, SP811.number(0.0, 1)]


## Slice 378: both ten-round tests, from the rows the case recorded, in kilograms to two places.
func _duel_summary() -> String:
	var spreads: Dictionary = {}
	for row: Dictionary in GameState.maybe_state.case.readings:
		var ends: PackedStringArray = []
		for difference: float in [row.values.min() - row.reference, row.values.max() - row.reference]:
			ends.append("0.00 kg" if is_zero_approx(difference) else "%s%.2f kg" % ["+" if difference > 0.0 else "−", absf(difference)])
		spreads[row.test] = ends[0] if ends[0] == ends[1] else ends[0] + " to " + ends[1]
	return "Duel rounds %s, check weight %s." % [spreads.get("duel_rounds", "?"), spreads.get("check_weight", "?")]


## Slice 378: two day-part tests, one sentence each, only once both have both parts compared.
func test_two_test_summary() -> String:
	return await _run(_two_test_summary)


func _two_test_summary() -> void:
	var story := MaybeCase.episode("the_noon_door")
	_open("wall")
	var rows: Array = []
	for pick: Array in [["door_width", "morning", 1199.5, 1200.0], ["door_temp", "morning", 12.0, 20.0],
			["door_width", "midday", 1200.7, 1200.0], ["door_temp", "midday", 32.0, 20.0]]:
		rows.append({ "test": pick[0], "day": 2, "part": pick[1], "values": [pick[2]], "reference": pick[3],
			"by": GameState.local_player_id, "with": "", "compared": true })
	if _screen._summary(story, rows.slice(0, 3)) != "":
		_problems.append("Summary before the temperature had two parts.")
	var waiting: Dictionary = rows[3].duplicate()
	waiting.compared = false
	waiting.with = OTHER
	if _screen._summary(story, rows.slice(0, 3) + [waiting]) != "":
		_problems.append("An uncompared row counted.")
	# Width read twice in the same part (no midday) isn't two parts, even with the temperature done.
	var twice: Array = [rows[0], rows[0].merged({ "values": [1199.6] }, true), rows[1], rows[3]]
	if _screen._summary(story, twice) != "":
		_problems.append("The same part twice counted as two for the width.")
	var temp_twice: Array = [rows[0], rows[2], rows[1], rows[1].merged({ "values": [12.5] }, true)]
	if _screen._summary(story, temp_twice) != "":
		_problems.append("The same part twice counted as two for the temperature.")
	if _screen._summary(story, [rows[0], rows[1], rows[3]]) != "":
		_problems.append("A width with one part still gave a summary.")
	if _screen._summary(story, rows) != DOOR_SUMMARY:
		_problems.append("Wrong two-test summary: " + _screen._summary(story, rows))
	# Evening goes last, and a newer morning replaces the older one.
	var later: Array = rows + [rows[0].merged({ "part": "evening", "values": [1199.9] }, true),
		rows[1].merged({ "values": [12.5] }, true)]
	var expected := "Door width: morning −0.5 mm, midday +0.7 mm, evening −0.1 mm. Door temperature: morning −7.5 °C, midday +12.0 °C."
	if _screen._summary(story, later) != expected:
		_problems.append("Wrong order or latest row: " + _screen._summary(story, later))


## Slice 378: each test's notebook entry uses its own unit and labels, with the episode's as the fallback.
func test_notebook_units_and_labels() -> String:
	return await _run(_notebook_units)


func _notebook_units() -> void:
	var me: String = GameState.local_player_id
	var door := MaybeCase.episode("the_noon_door")
	GameState.maybe_state = { "open": "the_noon_door", "solved": ["air_mail", "second_nose", "hiccuping_heater", "seed_cannon"],
		"sign": "maybe", "case": MaybeCase._new_case() }
	for pick: Array in [["door_temp", 12.0, 20.0], ["door_width", 1199.5, 1200.0]]:
		GameState.maybe_state.case.readings.append({ "test": pick[0], "day": 2, "part": "morning", "values": [pick[1]],
			"reference": pick[2], "by": me, "with": "", "compared": true })
	_open("machine")
	var temp := MaybeCase.kinds_of(door, MaybeCase._find(door.tests, "door_temp"))
	var width := MaybeCase.kinds_of(door, MaybeCase._find(door.tests, "door_width"))
	for line: String in ["Door is at   12.0 °C", "Drawing is for   20.0 °C", "Difference   −8.0 °C", "Door width   1199.5 mm",
			"Frame opening   1200.0 mm", "Difference   −0.5 mm"]:
		if not _shows(line):
			_problems.append("Notebook is missing: " + line)
	if temp.unit != "°C" or width.unit != "mm" or _shows("Door is at   12.0 mm"):
		_problems.append("The thermometer shouldn't borrow the door's millimetres.")
	var duel := MaybeCase.episode("the_great_turnip_duel")
	GameState.maybe_state = { "open": "the_great_turnip_duel", "solved": ["air_mail", "second_nose", "hiccuping_heater", "seed_cannon",
		"the_noon_door"], "sign": "maybe", "case": MaybeCase._new_case() }
	for pick: Array in [["duel_rounds", 0.05, 0.02], ["check_weight", 2.05, 2.0]]:
		var samples: Array = []
		samples.resize(10)
		samples.fill(pick[1])
		GameState.maybe_state.case.readings.append({ "test": pick[0], "day": 2, "part": "morning", "values": samples,
			"reference": pick[2], "by": me, "with": "", "compared": true })
	_open("machine")
	# Label and value together: "0.05 kg" alone also turns up in the check weight's difference (slice 402).
	var lin: String = "Lin ahead by   " + ", ".join(range(10).map(func(_i: int) -> String: return "0.05 kg"))
	var shown: String = "Scale shows   " + ", ".join(range(10).map(func(_i: int) -> String: return "2.05 kg"))
	for line: String in [lin, "Beam balance says   0.02 kg", "Difference   +0.03 kg", shown, "Check weight is   2.00 kg", "Difference   +0.05 kg", "Should read"]:
		# "Should read" belongs to the empty pan only, so it must not show here.
		if _shows(line) == (line == "Should read"):
			_problems.append("Wrong notebook line for the duel: " + line)
	var rounds := MaybeCase.kinds_of(duel, MaybeCase._find(duel.tests, "duel_rounds"))
	var check := MaybeCase.kinds_of(duel, MaybeCase._find(duel.tests, "check_weight"))
	if rounds.machine_label != "Lin ahead by" or rounds.bench_label != "Beam balance says" or check.machine_label != "Scale shows" \
			or check.bench_label != "Check weight is":
		_problems.append("The duel's own labels changed.")


func _signed(difference: float) -> String:
	if is_zero_approx(difference):
		return "0 cm"
	return "%s%d cm" % ["+" if difference > 0.0 else "−", int(absf(difference))]


## Slice 377: the Wall of Sorry is read-only and in episode order. The guest end's synchronised copy is checked in test_maybe_coop.
func test_wall_of_sorry() -> String:
	return await _run(_wall)


func _wall() -> void:
	var order: Array[String] = ["air_mail", "second_nose", "hiccuping_heater", "seed_cannon", "the_noon_door", "the_great_turnip_duel",
		"everyone_agrees"]
	for guest: bool in [false, true]:
		FarmCommands.guest = guest
		GameState.maybe_state = MaybeCase.clean()
		_open("wall")
		for solved: int in order.size() + 1:
			GameState.maybe_state.solved.assign(order.slice(0, solved))
			GameState.maybe_state.open = order[solved] if solved < order.size() else ""
			GameState.maybe_changed.emit()
			var who := "guest" if guest else "host"
			if not _shows("%d of %d cards pinned." % [solved, order.size()]):
				_problems.append("%s at %d: no count line." % [who, solved])
			if _shows(MaybeUI.EMPTY_WALL) != (solved == 0):
				_problems.append("%s at %d: empty-wall text wrong." % [who, solved])
			if _screen._stops.size() != 1:
				_problems.append("%s at %d: the wall should only have Close." % [who, solved])
			for i: int in order.size():
				var story := MaybeCase.episode(order[i])
				for line: String in [story.title, story.sorry.mistake, story.sorry.lesson]:
					if _shows(line) != (i < solved):
						_problems.append("%s at %d: %s shown wrong." % [who, solved, order[i]])
						break
	for old: Array[String] in [["air_mail"] as Array[String], ["air_mail", "second_nose"] as Array[String]]:
		GameState.maybe_state = MaybeCase.clean()
		GameState.maybe_state.solved.assign(old)
		_open("wall")
		if not _shows("%d of %d cards pinned." % [old.size(), order.size()]):
			_problems.append("Old save %s: wrong count." % [old])


# --- Slice 379: the form on the case board -----------------------------------------

func _solved_all(ending: String = "") -> void:
	GameState.maybe_state = MaybeCase.clean()
	GameState.maybe_state.solved.assign(MaybeCase.episodes().map(func(story: Dictionary) -> String: return story.id))
	GameState.maybe_state.sign = "yes"
	GameState.maybe_ending = ending


func _choice_button(choice: Dictionary) -> Button:
	return _helper._find_button(_screen, choice.name)


## Slice 379: the building line and the form appear only once all seven are solved.
func test_the_form_waits_for_every_case() -> String:
	return await _run(_form_waits)


func _form_waits() -> void:
	var ending := MaybeCase.ending()
	GameState.maybe_state = MaybeCase.clean()
	GameState.maybe_state.solved.assign(MaybeCase.episodes().slice(0, 6).map(func(story: Dictionary) -> String: return story.id))
	GameState.maybe_state.sign = "yes"
	_open("board")
	if _shows(MaybeCase.line("building")) or _shows(ending.title) or _choice_button(ending.choices[0]) != null:
		_problems.append("The form showed with a case still to solve.")
	_solved_all()
	GameState.maybe_changed.emit()
	if not _shows(MaybeCase.line("building")) or not _shows(ending.title) or not _shows(_kit_line()):
		_problems.append("Missing the building line, the title or the kit.")
	for line: String in ending.opening:
		if not _shows(line):
			_problems.append("Missing opening line: " + line)
	for choice: Dictionary in ending.choices:
		if _choice_button(choice) == null or not _shows(choice.about) or _shows(choice.done):
			_problems.append("Wrong form for " + choice.id)
	if _shows(ending.closing[0]) or _shows(ending.works) or _shows(ending.confirm):
		_problems.append("The ending showed before anyone signed.")


func _is_armed(choice: Dictionary) -> bool:
	return _helper._find_button(_screen, "Confirm: " + choice.name) != null


func _kit_line() -> String:
	return MaybeCase.episode("everyone_agrees").kit.name


## Slice 379: the first press arms, another choice moves the arm, the second press signs.
func test_the_form_arms_then_signs() -> String:
	return await _run(_arm_then_sign)


func _arm_then_sign() -> void:
	var ending := MaybeCase.ending()
	for choice: Dictionary in ending.choices:
		var other: Dictionary = ending.choices[1] if choice == ending.choices[0] else ending.choices[0]
		_solved_all()
		_open("board")
		_press(choice.name)
		if _screen._armed != "ending_" + choice.id or GameState.maybe_ending != "" or not _shows(ending.confirm) \
				or not _is_armed(choice) or _is_armed(other):
			_problems.append("The first press should only arm " + choice.id)
		_press(other.name)
		if _screen._armed != "ending_" + other.id or not _is_armed(other) or _is_armed(choice):
			_problems.append("The arm should move to " + other.id)
		_press(choice.name)
		_press("Confirm: " + choice.name)
		var kept: bool = GameState.maybe_ending == choice.id
		if not kept or _screen._armed != "" or _shows(ending.confirm) or _choice_button(choice) != null or _choice_button(other) != null:
			_problems.append("The second press should sign " + choice.id)
		if _screen.get_viewport().gui_get_focus_owner() != _screen._close:
			_problems.append("With nothing left to sign, Close should have the focus.")
		for line: String in [ending.title, choice.done, ending.closing[0], ending.closing[-1], ending.works, _kit_line()]:
			if not _shows(line):
				_problems.append("%s is missing after signing: %s" % [choice.id, line])
		if _shows(other.done) or _shows(MaybeCase.line("building")):
			_problems.append("The signed form shows too much for " + choice.id)


## Slice 379: a partner signs while this player has a choice armed.
func test_a_partner_signs_first() -> String:
	return await _run(_partner_signs)


func _partner_signs() -> void:
	var ending := MaybeCase.ending()
	_solved_all()
	_open("board")
	_press(ending.choices[0].name)
	if _screen._armed == "" or not _shows(ending.confirm):
		_problems.append("Couldn't arm a choice.")
	GameState.maybe_ending = ending.choices[1].id
	GameState.maybe_changed.emit()
	if _screen._armed != "" or _shows(ending.confirm) or not _shows(ending.choices[1].done) or _choice_button(ending.choices[0]) != null:
		_problems.append("The arm should clear when a partner signs first.")
	# Someone reading the wall keeps their place when the form is signed.
	_solved_all()
	_open("wall")
	await _tree.process_frame
	await _tree.process_frame
	_screen._scroll.scroll_vertical = 120
	var place: int = _screen._scroll.scroll_vertical
	GameState.maybe_ending = "wall"
	GameState.maybe_changed.emit()
	if place == 0 or _screen._scroll.scroll_vertical != place:
		_problems.append("The wall jumped from %d to %d when a partner signed." % [place, _screen._scroll.scroll_vertical])


## Slice 379: Tibby's tea answer changes once the form is signed.
func test_the_bench_tea_after_signing() -> String:
	return await _run(_bench_tea)


func _bench_tea() -> void:
	var ending := MaybeCase.ending()
	for signed: String in ["", "wall", "lesson"]:
		_solved_all(signed)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 8.0)
		_open("bench")
		_press("Have a cup")
		var wanted: String = ending.tea if signed != "" else MaybeCase.line("tea")
		var unwanted: String = MaybeCase.line("tea") if signed != "" else ending.tea
		if not _shows(wanted) or _shows(unwanted):
			_problems.append("Wrong tea reply with the form '%s'." % signed)


## Slice 379: only the framed choice puts a plaque on the Wall of Sorry, after the cards.
func test_the_plaque_on_the_wall() -> String:
	return await _run(_wall_plaque)


func _wall_plaque() -> void:
	var count: int = MaybeCase.episodes().size()
	for signed: String in ["", "wall", "lesson"]:
		_solved_all(signed)
		_open("wall")
		var plaque: String = MaybeCase._find(MaybeCase.ending().choices, "wall").plaque
		var lesson: String = MaybeCase._find(MaybeCase.ending().choices, "lesson").plaque
		if not _shows("%d of %d cards pinned." % [count, count]) or _shows(plaque) != (signed == "wall") or _shows(lesson):
			_problems.append("Wrong plaque on the wall with the form '%s'." % signed)
		var texts: Array[String] = []
		for label: Label in _screen.find_children("*", "Label", true, false):
			if label.is_visible_in_tree():
				texts.append(label.text)
		var last_card: int = texts.rfind(MaybeCase.episodes().back().sorry.lesson)
		if signed == "wall" and texts.rfind(plaque) < last_card:
			_problems.append("The plaque should come after the sorry cards.")


# --- Slice 402: a followed lead loses its tag -------------------------------------

func _tags() -> Array[String]:
	var out: Array[String] = []
	_open("machine")
	for test: Dictionary in MaybeCase.episode(GameState.maybe_state.open).tests:
		if _tagged(_helper._find_button(_screen, test.label)):
			out.append(test.id)
	return out


func test_a_followed_lead_loses_its_tag() -> String:
	return await _run(_follow_leads)


func _follow_leads() -> void:
	var story := MaybeCase.episode("air_mail")
	var label := func(id: String) -> String: return MaybeCase._find(story.tests, id).label
	GameState.maybe_open("air_mail")
	for witness: Dictionary in story.witnesses:
		GameState.maybe_hear(witness.id)
	GameState.maybe_read("empty_scale")
	# Read before the clue: that doesn't follow it.
	_open("machine")
	_press(label.call("same_again"))
	GameState.maybe_tea()
	GameState.maybe_read("empty_scale")
	for card: String in ["sticky_pan", "stretched_scale"]:
		if GameState.maybe_name_cause(card) != "":
			_problems.append("Couldn't guess " + card)
	var both: Array[String] = ["known_weight", "same_again"]
	if _tags() != both:
		_problems.append("Both leads should be new: %s" % [_tags()])
	# A refused reading and a partner's reading leave this player's tag alone.
	GameState.maybe_hold_bench(true, GameState.local_player_id)
	_open("machine")
	_press(label.call("same_again"))
	GameState.maybe_hold_bench(false, GameState.local_player_id)
	GameState.maybe_read("same_again", OTHER)
	if _tags() != both:
		_problems.append("Only this player's own reading should clear a tag: %s" % [_tags()])
	var keys: Array = GameState.maybe_state.case.keys()
	_open("machine")
	_press(label.call("same_again"))
	if _tagged(_helper._find_button(_screen, label.call("same_again"))) or _new_clues() != 1:
		_problems.append("The tag should go as soon as the lead is read.")
	if _tags() != (["known_weight"] as Array[String]):
		_problems.append("The tag should stay gone when the screen opens again: %s" % [_tags()])
	if GameState.maybe_state.case.keys() != keys or MaybeCase.problem(GameState.maybe_state) != "":
		_problems.append("Following a lead changed the saved case.")
	_press(label.call("known_weight"))
	if _new_clues() != 0:
		_problems.append("Every lead was read.")
	# A later clue that points at the same test is new again.
	GameState.maybe_name_cause("zero_drift")
	GameState.maybe_fix("softer_spring")
	if _tags() != (["known_weight"] as Array[String]):
		_problems.append("A second clue for the same test should be new: %s" % [_tags()])
	_press(label.call("known_weight"))
	# Another farm with the same guesses hasn't read them.
	var old_seed: int = GameState.world_seed
	GameState.world_seed = old_seed + 1
	if _tags() != both:
		_problems.append("Another farm's tags were cleared: %s" % [_tags()])
	GameState.world_seed = old_seed
