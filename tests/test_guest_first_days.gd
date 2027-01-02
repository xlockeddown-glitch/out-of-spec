extends "res://tests/coop_farm.gd"
## Slice 1071: a guest who joins a farm later on has first days of their own. The host writes down
## the day they came, and the phone, the first-days sheet and the welcome go by it.

const Guide: GDScript = preload("res://tests/test_quest_guide.gd")
const Now: GDScript = preload("res://tests/test_what_now.gd")
const Damage: GDScript = preload("res://tests/test_save_damage.gd")
const Text: GDScript = preload("res://tests/test_text_size.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
const TOLD: String = "user://test_guest_welcome.cfg"
const SEEN: String = "user://test_guest_first_days.cfg"


## A day of the host's clock, which the guests' clocks follow.
func _day(day: int) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 8.0)
	_days.clear()


func _leave(farm: GameStateScript, guest: Node) -> bool:
	var who: String = guest.commands.state.local_player_id
	guest.leave()
	return _both(func() -> bool: return not who in _host_end.players and farm != null)


func _join_as(key: String) -> Node:
	var end: Node = _session()
	if key != "":
		end.profile._key = key
	var sync: Node = _watch(end)
	end.join(LOCAL, _host_end.port())
	return end if _both(func() -> bool: return sync.has_farm()) else null


func test_the_host_keeps_the_day_a_guest_first_came() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		for side: GameStateScript in [farm, guest.commands.state]:
			if side.action_count(FirstDays.JOINED, who) != 7 or not FirstDays.is_newcomer(side, who):
				return "The guest came on day 7, but it is kept as %s." % side.action_count(FirstDays.JOINED, who)
			if side.action_counts.get(HOST, {}).has(FirstDays.JOINED) or FirstDays.is_new(side, HOST):
				return "The host counts as new on day 7."
		# Away and back again, and through a save: still the first time.
		var key: String = guest.profile.card()["key"]
		if not _leave(farm, guest):
			return "The guest did not leave."
		_day(12)
		var copy: GameStateScript = GameStateScript.new()
		copy.build_registry()
		var err: String = copy.farm_from_dict(farm.farm_to_dict())
		var saved: int = copy.action_count(FirstDays.JOINED, who)
		copy.free()
		if err != "" or saved != 7:
			return "The save keeps day %s: '%s'." % [saved, err]
		var back: Node = _join_as(key)
		if back == null or back.commands.state.local_player_id != who:
			return "The same guest did not get back in."
		for side: GameStateScript in [farm, back.commands.state]:
			if side.action_count(FirstDays.JOINED, who) != 7 or FirstDays.is_new(side, who):
				return "Coming back on day 12 started the first days again."
		return "")


func test_a_known_guest_of_an_old_save_is_not_new_but_a_new_name_is() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var key: String = guest.profile.card()["key"]
		if not _leave(farm, guest):
			return "The guest did not leave."
		# An older save knows the guest and has no day for them.
		farm.action_counts[who].erase(FirstDays.JOINED)
		_day(20)
		var back: Node = _join_as(key)
		if back == null or back.commands.state.local_player_id != who:
			return "The same guest did not get back in."
		if farm.action_counts.get(who, {}).has(FirstDays.JOINED) or FirstDays.is_new(back.commands.state, who):
			return "A guest the farm already knew counts as new."
		var other: Node = _join_as("")
		if other == null:
			return "A second guest did not get in."
		var newer: String = other.commands.state.local_player_id
		if other.commands.state.action_count(FirstDays.JOINED, newer) != 20 or not FirstDays.is_new(other.commands.state, newer):
			return "A new name on an old farm should count as new."
		# The other guest hears it too, with the next send, and it goes when the farm forgets them.
		_host_sync.send_farm()
		if not _both(func() -> bool: return back.commands.state.action_count(FirstDays.JOINED, newer) == 20):
			return "The first guest did not hear of it."
		farm._forget_a_guest([HOST, who])
		return "A forgotten guest left a day behind." if farm.action_counts.has(newer) else "")


func test_the_first_days_are_as_long_for_a_guest_as_for_a_farm() -> String:
	return await _as_guest(20, func(_layer: CanvasLayer) -> String:
		var got: Array = []
		for day: int in [1, 4, 5, 19, 20, 23, 24]:
			_day(day)
			got.append([FirstDays.is_new(GameState, HOST), FirstDays.is_new(GameState, GUEST), FirstDays.is_newcomer(GameState, GUEST)])
		var want: Array = [[true, true, false], [true, true, false], [false, false, false], [false, false, false],
			[false, true, true], [false, true, true], [false, false, false]]
		return "" if got == want else "Host new, guest new, newcomer: %s" % [got])


## Late farms, worn and well along. A guest who has just come gets a thing to do that is open and
## in their reach. The host chooses for themselves by now.
func test_the_phone_names_a_thing_a_new_guest_can_do_on_a_late_farm() -> String:
	var filled: Dictionary = Damage.new()._filled()
	return await Now.new()._farm_phone(func(_keys: RefCounted, hud: FieldPhoneHUD) -> String:
		var guest: bool = FarmCommands.guest
		var problem: String = ""
		for old: bool in [false, true]:
			if old:
				# The day this save is from; its sand castles hold it to that.
				_day(7)
				problem = GameState.farm_from_dict(filled)
				# This one has an opening quest left that waits for a probe that is out of service.
				if problem == "" and GameState.quest_state.get("read_the_probe", {}).get("done", 0) >= 0:
					problem = "read_the_probe is not open here any more."
				GameState.plantings.clear()  # A ripe crop would lead (slice 1270).
			else:
				for id: String in DataManager.get_value(QuestGuide.TABLE, "opening", []):
					GameState.quest_state[id] = Guide.new()._entry()
					GameState.quest_state[id].done = 2
			if problem == "":
				_day(60)  # Through day 40 the phone names an idea for everyone (slice 1141).
				GameState.action_counts[GUEST] = {}
				FirstDays.note_joined(GameState, GUEST)
				GameState.ensure_player_rover(GUEST)
				GameState.player_places.erase(GUEST)  # A new guest starts at the farm.
				CoopWalkers.out[GUEST] = CoopWalkers.out[HOST]
				GameState.local_player_id = HOST
				hud._process(2.0)
				if not hud.early_idea().is_empty():
					return "The host's first days came back: %s" % hud.early_idea()
				GameState.local_player_id = GUEST
				FarmCommands.guest = true
				hud._refresh_ideas()
				hud._refresh_strip()
				var idea: Dictionary = hud.early_idea()
				var line: String = hud._pinned_label.text.replace("\u00a0", " ")
				if idea.is_empty() or not hud._pinned_label.visible or not line.begins_with("NEXT: ") or not idea.text in line:
					problem = "The phone names nothing for the guest: '%s' for %s" % [line, hud._ideas]
				elif GameState.quest_state.get(idea.id.get_slice("/", 0), {}).get("done", -1) >= 0:
					problem = "The guest is sent to a quest that is done: %s" % idea
				_day(60 + FirstDays.length())
				if problem == "" and not hud.early_idea().is_empty():
					problem = "The guest's first days never end."
				FarmCommands.guest = guest
			if problem != "":
				return ("Worn farm: " if old else "Plain farm: ") + problem
		return "")


## Runs `body` with the guest in their own shoes on a farm they came to on `day`, with this file's own
## record of what they have been told.
func _as_guest(day: int, body: Callable) -> String:
	return await Guide.new()._apart(func() -> String:
		var held: Array = [GameState.action_counts.duplicate(true), GameState.world_seed, FarmCommands.guest, RoverController.input_blocked,
			QuickStart.path, QuickStart.offer_next, GuestWelcome.told_path, GameClock.paused]
		for path: String in [TOLD, SEEN]:
			DirAccess.remove_absolute(path)
		GuestWelcome.told_path = TOLD
		GuestWelcome._told.clear()
		QuickStart.path = SEEN
		QuickStart.offer_next = false
		RoverController.input_blocked = false
		FarmCommands.guest = true
		GameClock.paused = false
		GameState.local_player_id = GUEST
		GameState.action_counts = {}
		_day(day)
		FirstDays.note_joined(GameState, GUEST)
		CoopWalkers.out[GUEST] = [0.0, 0.0, 0.0, 0.0, 0.0]
		var layer := CanvasLayer.new()
		Guide.new()._tree().root.add_child(layer)
		var out: Variant = await body.call(layer)
		layer.free()
		for path: String in [TOLD, SEEN]:
			DirAccess.remove_absolute(path)
		GuestWelcome._told.clear()
		GameState.action_counts = held[0]
		GameState.world_seed = held[1]
		FarmCommands.guest = held[2]
		RoverController.input_blocked = held[3]
		QuickStart.path = held[4]
		QuickStart.offer_next = held[5]
		GuestWelcome.told_path = held[6]
		GameClock.paused = held[7]
		return out if out is String else "The test stopped early.")


func _top(layer: CanvasLayer) -> QuickStart:
	return layer.get_child(-1) as QuickStart


func test_a_new_guest_is_welcomed_once_and_never_in_a_busy_moment() -> String:
	return await _as_guest(20, func(layer: CanvasLayer) -> String:
		var world: Guide = Guide.new()
		var guide := ControlsGuideUI.new()
		layer.add_child(guide)
		# Busy: a page is open, they drive, something else holds the keys, or a key is down.
		var panel := Control.new()
		panel.add_to_group(QuestsUI.MODAL_GROUP)
		layer.add_child(panel)
		guide._process(2.0)
		if _top(layer) != null:
			return "The welcome opened over a page."
		panel.free()
		var feet: Array = CoopWalkers.out[GUEST]
		CoopWalkers.out.erase(GUEST)
		guide._process(2.0)
		if _top(layer) != null:
			return "The welcome opened while the guest was driving."
		CoopWalkers.out[GUEST] = feet
		RoverController.input_blocked = true
		guide._process(2.0)
		RoverController.input_blocked = false
		if _top(layer) != null:
			return "The welcome opened while something else held the keys."
		Input.action_press(&"rover_dig")
		guide._process(2.0)
		Input.action_release(&"rover_dig")
		if _top(layer) != null:
			return "The welcome opened while the guest was digging."
		guide._process(0.2)
		if _top(layer) != null:
			return "The welcome opened the moment the guest let go."
		guide._process(2.0)
		var sheet := _top(layer) as GuestWelcome
		if sheet == null or not sheet._close.has_focus() or not RoverController.input_blocked:
			return "A new guest was not welcomed."
		if GameClock.paused or GuestWelcome.told():
			return "The welcome stopped the clock, or counted as read before it was closed."
		# One sheet at a time, then the first-days sheet.
		guide._process(2.0)
		if layer.get_child_count() != 2:
			return "A second sheet opened over the welcome."
		sheet.close()
		await world._frames()
		if not GuestWelcome.told() or _top(layer) == null or _top(layer) is GuestWelcome or not QuickStart.seen():
			return "The first-days sheet should follow for a guest who has not seen it."
		_top(layer).close()
		await world._frames()
		guide.free()
		GuestWelcome._told.clear()
		guide = ControlsGuideUI.new()
		layer.add_child(guide)
		guide._process(2.0)
		if layer.get_child_count() != 1 or RoverController.input_blocked:
			return "A sheet came a second time."
		# Another farm is another welcome, and the first-days sheet is known by now.
		GameState.world_seed += 1
		guide._process(2.0)
		if not _top(layer) is GuestWelcome:
			return "The next farm did not welcome them."
		_top(layer).close()
		await world._frames()
		guide._process(2.0)
		return "" if layer.get_child_count() == 1 else "The first-days sheet came a second time.")


func test_nobody_else_is_welcomed() -> String:
	return await _as_guest(20, func(layer: CanvasLayer) -> String:
		for who: String in ["the host", "a guest the farm knew", "a guest after their first days"]:
			FarmCommands.guest = who != "the host"
			GameState.local_player_id = HOST if who == "the host" else GUEST
			CoopWalkers.out[HOST] = CoopWalkers.out[GUEST]
			GameState.action_counts = {}
			_day(20)
			FirstDays.note_joined(GameState, GUEST)
			if who == "a guest the farm knew":
				GameState.action_counts = {}
			elif who == "a guest after their first days":
				_day(24)
			var guide := ControlsGuideUI.new()
			layer.add_child(guide)
			guide._process(2.0)
			if layer.get_child_count() != 1:
				return "A sheet opened by itself for %s." % who
			guide.free()
		return "")


func test_both_sheets_fit_a_guest_with_large_text() -> String:
	return await _as_guest(20, func(layer: CanvasLayer) -> String:
		return await Text.new()._at(1.25, func() -> String:
			for first_days: bool in [false, true]:
				var guide := ControlsGuideUI.new()
				layer.add_child(guide)
				var sheet: QuickStart = QuickStart.open_from(guide, true) if first_days else GuestWelcome.welcome(guide)
				if first_days:
					sheet._show_all()
				await Guide.new()._frames(4)
				var room := Vector2(GameSettings.drawn_size()) / 1.25
				var paper := sheet._close.get_parent().get_parent() as PanelContainer
				if paper.size.x > room.x or paper.size.y > room.y or Text.new()._outside(sheet) != "":
					return "The %s sheet needs %s in %s." % ["first-days" if first_days else "welcome", paper.size, room]
				for line: Label in sheet._lines:
					if line.text == "" or line.get_visible_line_count() < line.get_line_count():
						return "A line is cut: '%s'." % line.text
				sheet._dismiss()
				guide.free()
			return ""))


func test_a_new_guest_has_quiet_mornings_after_the_one_they_came() -> String:
	return await _as_guest(20, func(_layer: CanvasLayer) -> String:
		var got: Array[bool] = []
		for who: String in [GUEST, HOST]:
			GameState.local_player_id = who
			for day: int in [20, 21, 22, 23, 24]:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 6.0)
				MorningPost.forget()
				got.append(MorningPost.is_quiet("BRAM: Nice work."))
				if MorningPost.is_quiet("STORM: It comes tonight."):
					return "A storm warning waits on day %d." % day
		MorningPost.forget()
		if got != ([false, true, true, true, false, false, false, false, false, false] as Array[bool]):
			return "Quiet for the guest on days 20 to 24, then for the host: %s" % [got]
		return "")


func test_the_later_ideas_wait_for_a_new_guest() -> String:
	return await _as_guest(20, func(_layer: CanvasLayer) -> String:
		for new: bool in [true, false]:
			var later: int = 0
			for day: int in range(20, 20 + TodaySpots.GAMES.size()):
				_day(day)
				GameState.action_counts = {}
				if new:
					FirstDays.note_joined(GameState, GUEST)
				later += int(str(WhatNow._game(GameState, GUEST, day).get("id", "")).trim_prefix(TodaySpots.PREFIX) in WhatNow.LATER_GAMES)
			if (later == 0) != new:
				return "A guest who is %s got %d later games." % ["new" if new else "known", later]
		return "")


func test_the_first_days_sheet_tells_a_guest_who_saves_the_farm() -> String:
	return await _as_guest(20, func(layer: CanvasLayer) -> String:
		for guest: bool in [true, false]:
			FarmCommands.guest = guest
			var guide := ControlsGuideUI.new()
			layer.add_child(guide)
			var sheet: QuickStart = QuickStart.open_from(guide, true)
			var line: String = sheet._lines[5].text
			sheet._dismiss()
			guide.free()
			if line.begins_with("Sleep to save") == guest or line.contains("the host's computer") != guest:
				return "%s reads: %s" % ["A guest" if guest else "The host", line]
		return "")
