extends RefCounted

const C := preload("res://scripts/world/play_it_back.gd")
const Lamp := preload("res://tests/test_lamp_strings.gd")
const Town := Lamp.Town
const ME := Town.ME
const ACTION := &"play_it_back"

func test_programme() -> String:
	for world: int in [0, -145, 753]:
		var titles: Array[String] = []
		for i: int in 15:
			var name := C.title(world, i)
			if name in titles or name.is_empty() or name.length() > 60 or name != C.title(world, i + 15):
				return "Title repeated or lost."
			titles.append(name)
		for day: int in 60:
			for slot: int in 3:
				var tune := C.tune(world, day, slot)
				if tune != C.tune(world, day, slot) or tune.length() != [4, 5, 7][slot] or tune[-1] not in "13":
					return "Bad draw or ending."
				for i: int in tune.length():
					if tune[i] not in "12345" or (i and absi(int(tune[i]) - int(tune[i - 1])) not in [1, 2]):
						return "Bad step in " + tune
	return ""

func _args(farm: Node, slot: int = 0) -> Array:
	var day := GameClock.get_day_index()
	return [day, slot, C.tune(farm.world_seed, day, slot)]

func _refused(cmd: Node, args: Array, who: String = ME) -> bool:
	var before: Dictionary = cmd.state.farm_to_dict()
	var answer: Dictionary = cmd.execute(who, ACTION, args)
	return not answer.ok and before == cmd.state.farm_to_dict()

func test_host_compares_notes() -> String:
	return Lamp.new()._alone(func(farm: Node, cmd: Node) -> String:
		Lamp.Trip.stand(farm, ME, C.AT)
		var notes: String = _args(farm)[2]
		var wrong := ("2" if notes[0] == "1" else "1") + notes.substr(1)
		for args: Array in [[3,0,wrong], [3,1,notes], [3,0,"abcd"], [3,0,notes.repeat(100)], [3,0,""], [3,-1,notes],
				[3,0,NAN], [NAN,0,notes], [3,{},notes], [3,0,[]], [3,0], [], [3,0,notes,"neat"], [2,0,notes]]:
			if not _refused(cmd, args):
				return "Paid or changed state for %s." % [args]
		return "")

func test_must_be_here_on_foot() -> String:
	var beds: Array[String] = CoopBeds.in_bed.duplicate()
	var problem: String = Lamp.new()._alone(_on_foot)
	CoopBeds.in_bed.assign(beds)
	return problem

func _on_foot(farm: Node, cmd: Node) -> String:
	for issue: String in ["far", "away", "riding", "missing", "nan", "bad", "unknown", "bed", "deep"]:
		var who := "player_19" if issue == "unknown" else ME
		Lamp.Trip.stand(farm, who, C.AT)
		cmd.walkers.riding.clear()
		CoopBeds.in_bed.erase(ME)
		match issue:
			"far": Lamp.Trip.stand(farm, who, C.AT + Vector2.RIGHT * 2.01)
			"away": farm.player_places.erase(who)
			"riding": cmd.walkers.riding[who] = GameState.ROVER
			"missing": cmd.walkers.on_moon.erase(who)
			"nan": cmd.walkers.on_moon[who].pose[2] = NAN
			"bad": cmd.walkers.on_moon[who].pose = ["x"]
			"bed": CoopBeds.in_bed.append(who)
			"deep": farm.player_places[who] = [Shuttle.HULLABALOO, 1]
		if not _refused(cmd, _args(farm), who):
			return "Paid despite " + issue
	return ""

func test_three_per_day() -> String:
	return Lamp.new()._alone(func(farm: Node, cmd: Node) -> String:
		Lamp.Trip.stand(farm, ME, C.AT)
		var credits: int = farm.credits
		for i: int in 3:
			var args := _args(farm, i)
			var answer: Dictionary = cmd.execute(ME, ACTION, args)
			if not answer.ok or answer.xp != i + 2 or not _refused(cmd, args):
				return "Did not pay exactly once for tune %d." % i
		if not _refused(cmd, [3,3,"123"]) or farm.chimes.total != 3 or farm.chimes.players[ME].sets != 1:
			return "Wrong daily limit."
		var xp: int = farm.skill_xp("relationships", ME)
		if xp > 3 * Forage.KINDS.stone.xp or xp != 9 or farm.credits != credits:
			return "Wrong pay or over forage budget."
		var old := _args(farm)
		GameClock.elapsed_days = 3
		return "" if _refused(cmd, old) and cmd.execute(ME, ACTION, _args(farm)).ok else "Lost the day boundary.")

func test_book_and_clock() -> String:
	return Lamp.new()._alone(func(farm: Node, cmd: Node) -> String:
		var book: Dictionary
		for day: int in [0, 1, 5, 3, 5, 6]:
			GameClock.elapsed_days = day
			Lamp.Trip.stand(farm, ME, C.AT)
			var fresh: bool = day + 1 > farm.chimes.get("players", {}).get(ME, {}).get("day", -1)
			var paid: bool = cmd.execute(ME, ACTION, _args(farm)).ok
			if paid != fresh:
				return "Clock paid twice or skipped."
			book = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			if farm.farm_from_dict(book.duplicate(true)) != "" or farm.chimes != book.chimes:
				return "Lost on load."
		var row: Dictionary = book.chimes.players[ME]
		var huge := {}
		for i: int in 66:
			huge["player_%d" % (i + 1)] = row
		for value: Variant in [null, [], 4, {"total": 66, "players": huge}, {"total": 1, "players": []},
				{"total": 1000000001, "players": {}}, {"total": 2, "players": {ME: row}}, {"total": 1, "players": {ME: 3}}]:
			var bad := book.duplicate(true)
			bad.chimes = value
			if farm.farm_from_dict(bad) == "" or farm.chimes != book.chimes:
				return "Loaded corrupt book."
		for key: String in ["count", "sets", "day", "mask", "extra"]:
			for v: Variant in [-1, "1", [], NAN, 1000000001]:
				var bad := book.duplicate(true)
				bad.chimes.players[ME][key] = v
				if farm.farm_from_dict(bad) == "" or farm.chimes != book.chimes:
					return "Loaded corrupt " + key
		book.chimes = {"total": 1, "players": {ME: {"count":1,"sets":0,"mask":1,"day":0}}}
		if farm.farm_from_dict(book.duplicate(true)) != "":
			return "Day zero rejected."
		book.erase("chimes")
		return "" if farm.farm_from_dict(book) == "" and farm.chimes.is_empty() else "Old book failed.")

func test_guest_late_join_and_forgetting() -> String:
	var net := Lamp.Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		Lamp.Trip.stand(farm, ME, C.AT)
		Lamp.Trip.stand(farm, who, C.AT + Vector2.RIGHT * (2.01 + CoopWalkers.AREA_SLACK_M))
		var args := _args(farm)
		var before: Dictionary = farm.farm_to_dict()
		if net._ask(guest, ACTION, args).ok or farm.farm_to_dict() != before:
			return "Guest too far."
		Lamp.Trip.stand(farm, who, C.AT + Vector2.RIGHT * 2.01)
		FarmCommands.guest = true
		var pending: Array = net._send(guest, ACTION, args)
		FarmCommands.guest = false
		var local: Dictionary = net._host_end.commands.execute(ME, ACTION, args)
		if not net._both(func() -> bool: return not pending.is_empty()) or not local.ok or not pending[0].ok:
			return "Simultaneous tunes failed."
		net._host_sync.tick(1000000)
		if not net._both(func() -> bool: return guest.commands.state.chimes == farm.chimes) or farm.skill_xp("relationships", who) != 2:
			return "Guest missed credit."
		var late: Node = net._join()
		if late == null or late.commands.state.chimes != farm.chimes:
			return "Missed on join."
		guest.leave()
		if not net._both(func() -> bool: return who not in net._host_end.players):
			return "Still connected."
		farm._forget_a_guest(net._host_end.players)
		net._host_sync.tick(2000000)
		if who in farm.chimes.players or farm.chimes.total != 2 or not net._both(func() -> bool: return late.commands.state.chimes == farm.chimes):
			return "Lost the corner or kept a guest."
		return farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict()))))

func test_corner_steps_and_cost() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var town := hub.get_node("Town") as HullabalooTown
		var triangles := 0
		var surfaces := 0
		for piece: MeshInstance3D in town.get_node("Chimes").find_children("*", "MeshInstance3D", true, false):
			triangles += MoonKit.triangles(piece.mesh)
			surfaces += piece.mesh.get_surface_count()
		print("Chimes: %d triangles in %d surfaces" % [triangles, surfaces])
		if triangles > 4500 or triangles < 1000 or surfaces != 6 or town.band.size() != 5:
			return "Bad corner budget."
		var steps := [1, 5, 12, 24, 40]
		for i: int in 5:
			for total: int in [steps[i] - 1, steps[i]]:
				GameState.chimes = {"total": total, "players": {ME: {"count": total, "sets": 0}}}
				GameState.chimes_changed.emit()
				for j: int in 5:
					if town.band[j].visible != (total >= steps[j]):
						return "Wrong addition at %d." % total
				if town.musicians.text.is_empty() != (total < 40):
					return "Names at the wrong step."
		GameState.player_loadouts["player_4"] = {"name":"[Oops\n"}
		GameState.chimes.players = {ME: {"count": 1}, "player_2":{"count":3}, "player_3":{"count":4}, "player_4":{"count":32}}
		GameState.chimes_changed.emit()
		return "" if town.musicians.text.begins_with("Oops") and town.musicians.text.split("\n").size() == 3 else "Bad names.")

func test_site_and_camera() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var cells := await Town.new()._walkable(hub)
		if Town.new()._go_to(hub, "Chimes", cells) > C.REACH or not hub.has_node("Town/Chimes/Solid"):
			return "No way in."
		for x: float in [-1.22, 1.22]:
			for y: float in [-0.45, 0.77]:
				var p := C.AT + Vector2(x, -y)
				if p.length() >= HullabalooTown.ROAD_M.x or p.y > -1.2 or p.x <= 2.85:
					return "Over a way or the survey wall."
				for home: Array in HullabalooTown.HOMES:
					if p.distance_to(home[0]) < 2.5:
						return "Over a door."
		for id: String in hub.people:
			var rows := TownRounds.stops(id)
			var a := TownRounds.point(rows[0].at)
			for stop: Dictionary in rows:
				for pair: Array in stop.get("via", []) + [stop.at]:
					var b := TownRounds.point(pair)
					if a != b and C.AT.distance_to(Geometry2D.get_closest_point_to_segment(C.AT, a, b)) < 1.8:
						return "Blocked " + id
					a = b
		var click := hub.get_node("ChimeClick") as Clickable
		var view := Lamp.View.new()
		for other: Clickable in hub._verb_checks:
			if other != click and other.global_position.distance_to(click.global_position) < 2.5:
				return "Prompt too close to " + str(other.name)
		view._go(hub, C.AT + Vector2.UP * 1.4)
		await Town.new()._frames()
		hub._pad_pointer.clear_selection()
		if not view._ray(hub, click, click.global_position) or hub._keyboard_pick() != click or click not in hub._pad_pointer.usable_clickables():
			return "Prompt lost."
		hub._update_verb_prompt(click)
		var sign := hub.get_node("Town/Chimes/PlaySign") as Label3D
		if hub._verb_prompt.get_rect().grow(12).has_point(hub.camera.unproject_position(sign.global_position)):
			return "Prompt over the sign."
		return "")

func _open(hub: HullabalooHub) -> Node:
	Lamp.View.new()._go(hub, C.AT + Vector2.UP * 1.4)
	hub.get_node("ChimeClick").activate()
	return hub.get_node("ChimePanel")


func _tab(root: Window, shift: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_TAB
	event.physical_keycode = KEY_TAB
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event)


func test_shift_tab_moves_back_one() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var page := _open(hub)
		if page.keys.size() < 3:
			return "The chimes have nowhere to move."
		page.keys[1].grab_focus()
		_tab(hub.get_viewport(), true)
		if hub.get_viewport().gui_get_focus_owner() != page.keys[0]:
			return "Shift+Tab did not move back one."
		page.keys[1].grab_focus()
		_tab(hub.get_viewport(), false)
		if hub.get_viewport().gui_get_focus_owner() != page.keys[2]:
			return "Tab did not move forward one."
		return "")

func _hear(page: Node) -> String:
	var heard := ""
	for i: int in page.tune.length():
		page._process(1.0)
		heard += str(page.lit + 1)
	page._process(1.0)
	return heard

func _finish(page: Node) -> void:
	_hear(page)
	for digit: String in page.tune:
		page.tap(int(digit) - 1)

func test_silent_round_and_free_play() -> String:
	var mute := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)
	var problem: String = await Town.Wide.new()._shaped(Vector2i(1280, 720), func() -> String:
		return await Town.TextSize.new()._at(1.25, func() -> String: return await Town.new()._on(_silent)))
	AudioServer.set_bus_mute(0, mute)
	return problem

func _silent(hub: HullabalooHub, _left: Array[String]) -> String:
	var page := _open(hub)
	if _hear(page) != page.tune:
		return "Could not see the tune."
	var first := int(page.tune[0]) - 1
	page.keys[first].pressed.emit()
	page.tap(first)
	if page.played != page.tune.left(1) or not page.status.text.contains("Bonk"):
		return "Miss erased the marks."
	page.slower.pressed.emit()
	page.again.pressed.emit()
	if not page.slow or _hear(page) != page.tune or page.played.length() != 1:
		return "Slow replay lost the tune."
	for digit: String in page.tune.substr(1):
		page.tap(int(digit) - 1)
	for i: int in 2:
		_finish(page)
	if page.tune != "" or GameState.chimes.total != 3 or GameState.skill_xp("relationships", ME) != 9:
		return "No free play."
	var before := GameState.farm_to_dict()
	for i: int in 50:
		page.tap(i % 5)
	if before != GameState.farm_to_dict() or page.voices.size() != 4 or page.lit != 4:
		return "Free play cost something."
	var section := Lamp.new()._section("PLAY IT BACK", GameState, ME)
	if not section.rows[0].text.begins_with("3 tunes, 3 of 15"):
		return "Bad notebook tally."
	# The voices stop on their own when freed, so ask the page itself while they are alive.
	# A note is short and a slow machine can be past the last one, so sound one now.
	page.tap(0)
	var sounding: Array = page.voices.filter(func(voice: AudioStreamPlayer) -> bool: return voice.playing)
	if sounding.is_empty():
		return "Nothing was playing to stop."
	page._exit_tree()
	for voice: AudioStreamPlayer in sounding:
		if voice.playing:
			return "Still playing."
	await Town.new()._frames()
	var issue: String = Town.TextSize.new()._outside(page)
	Lamp.new()._button(page, JOY_BUTTON_B)
	await Town.new()._frames()
	return issue if is_instance_valid(page) == false else "B did not close the page."

signal answered(answer: Variant)

func test_resend_and_morning() -> String:
	var remote: Callable = FarmCommands.remote
	var problem := await Town.new()._on(_answers)
	FarmCommands.remote = remote
	FarmCommands.guest = false
	FarmCommands._waiting = false
	return problem

func _answers(hub: HullabalooHub, _left: Array[String]) -> String:
	var sent: Array[Array] = []
	FarmCommands.remote = func(_action: StringName, args: Array) -> Variant:
		sent.append(args)
		return await answered
	var page := _open(hub)
	FarmCommands.guest = true
	FarmCommands._waiting = true
	_finish(page)
	if sent or not page.retry.visible:
		return "Busy discarded the tune."
	FarmCommands._waiting = false
	page.retry.pressed.emit()
	var args: Array = sent[0]
	FarmCommands.guest = false
	if not FarmCommands.execute(ME, ACTION, args).ok:
		return "First send failed."
	FarmCommands.guest = true
	answered.emit(null)
	for why: String in [ZonePresence.NO_ANSWER, C.SAVED]:
		page.retry.pressed.emit()
		if sent.back() != args:
			return "Lost the finished notes."
		answered.emit({"ok":false, "reason":why})
	if page.retry.visible or page.tune.length() != 5 or GameState.chimes.total != 1:
		return "Resend looked like a failure."
	_finish(page)
	answered.emit({"ok":false, "reason":"Too far."})
	if not hub._hint.text.begins_with("Not saved."):
		return "Silent refusal."
	if hub.concert.receipt != "":
		return "Old receipt after a refusal."
	page.free()
	page = _open(hub)
	_finish(page)
	Lamp.View.new()._go(hub, Vector2.ZERO)
	page._process(0)
	if not page.is_queued_for_deletion():
		return "Moved away with the page open."
	page.free()
	page = _open(hub)
	GameClock.elapsed_days += 1
	page._process(0)
	if not page.is_queued_for_deletion() or not hub._hint.text.contains("waiting"):
		return "No word at day change."
	answered.emit({"ok":true, "xp":3})
	return "" if hub._hint.text.contains("yesterday") else "Lost the late answer."

func test_inputs_and_interruptions() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var page := _open(hub)
		_hear(page)
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = 0.9
		for i: int in 5:
			page._input(stick)
		if not page.keys[1].has_focus():
			return "Held stick moved more than once."
		var press := InputEventKey.new()
		press.pressed = true
		press.keycode = KEY_1 + int(page.tune[0]) - 1
		page.held[press.keycode] = true
		page._input(press)
		if page.played != "":
			return "Held key played."
		press.pressed = false
		page._input(press)
		press.pressed = true
		page._input(press)
		if page.played.length() != 1:
			return "Fresh key missed."
		var modal := Control.new()
		hub.add_child(modal)
		modal.add_to_group(QuestsUI.MODAL_GROUP)
		page._process(0)
		if not page.is_queued_for_deletion():
			return "Menu failed to close."
		modal.free()
		page.free()
		page = _open(hub)
		GameState.shuttle_trips[ME].ends_at -= 0.01
		page._process(0)
		if not page.is_queued_for_deletion():
			return "Flight changed."
		page.free()
		page = _open(hub)
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1
		page._process(0)
		return "" if page.is_queued_for_deletion() and hub._hint.text == C.NEW_DAY else "No new tunes at 06:00.")

func test_notebook_tally() -> String:
	return Lamp.new()._alone(func(farm: Node, _cmd: Node) -> String:
		var hint := "The Hullabaloo square. Three tunes a day."
		for case: Array in [[0, 0, false, hint], [1, 0, true, "1 tune, 1 of 15 titles, 0 days with all three."],
				[3, 1, true, "3 tunes, 3 of 15 titles, 1 day with all three."], [16, 2, true, "16 tunes, 15 of 15 titles, 2 days with all three."]]:
			farm.chimes = {"total": case[0], "players": {ME: {"count": case[0], "sets": case[1], "day": 3, "mask": 0}}} if case[0] else {}
			var row: Dictionary = Lamp.new()._section("PLAY IT BACK", farm, ME).rows[0]
			if row.found != case[2] or row.text != case[3]:
				return "Tally for %d tunes read %s." % [case[0], row]
		return "")

func _act(page: Node, action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	page._input(press)

func test_controller_accept_and_footer() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var page := _open(hub)
		_hear(page)
		page.keys[int(page.tune[0]) - 1].grab_focus()
		Lamp.new()._button(page, JOY_BUTTON_A)
		if page.played != page.tune.left(1):
			return "Accept did not play the focused bar."
		_act(page, &"ui_down")
		if not page.again.has_focus():
			return "Down did not reach the footer."
		_act(page, &"ui_right")
		if not page.slower.has_focus():
			return "Right did not move along the footer."
		_act(page, &"ui_left")
		Lamp.new()._button(page, JOY_BUTTON_A)
		if page.cursor != 0 or not page.status.text.begins_with("A listener hums"):
			return "Accept on the footer did not replay."
		_act(page, &"ui_up")
		return "" if page.keys[0].has_focus() else "Up did not return to the bars.")

func test_stick_held_at_open() -> String:
	var list := Pads.list
	Pads.list = func() -> Array[int]: return [0]
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 0.9
	Input.parse_input_event(stick)
	Input.flush_buffered_events()
	var problem: String = await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var page := _open(hub)
		for i: int in 3:
			page._input(stick)
		if not page.keys[0].has_focus():
			return "A stick held from the walk moved the focus."
		var rest := stick.duplicate()
		rest.axis_value = 0.0
		page._input(rest)
		page._input(stick)
		return "" if page.keys[1].has_focus() else "A fresh push did not move the focus.")
	var rest := stick.duplicate()
	rest.axis_value = 0.0
	Input.parse_input_event(rest)
	Input.flush_buffered_events()
	Pads.list = list
	return problem

func test_typing_note_blocks_the_page() -> String:
	var typing: bool = PlaytestNotes._closing
	var problem: String = await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var page := _open(hub)
		_hear(page)
		var digit := int(page.tune[0]) - 1
		PlaytestNotes._closing = true
		page.tap(digit)
		page.again.pressed.emit()
		page.slower.pressed.emit()
		page.retry.pressed.emit()
		var press := InputEventKey.new()
		press.pressed = true
		press.keycode = KEY_1 + digit
		page._input(press)
		if page.played != "" or page.cursor != -1 or page.slow or not hub.concert.draft.is_empty():
			return "The page acted while a note was being typed."
		PlaytestNotes._closing = false
		page.tap(digit)
		return "" if page.played.length() == 1 else "The page stayed deaf after the note.")
	PlaytestNotes._closing = typing
	return problem

func test_lost_and_load_with_a_reply_in_flight() -> String:
	var remote: Callable = FarmCommands.remote
	var problem := await Town.new()._on(_in_flight)
	FarmCommands.remote = remote
	FarmCommands.guest = false
	FarmCommands._waiting = false
	return problem

func _in_flight(hub: HullabalooHub, _left: Array[String]) -> String:
	var sent: Array[Array] = []
	FarmCommands.remote = func(_action: StringName, args: Array) -> Variant:
		sent.append(args)
		return await answered
	for reason: String in ["lost", "load"]:
		var page := _open(hub)
		FarmCommands.guest = true
		_finish(page)
		if sent.is_empty() or not hub.concert.waiting:
			return "Nothing in flight for " + reason
		if reason == "lost":
			# The page hears it. The scenes would go to the title over the tests.
			CoopSession.lost.disconnect(CoopScenes._on_lost)
			CoopSession.lost.emit()
			CoopSession.lost.connect(CoopScenes._on_lost)
		else:
			GameState.farm_loaded.emit()
		await Town.new()._frames(3)
		if is_instance_valid(page):
			return "Page survived " + reason
		answered.emit({"ok": true, "xp": 2})
		await Town.new()._frames()
		if (hub.concert == null) != (reason == "load") or (reason == "lost" and hub.concert.waiting):
			return "Late answer left the book wrong after " + reason
		FarmCommands.guest = false
		FarmCommands._waiting = false
		sent.clear()
		if reason == "lost":
			GameState.farm_loaded.emit()
	return ""
