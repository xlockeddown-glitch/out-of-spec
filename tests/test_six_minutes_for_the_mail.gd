extends RefCounted
## Six Minutes for the Mail (slice 1198): one gives the signal and one watches the ring, alone or with a
## friend, and a friend who goes home strands nobody.

const ID := MailDropQuest.ID
const HOST := GameState.HOST_PLAYER_ID
const Offers := preload("res://tests/test_load_offers.gd")
const Clock := preload("res://tests/test_frostline_clock.gd")
var keys := Clock.new()
var net := preload("res://tests/test_burrow_coop.gd").new()
var guide := preload("res://tests/test_quest_guide.gd").new()


func _inside(farm: Node, who: String, cell: Vector2i = QuietHouse.CELLS.philippa) -> void:
	keys._home(farm, who)
	var at: Vector3 = WalkArea.get_area(QuietHouse.ID).cell_to_world(cell)
	farm._walkers().out.erase(who)
	farm._walkers().in_area[who] = {"area": QuietHouse.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _outside(farm: Node, who: String, off: float = 0.0) -> void:
	farm.player_places.erase(who)
	farm._walkers().in_area.erase(who)
	farm._walkers().on_moon.erase(who)
	farm._walkers().out[who] = [MailDropQuest.RING_AT.x + off, 0.0, MailDropQuest.RING_AT.y, 0.0, 0.0]


func _solo(body: Callable) -> String:
	return keys._solo(func(farm: Node) -> String:
		var out: Dictionary = farm._walkers().out.duplicate(true)
		_ready_farm(farm)
		_inside(farm, HOST)
		var why: String = body.call(farm)
		farm._walkers().out = out
		return why)


func _ready_farm(farm: Node) -> void:
	Offers._before_silver(farm)
	farm.side_quests()


func test_the_numbers_come_from_the_flight() -> String:
	var tune := MailDropQuest.tune()
	if absf(0.5 * tune.gravity_m_s2 * pow(MailDropQuest.fall_s(), 2) - tune.height_m) > 0.5:
		return "The bag does not fall %s m in %d s." % [tune.height_m, MailDropQuest.fall_s()]
	if [MailDropQuest.fall_s(), MailDropQuest.carry(tune.slow_m_s), MailDropQuest.lead()] != [4, 40, 60]:
		return "The numbers changed: %s" % [[MailDropQuest.fall_s(), MailDropQuest.carry(tune.slow_m_s), MailDropQuest.lead()]]
	for need: Array in [["measured", "40 m"], ["lesson", "10 m"], ["lesson", "4 seconds"], ["numbers", "4 seconds"], ["numbers", "15 m"], ["faster", "15 m"], ["set", "60 m"], ["end_ring", "3 days"], ["end_daisy", "3 days"]]:
		if need[1] not in MailDropQuest.line(need[0]):
			return "%s does not say %s." % need
	for key: String in ["how_far", "hint_slow", "hint_one", "hint_number", "faster", "lesson", "numbers"]:
		if "60" in MailDropQuest.line(key):
			return "%s gives the answer away." % key
	# Every mode leaves a place to hit, and it never reaches the next flag.
	var mode := MinigameSettings.mode()
	var path := MinigameSettings.path
	MinigameSettings.path = "user://test_mail_drop.cfg"
	var why := ""
	for each: int in MinigameSettings.Mode.values():
		MinigameSettings.set_mode(each)
		if MailDropQuest.Flight.window() < 5.0 or MailDropQuest.Flight.window() >= 20.0:
			why = "Mode %d has a window of %s m." % [each, MailDropQuest.Flight.window()]
	MinigameSettings.set_mode(mode)
	MinigameSettings.path = path
	return why


## Alone, and from either end.
func test_alone_with_philippa() -> String:
	for radio: bool in [true, false]:
		var why := _solo(func(farm: Node) -> String:
			var paid := [farm.lab_xp, farm.credits, farm.quest_point_total(HOST)]
			_outside(farm, HOST)
			if farm.side_step(ID, "talk").ok:
				return "Started without Philippa."
			_inside(farm, HOST)
			if not farm.side_step(ID, "talk").ok:
				return "Philippa did not ask."
			var early: Dictionary = farm.side_step(ID, "open")
			if early.ok or early.line != MailDropQuest.line("need_eyes_alone") or farm.side_step(ID, "serve").ok:
				return "Nobody was watching: %s" % early
			if not radio:
				_outside(farm, HOST)
				var quiet: Dictionary = farm.side_step(ID, "open")
				if quiet.ok or quiet.line != MailDropQuest.line("need_radio_alone"):
					return "Nobody was on the radio: %s" % quiet
			var help: Dictionary = farm.side_step(ID, "play")
			if not help.ok or help.line != MailDropQuest.line("she_watches" if radio else "she_calls") or farm.side_step(ID, "play").ok:
				return "Philippa did not help: %s" % help
			if farm.side_answer(ID, MailDropQuest.FORWARD).ok or not farm.side_step(ID, "open").ok or farm.side_state[ID].stage != "first":
				return "The first bag did not fall."
			var row: Dictionary = farm.side_state[ID].duplicate()
			var broken: String = farm.farm_from_dict(Offers.new()._saved(farm))
			if radio:
				_inside(farm, HOST)
			else:
				_outside(farm, HOST)
			if broken != "" or farm.side_state[ID] != row:
				return "Lost the place on load. " + broken
			if farm.side_step(ID, "play").ok or farm.side_answer(ID, 60.0).ok:
				return "Skipped ahead."
			for wrong: Array in [[MailDropQuest.WIND, "hint_wind"], [MailDropQuest.LATE, "hint_late"]]:
				var issue := _miss(farm, wrong)
				if issue != "":
					return issue
			if not farm.side_answer(ID, MailDropQuest.FORWARD).ok or farm.side_state[ID].stage != "why":
				return "The reason was refused."
			for wrong: Array in [[40.0, "hint_slow"], [15.0, "hint_one"], [4.0, "hint_number"], [59.0, "hint_number"], [0.0, "hint_number"], [-7.0, "hint_number"]]:
				var issue := _miss(farm, wrong)
				if issue != "":
					return issue
			if farm.side_step(ID, "open").ok or not farm.side_answer(ID, 60.0).ok or farm.side_choose(ID, "daisy").ok:
				return "The distance was refused, or a step was skipped."
			if not farm.side_step(ID, "open").ok or farm.side_state[ID].stage != "landed":
				return "Philippa should still be helping at the second pass."
			var pick := "ring" if radio else "daisy"
			if farm.side_choose(ID, "gerald").ok or not farm.side_choose(ID, pick).ok or not QuestEngine.is_done(farm, ID):
				return "Could not paint the stones."
			return "" if [farm.lab_xp - 80, farm.credits, farm.quest_point_total(HOST) - 1] == paid else "Wrong pay.")
		if why != "":
			return ("At the radio: " if radio else "At the ring: ") + why
	return ""


func _miss(farm: Node, wrong: Array) -> String:
	var time := GameClock.elapsed_days
	var reply: Dictionary = farm.side_answer(ID, wrong[0])
	if reply.ok or reply.line != MailDropQuest.line(wrong[1]) or farm.side_answer(ID, wrong[0]).ok:
		return "Wrong hint for %s: %s" % [wrong[0], reply]
	if not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
		return "The same wrong answer should cost one hour once."
	var lines: Array = MailDropQuest.card(farm.side_state[ID]).lines
	var words := " ".join(lines)
	if farm.side_state[ID].stage == "why" and not ("4 seconds" in words and "15 m" in words):
		return "The hint took the place of the numbers."
	return "" if reply.line in lines else "The card forgot the hint."


## A miss stays on the ground for everybody: on the card at the ring, in a save and for a friend.
func test_a_miss_is_kept_for_the_watcher() -> String:
	var why := _solo(func(farm: Node) -> String:
		farm.side_state[ID].merge({"stage": "set", "found": 0, "value": 0.0}, true)
		if farm.side_answer(ID, MailDropQuest.MISSED + 30).ok:
			return "A bag fell without a signal."
		farm.side_state[ID].found = 1 << MailDropQuest.PHILIPPA
		for off: int in [30, -25, 30]:
			var time := GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, MailDropQuest.MISSED + off)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.stage != "set" or row.found != 1 << MailDropQuest.PHILIPPA or GameClock.elapsed_days != time:
				return "A miss should only be told: %s %s" % [reply, row]
			if MailDropQuest.sandbag(row) != off or MailDropQuest.miss_line(off) not in MailDropQuest.card(row, false).lines:
				return "The card at the ring does not tell of %s m." % off
			if (MailDropQuest.line("long" if off > 0 else "short") % str(absi(off))) != MailDropQuest.miss_line(off):
				return "The wrong side of the ring."
		for odd: float in [MailDropQuest.MISSED, MailDropQuest.MISSED + 0.5, MailDropQuest.MISSED + 900, 60.0, 30.0]:
			if farm.side_answer(ID, odd).ok:
				return "%s is no distance." % odd
		var broken: String = farm.farm_from_dict(Offers.new()._saved(farm))
		if broken != "" or MailDropQuest.sandbag(farm.side_state[ID]) != 30:
			return "The save lost the sandbag. " + broken
		_inside(farm, HOST)
		if not farm.side_step(ID, "open").ok or MailDropQuest.sandbag(farm.side_state[ID]) != 0:
			return "The sandbag should be gone when the mail is there."
		farm.side_state[ID].merge({"stage": "why", "found": 1 << MailDropQuest.PHILIPPA}, true)
		return "" if farm.side_answer(ID, 60.0).ok and MailDropQuest.sandbag(farm.side_state[ID]) == 0 else "The 60 m look like a miss.")
	if why != "":
		return why
	return net._play(func(farm: Node, guest: Node) -> String:
		_ready_farm(farm)
		_inside(farm, net._id(guest))
		_outside(farm, HOST)
		farm.side_state[ID].stage = "set"
		if not farm.side_step(ID, "serve").ok or not net._see([guest]):
			return "The host could not watch."
		var reply: Variant = net._ask(guest, &"side_answer", [ID, MailDropQuest.MISSED - 12])
		if not reply is Dictionary or not reply.ok or MailDropQuest.sandbag(farm.side_state[ID]) != -12:
			return "The host at the ring never heard of the guest's miss: %s" % reply
		return "" if net._see([guest]) and MailDropQuest.sandbag(guest.commands.state.side_state[ID]) == -12 else "The guest does not see the sandbag.")


func test_an_old_save_gets_an_empty_row() -> String:
	return _solo(func(farm: Node) -> String:
		var save: Dictionary = Offers.new()._saved(farm)
		save.side_state.erase(ID)
		save.quest_state.erase(ID)
		save.quests_known.erase(ID)
		var why: String = farm.farm_from_dict(save)
		return "" if why == "" and farm.side_state[ID] == SideCase.EMPTY else "Old save failed. " + why)


func test_two_players_share_the_work() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_ready_farm(farm)
		var who: String = net._id(guest)
		_inside(farm, HOST)
		_outside(farm, who)
		if not farm.side_step(ID, "talk").ok:
			return "Philippa did not ask."
		for pass_no: int in 2:
			var lonely: Dictionary = farm.side_step(ID, "open")
			if lonely.ok or lonely.line != MailDropQuest.line("need_eyes"):
				return "The signal worked without anybody at the ring: %s" % lonely
			if not net._see([guest]):
				return "The guest never saw the quest."
			var reply: Variant = net._ask(guest, &"side_step", [ID, "serve"])
			if not reply is Dictionary or not reply.ok or not MailDropQuest.is_watched(farm):
				return "The guest could not watch: %s" % reply
			if not farm.side_step(ID, "open").ok or MailDropQuest.is_watched(farm):
				return "The host's signal did not count."
			if pass_no == 1:
				break
			if not net._see([guest]):
				return "The guest never saw the bag fall."
			if farm.side_answer(ID, MailDropQuest.FORWARD).ok:
				return "Explained a distance that nobody measured."
			reply = net._ask(guest, &"side_read", [ID, MailDropQuest.MEASURED])
			if not reply is Dictionary or not reply.ok:
				return "The guest could not measure: %s" % reply
			reply = net._ask(guest, &"side_answer", [ID, MailDropQuest.FORWARD])
			if not reply is Dictionary or not reply.ok or farm.side_answer(ID, MailDropQuest.FORWARD).line != MailDropQuest.line("lesson"):
				return "The late answer should hear the same news: %s" % reply
			if not farm.side_answer(ID, 60.0).ok:
				return "The distance was refused."
		if not net._see([guest]):
			return "The guest never saw the mail."
		var reply: Variant = net._ask(guest, &"side_choose", [ID, "daisy"])
		if not reply is Dictionary or not reply.ok:
			return "The guest could not choose: %s" % reply
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == farm.side_state[ID]):
			return "The guest never heard of the ending."
		return "" if QuestEngine.is_done(guest.commands.state, ID) else "The guest missed the ending.")


func test_a_friend_who_leaves_strands_nobody() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_ready_farm(farm)
		var who: String = net._id(guest)
		_inside(farm, HOST)
		_outside(farm, who)
		if not farm.side_step(ID, "talk").ok or not farm.side_step(ID, "serve", who).ok:
			return "The two did not get going."
		_outside(farm, who, 9.0)
		var reply: Dictionary = farm.side_step(ID, "open")
		if reply.ok or reply.line != MailDropQuest.line("unwatched"):
			return "Nobody was at the ring: %s" % reply
		MailDropQuest.clear_watch(farm)
		if farm.side_state[ID].found != 0 or farm.side_step(ID, "open").line != MailDropQuest.line("need_eyes"):
			return "The ring is still taken after the guest walked off."
		if not net._see([guest]) or guest.commands.state.side_state[ID].found != 0:
			return "The guest never heard that the ring is free."
		_outside(farm, who)
		if not farm.side_step(ID, "serve", who).ok:
			return "The guest could not watch again."
		guest.leave()
		CoopSession.players.erase(who)
		if MailDropQuest.is_watched(farm):
			return "A friend who went home is still watching."
		MailDropQuest.clear_watch(farm)
		if farm.side_state[ID].found != 0 or farm.side_step(ID, "open").line != MailDropQuest.line("need_eyes_alone"):
			return "The ring is still taken after the guest went home."
		if not farm.side_step(ID, "play").ok or not farm.side_step(ID, "open").ok:
			return "Philippa could not take over."
		return "" if farm.side_answer(ID, MailDropQuest.FORWARD).ok else "Could not go on alone.")


## Nothing is kept about who watched, so a load frees the ring.
func test_a_load_frees_the_ring() -> String:
	return _solo(func(farm: Node) -> String:
		for stage: String in ["asked", "set"]:
			farm.side_state[ID].merge({"stage": stage, "found": 0}, true)
			_outside(farm, HOST)
			if not farm.side_step(ID, "serve").ok:
				return "Could not watch at '%s'." % stage
			MailDropQuest.clear_watch(farm)
			if farm.side_state[ID].found != 1 << MailDropQuest.PLAYER:
				return "The ring was taken from somebody who is still there."
			var why: String = farm.farm_from_dict(Offers.new()._saved(farm))
			if why != "" or farm.side_state[ID].found != 1 << MailDropQuest.PLAYER:
				return "The save was not from the moment when somebody watched. " + why
			MailDropQuest._watcher = ""
			MailDropQuest.clear_watch(farm)
			if farm.side_state[ID].found != 0:
				return "Somebody from before the load still watches at '%s'." % stage
		return "")


## A friend left between the first bag and the tape measure.
func test_philippa_measures_too() -> String:
	return _solo(func(farm: Node) -> String:
		farm.side_state[ID].merge({"stage": "first", "found": 0}, true)
		if farm.side_read(ID, MailDropQuest.MEASURED).ok or not farm.side_step(ID, "play").ok:
			return "Philippa did not say what she saw."
		if not farm.side_answer(ID, MailDropQuest.FORWARD).ok:
			return "What she saw does not count as measured."
		farm.side_state[ID].stage = "first"
		farm.side_state[ID].found = 0
		_outside(farm, HOST)
		return "" if farm.side_read(ID, MailDropQuest.MEASURED).ok and farm.side_answer(ID, MailDropQuest.FORWARD).ok else "Could not measure at the ring.")


func test_only_from_the_right_place() -> String:
	return _solo(func(farm: Node) -> String:
		var tasks := {"": [&"side_step", "talk"], "asked": [&"side_step", "play"], "first": [&"side_step", "play"], "why": [&"side_answer", 60.0],
			"set": [&"side_step", "play"], "landed": [&"side_choose", "ring"]}
		for stage: String in tasks:
			farm.side_state[ID].merge({"stage": stage, "found": 0}, true)
			var task: Array = tasks[stage]
			for spot: String in ["far", "room", "camp", "travel", "garden"]:
				_inside(farm, HOST)
				match spot:
					"far": _outside(farm, HOST, 9.0)
					"room": farm._walkers().in_area[HOST].pose[0] += 8.0
					"camp":
						farm._campers[HOST] = true
						farm._beds().in_bed.append(HOST)
					"travel": farm._in_transit[HOST] = 1
					"garden": GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 14.0)
				var before: Dictionary = farm.side_state[ID].duplicate()
				var reply: Dictionary = farm.call(task[0], ID, task[1])
				farm._campers.erase(HOST)
				farm._beds().in_bed.erase(HOST)
				farm._in_transit.erase(HOST)
				GameClock.elapsed_days = 5.0
				if reply.ok or farm.side_state[ID] != before:
					return "'%s' worked from: %s" % [stage, spot]
			_inside(farm, HOST)
			if not farm.call(task[0], ID, task[1]).ok:
				return "Refused in the right place at '%s'." % stage
		return "")


func test_the_mail_keeps_coming() -> String:
	var row := {"stage": "kept", "pick": "ring", "wait_until": 7.0}
	var every: int = MailDropQuest.tune().every_days
	var lines := []
	for day: int in range(7, 7 + every * MailDropQuest.GLANCES):
		if MailDropQuest.mail_in_ring(row, day) != ((day - 7) % every == 0):
			return "Wrong mail day: %d" % day
		if MailDropQuest.mail_in_ring(row, day):
			lines.append(MailDropQuest.mail_line(row, day))
		elif MailDropQuest.mail_line(row, day) != MailDropQuest.line("no_mail"):
			return "Mail on a day without mail."
	return "" if lines == [MailDropQuest.line("mail_0"), MailDropQuest.line("mail_1"), MailDropQuest.line("mail_2")] else "The bags repeat: %s" % [lines]


func _screen(body: Callable) -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var held := [root.size, root.content_scale_size, root.content_scale_aspect, Controls.last_device]
	var why: String = await body.call(root)
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	Controls.last_device = held[3]
	return why


func _in_lounge(body: Callable) -> String:
	return await _screen(func(root: Window) -> String:
		root.size = Vector2i(1280, 720)  # Without a window the screen has no size, and no mouse can reach a key.
		GameSettings.fill(root)
		var yard := Clock.Yard.new()
		var saved := SaveGame.snapshot()
		var why := await yard._held(func() -> String:
			GameClock.elapsed_days = 5.25
			GameState.side_state = SideCase.clean()
			GameState.quest_state.erase(ID)
			_ready_farm(GameState)
			var scene := yard._scene(QuietHouse.ID, QuietHouse.CELLS.philippa)
			_inside(GameState, HOST)
			await keys._physics()
			var issue: String = await body.call(scene, root)
			scene.free()
			CoopWalkers.forget()
			return issue)
		return why + SaveGame.restore(saved))


func _open(scene: Node) -> SideCardUI:
	var room := scene.find_child("QuietHouseRoom", true, false) as QuietHouseRoom
	room.visit()
	await keys._frames()
	var page := keys._page(scene)
	if page:
		page._hold_until = 0
	return page


func test_philippas_other_talk_stays_near() -> String:
	return await _in_lounge(func(scene: Node, _root: Window) -> String:
		var page := await _open(scene)
		if page == null or page.quest != ID:
			return "Philippa did not ask about the mail."
		if await keys._use_button(page, MailDropQuest.line("older"), "keyboard") != "":
			return "No way to her other talk."
		await keys._frames()
		page = keys._page(scene)
		if page == null or page.quest != SilverBowlQuest.ID:
			return "Her soup did not follow."
		page.free()
		GameState.side_state[ID].stage = "landed"
		if not GameState.side_choose(ID, "ring").ok:
			return "Could not finish."
		page = await _open(scene)
		if page == null or page.quest != SilverBowlQuest.ID:
			return "The soup should come first after the mail."
		return "")


## The signal in the lounge, with each way to press a key.
func test_say_now_on_every_device() -> String:
	for mode: String in ["mouse", "keyboard", "pad"]:
		var why := await _in_lounge(func(scene: Node, _root: Window) -> String:
			GameState.side_state[ID].merge({"stage": "set", "found": 1 << MailDropQuest.PHILIPPA}, true)
			var page := await _open(scene)
			var flight: MailDropQuest.Flight = page.flight
			flight.set_process(false)
			for off: int in [-30, 30, 0]:
				flight.at = -MailDropQuest.lead() + off
				var issue := await keys._use_button(page, MailDropQuest.line("now"), mode)
				if issue != "" or flight.fell != 0.0:
					return "The bag did not drop: %s %s %s %s" % [issue, flight.fell, flight.flying, page._said]
				var time := GameClock.elapsed_days
				for i: int in 41:
					if flight.fell >= 0.0:
						flight._process(0.1)
				await keys._frames()
				if off != 0:
					if GameState.side_state[ID].stage != "set" or GameClock.elapsed_days - time > 0.5 / 24.0:
						return "A miss should cost nothing."
					if page._shell.note.text != PlayerText.glue(MailDropQuest.line("long" if off > 0 else "short") % "30"):
						return "The miss was not explained: " + page._shell.note.text
					if MailDropQuest.sandbag(GameState.side_state[ID]) != off:
						return "Nobody at the ring hears of the miss."
			return "" if GameState.side_state[ID].stage == "landed" else "The bag in the ring did not count.")
		if why != "":
			return mode + ": " + why
	return ""


func test_mini_games_off_and_calm() -> String:
	return await _in_lounge(func(scene: Node, _root: Window) -> String:
		var path := MinigameSettings.path
		var mode := MinigameSettings.mode()
		MinigameSettings.path = "user://test_mail_drop.cfg"
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		GameState.side_state[ID].merge({"stage": "set", "found": 1 << MailDropQuest.PHILIPPA}, true)
		var page := await _open(scene)
		page.flight.set_process(false)
		page.flight.at = -100.0
		await page._send(&"side_step", "open")
		for i: int in 41:
			if page.flight.fell >= 0.0:
				page.flight._process(0.1)
		await keys._frames()
		MinigameSettings.set_mode(mode)
		MinigameSettings.path = path
		return "" if GameState.side_state[ID].stage == "landed" else "One press should do with the mini-games off.")


func test_pages_fit_and_tell_their_cost() -> String:
	var why := await _in_lounge(func(scene: Node, root: Window) -> String:
		for view_no: int in 4:
			var size: Vector2i = [Vector2i(1280, 720), Vector2i(844, 390)][view_no % 2]
			if view_no == 2:
				_friend_comes()
			root.size = size
			GameSettings.fill(root)
			for row: Array in [["", 0, 0], ["asked", 0, 0], ["asked", 64, 0], ["asked", 32, 0], ["first", 0, 0], ["first", 65, 0], ["first", 193, MailDropQuest.WIND], ["first", 193, MailDropQuest.LATE],
					["why", 0, 0], ["why", 128, 40], ["why", 128, 4], ["why", 128, -7], ["why", 128, 15], ["set", 0, 0], ["set", 0, 30], ["set", 32, 0], ["set", 32, -30], ["set", 64, 0], ["set", 64, 30], ["landed", 0, 0]]:
				for inside: bool in [true, false]:
					if (row[0] == "" and not inside) or (view_no < 2 and row[1] == 32):
						continue
					if row[1] == 32:
						_watch_as("friend")
					GameState.side_state[ID].merge({"stage": row[0], "found": row[1], "value": float(row[2]), "pick": ""}, true)
					GameState.side_changed.emit()
					MailDropQuest.open(scene, inside, (func() -> void: pass) if inside else Callable())
					await keys._frames()
					await keys._frames()
					var page := keys._page(scene)
					if page == null:
						return "No page for %s." % [row]
					var card: Dictionary = page.words(GameState.side_state[ID])
					if row[1] == 32 and GameState.side_state[ID].found != 32:
						return "The friend should still be watching."
					var view := page.get_viewport().get_visible_rect()
					var issue := ""
					for stop: Control in page._stops:
						if stop.is_visible_in_tree() and (stop.size.x < 48 or stop.size.y < 48 or not view.grow(1).encloses(stop.get_global_rect())):
							issue = "%s is too small or outside at %s: %s" % [stop.get("text"), size, stop.get_global_rect()]
					if page._scroll.get_v_scroll_bar().visible:
						issue = "%s (inside %s) scrolls at %s." % [row, inside, size]
					if not page.flight.clip_contents:
						issue = "The hills run over the words."
					if card.cost != (row[0] == "why" or row[0] == "first" and row[1] & 1 != 0):
						issue = "Wrong word about the cost at %s." % [row]
					page.free()
					if issue != "":
						return issue
		return "")
	_friend_goes()
	return why


func _friend_comes() -> void:
	CoopSession.players.assign([HOST, "friend"])
	CoopWalkers._heard_at["friend"] = Time.get_ticks_msec() + 120000


func _friend_goes() -> void:
	CoopSession.players.erase("friend")
	for book: Dictionary in [CoopWalkers.out, CoopWalkers.in_area, CoopWalkers._heard_at]:
		book.erase("friend")


func _watch_as(who: String) -> void:
	_outside(GameState, who)
	MailDropQuest._watcher = who
	MailDropQuest._last_farm = GameState.get_instance_id()


## In the lounge: the friend at the ring walks off or goes home while the signal is being given.
func test_the_lounge_knows_who_watches() -> String:
	var why := await _in_lounge(func(scene: Node, _root: Window) -> String:
		for leaves: String in ["walks off", "disconnects"]:
			_friend_comes()
			_outside(GameState, "friend")
			GameState.side_state[ID].merge({"stage": "set", "found": 0}, true)
			if not GameState.side_step(ID, "serve", "friend").ok:
				return "The friend could not watch."
			var page := await _open(scene)
			var flight: MailDropQuest.Flight = page.flight
			if PlayerText.glue(MailDropQuest.line("friend_watches")) not in page._said or not flight.flying:
				return "The page does not know that the friend watches: %s" % [page._said]
			flight.say_now()
			page._shell.note.text = PlayerText.glue(MailDropQuest.line("falling"))
			if leaves == "walks off":
				_outside(GameState, "friend", 9.0)
			else:
				_friend_goes()
			await keys._frames()
			page._look_around()
			var left := "need_eyes" if leaves == "walks off" else "need_eyes_alone"
			if GameState.side_state[ID].found != 0 or flight.flying or flight.fell >= 0.0 or page._said[-1] != PlayerText.glue(MailDropQuest.line(left)):
				return "When the friend %s the page still says: %s" % [leaves, page._said]
			if page._shell.note.text != "":
				return "The note still talks about a bag in the air."
			page._hold_until = 0
			var issue: String = await keys._use_button(page, MailDropQuest.line("ask_eyes"), "pad")
			if issue != "" or not flight.flying:
				return "Philippa could not take over when the friend %s. %s" % [leaves, issue]
			page.free()
		return "")
	_friend_goes()
	return why


## Philippa goes to the winter garden once a week, also while her page is open.
func test_the_page_waits_while_she_is_in_the_garden() -> String:
	return await _in_lounge(func(scene: Node, _root: Window) -> String:
		GameState.side_state[ID].merge({"stage": "set", "found": 1 << MailDropQuest.PHILIPPA}, true)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 13.9)
		var page := await _open(scene)
		if not page.flight.flying:
			return "She should be helping before two o'clock."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 14.1)
		page._look_around()
		if page.flight.visible or page.flight.flying or not page._actions.get_children().is_empty() \
				or page._said != [PlayerText.glue(WatchesQuest.line("away")), PlayerText.glue(MailDropQuest.line("back_soon"))]:
			return "The page does not say that she is out: %s" % [page._said]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 15.1)
		page._look_around()
		return "" if page.flight.visible and page.flight.flying else "She did not come back to the radio.")


## News in the last moment holds the keys for a while, but the bag still counts.
func test_a_hit_counts_right_after_news() -> String:
	return await _in_lounge(func(scene: Node, _root: Window) -> String:
		GameState.side_state[ID].merge({"stage": "set", "found": 1 << MailDropQuest.PHILIPPA}, true)
		var page := await _open(scene)
		page._hold_until = Time.get_ticks_msec() + 450
		page.flight.landed.emit(0)
		await keys._frames()
		return "" if GameState.side_state[ID].stage == "landed" else "The bag in the ring was lost.")


## The answer to another press is still on its way when the bag lands.
func test_a_landing_waits_for_the_other_answer() -> String:
	return await _in_lounge(func(scene: Node, _root: Window) -> String:
		GameState.side_state[ID].merge({"stage": "set", "found": 1 << MailDropQuest.PHILIPPA}, true)
		var page := await _open(scene)
		for off: int in [-30, 0]:
			page._busy = true
			page.flight.landed.emit(off)
			await keys._frames()
			if GameState.side_state[ID].stage != "set" or GameState.side_state[ID].value != 0.0:
				return "It did not wait."
			page._busy = false
			await keys._frames()
			if off != 0:
				if MailDropQuest.sandbag(GameState.side_state[ID]) != off:
					return "The miss was lost."
				GameState.side_state[ID].value = 0.0
		return "" if GameState.side_state[ID].stage == "landed" else "The bag in the ring was lost.")


## At the ring: a watcher, a friend beside them and a player who is alone each read their own words.
func test_the_ring_knows_who_watches() -> String:
	var why := await guide._on_farm(func(scene: Node, _guide: QuestGuide) -> String:
		_ready_farm(GameState)
		GameState.side_state[ID].stage = "asked"
		GameState.side_changed.emit()
		await guide._walk_to(scene, MailDropQuest.RING_AT)
		await guide._settle()
		var page := await _at_ring(scene)
		if page == null or page._said[-1] != PlayerText.glue(MailDropQuest.line("need_radio_alone")) or _keys(page) != ["play"]:
			return "A player alone is told: %s" % [page._said if page else []]
		page.free()
		_friend_comes()
		page = await _at_ring(scene)
		if page._said[-1] != PlayerText.glue(MailDropQuest.line("need_radio")) or _keys(page) != ["serve", "play"]:
			return "With a friend the ring says: %s" % [page._said]
		page._hold_until = 0
		var issue: String = await keys._use_button(page, MailDropQuest.line("watch"), "keyboard")
		if issue != "" or not MailDropQuest.is_watched(GameState) or page._said[-1] != PlayerText.glue(MailDropQuest.line("watching")):
			return "The watcher is told: %s %s" % [page._said, issue]
		page.free()
		page = await _at_ring(scene)
		if page._said[-1] != PlayerText.glue(MailDropQuest.line("watching")):
			return "After opening the page again the watcher is told: %s" % [page._said]
		CoopSession.players.erase("friend")
		page._look_around()
		if page._said[-1] != PlayerText.glue(MailDropQuest.line("need_radio_alone")) or _keys(page) != ["play"]:
			return "The watcher whose friend went home is told: %s" % [page._said]
		page.free()
		_friend_comes()
		await guide._walk_to(scene, MailDropQuest.RING_AT + Vector2(0, 6))
		await guide._settle()
		if GameState.side_state[ID].found != 0:
			return "The ring is still taken after the watcher walked off."
		_outside(GameState, "friend")
		if not GameState.side_step(ID, "serve", "friend").ok:
			return "The friend could not watch."
		await guide._walk_to(scene, MailDropQuest.RING_AT)
		await guide._settle()
		page = await _at_ring(scene)
		if page._said[-1] != PlayerText.glue(MailDropQuest.line("friend_there")) or _keys(page) != ["play"]:
			return "Beside the watcher a friend is told: %s" % [page._said]
		page.free()
		return "")
	_friend_goes()
	return why


func _at_ring(scene: Node) -> SideCardUI:
	scene._use_mail()
	await keys._frames()
	return keys._page(scene)


func _keys(page: SideCardUI) -> Array:
	return page.describe.call(GameState.side_state[ID]).choices.keys()


## The sandbag lies past the ring or short of it, falls when it is new, and a guest's mail comes and goes at six.
func test_sandbags_and_a_guests_morning() -> String:
	return await guide._on_farm(func(scene: Node, _guide: QuestGuide) -> String:
		_ready_farm(GameState)
		var ring := scene.find_child("MailRing", true, false) as MailRing
		var middle := ClaimPatch.ground(MailDropQuest.RING_AT)
		for step: Array in [["asked", 0, 0], ["first", 0, 1], ["why", 0, 0], ["set", 0, 0], ["set", -30, -1], ["set", 45, 1], ["landed", 45, 0]]:
			ring._fall = null
			GameState.side_state[ID].merge({"stage": step[0], "value": float(step[1])}, true)
			GameState.side_changed.emit()
			if ring._sack.visible != (step[2] != 0):
				return "Wrong sandbag at %s." % [step]
			if step[2] == 0:
				continue
			if ring.is_dropping() == GameSettings.reduced_effects():
				return "The sandbag did not fall at %s." % [step]
			if ring._fall:
				ring._fall.custom_step(3.0)
			var way := Vector2(ring._sack.position.x - middle.x, ring._sack.position.z - middle.z).dot(MailRing.ALONG)
			if signf(way) != step[2] or absf(way) < 1.8 or absf(way) > 4.0:
				return "The sandbag lies %s m along at %s." % [way, step]
		ring._loaded()
		var day_one := GameClock.elapsed_days
		GameState.side_state[ID].merge({"stage": "kept", "pick": "ring", "wait_until": float(GameClock.get_day_index())}, true)
		GameState.side_changed.emit()
		if not ring._bag.visible:
			return "No mail on the first day."
		for days: int in [1, MailDropQuest.tune().every_days]:
			GameClock.elapsed_days = day_one + days
			GameClock.guest_time_shown.emit()
			if ring._bag.visible != (days != 1):
				return "A guest sees the wrong mail after %s days." % days
		return "")


## On the farm: the ring appears, can be used on foot, and never hides the front door.
func test_the_ring_on_the_farm() -> String:
	return await guide._on_farm(func(scene: Node, _guide: QuestGuide) -> String:
		_ready_farm(GameState)
		var ring := scene.find_child("MailRing", true, false) as MailRing
		if ring == null or ring.visible:
			return "The stones should wait for Philippa."
		await guide._walk_to(scene, MailDropQuest.RING_AT)
		await guide._settle()
		if scene.verb_target().has("mail"):
			return "A prompt before the quest."
		GameState.side_state[ID].stage = "asked"
		GameState.side_changed.emit()
		await guide._settle()
		if not ring.visible or ring._bag.visible or not scene.verb_target().has("mail"):
			return "No ring to use: %s" % scene.verb_target()
		scene._use_mail()
		await keys._frames()
		var page := keys._page(scene)
		if page == null or page.quest != ID or page.inside:
			return "The ring did not open."
		page.free()
		GameState.side_state[ID].stage = "set"
		GameState.side_changed.emit()
		GameState.side_state[ID].stage = "landed"
		GameState.side_changed.emit()
		if not ring._bag.visible or ring.is_dropping() == GameSettings.reduced_effects():
			return "The mail did not come down."
		GameState.side_state[ID].merge({"stage": "kept", "pick": "daisy", "wait_until": float(GameClock.get_day_index())}, true)
		GameState.quest_state[ID].steps_done = MailDropQuest.STAGES.duplicate()
		GameState.side_quests()
		GameState.side_changed.emit()
		await guide._settle()
		if ring._look != "daisy" or ring._stones.get_child_count() != MailRing.PETALS + 1 or not ring._bag.visible or not scene.verb_target().has("mail"):
			return "The daisy or its mailbag is missing."
		var middle := ClaimPatch.ground(MailDropQuest.RING_AT)
		for petal: Node3D in ring._stones.get_children():
			var out := (petal.global_position - middle) * Vector3(1, 0, 1)
			if out.length() > 0.1 and absf(petal.global_basis.x.normalized().dot(out.normalized())) < 0.98:
				return "A petal lies across the flower."
		var sign: Node3D = ring.get_node("Sign")
		if (-sign.global_basis.z).dot(Vector3(1, 0, 1).normalized()) < 0.98:
			return "The sign shows its back."
		GameClock.elapsed_days += 1.0
		GameClock.day_started.emit(GameClock.get_day_index())
		await guide._settle()
		if ring._bag.visible or scene.verb_target().has("mail"):
			return "Yesterday's mail is still there."
		GameState.side_state[ID].merge({"stage": "asked", "pick": ""}, true)
		await guide._walk_to(scene, QuietCase.DOOR_AT)
		await guide._settle()
		return "" if not scene.verb_target().has("mail") else "The ring hides the front door.")
