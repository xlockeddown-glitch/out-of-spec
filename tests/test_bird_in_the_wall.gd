extends RefCounted
## Juniper's Bird in the Wall (slice 1197): a quiet pipe needs somebody at the fan's switch, and
## nobody can be left waiting for a friend who went home.

const ID := BirdWallQuest.ID
const HOST := GameState.HOST_PLAYER_ID
const Offers := preload("res://tests/test_load_offers.gd")
const Clock := preload("res://tests/test_frostline_clock.gd")
var keys := Clock.new()
var net := preload("res://tests/test_burrow_coop.gd").new()


func _stand(farm: Node, who: String, cell: Vector2i) -> void:
	keys._home(farm, who)
	var at: Vector3 = WalkArea.get_area(BShift.ID).cell_to_world(cell)
	farm._walkers().in_area[who].pose = [at.x, at.y, at.z, 0.0, 0.0]


func _ready_farm(farm: Node) -> void:
	Offers._before_bird(farm)
	farm.side_quests()


func _listen(farm: Node, who: String = HOST) -> String:
	for place: int in BirdWallQuest.PLACES:
		var reply: Dictionary = farm.side_read(ID, place, who)
		if not reply.ok:
			return "Could not listen at %d: %s" % [place + 1, reply.line]
	return ""


## To the moment when somebody has to hold the switch.
func _to_fan(farm: Node, who: String = HOST) -> String:
	_stand(farm, who, BShift.CELLS.juniper)
	if not farm.side_step(ID, "talk", who).ok:
		return "Juniper did not ask."
	_stand(farm, who, BirdWallQuest.PIPE_CELL)
	if farm.side_step(ID, "open", who).ok:
		return "Opened the door before listening."
	var why := _listen(farm, who)
	if why != "":
		return why
	return "" if farm.side_step(ID, "open", who).ok and farm.side_state[ID].stage == "fan" and farm.side_state[ID].found == 0 else "The fan was not found."


func test_the_numbers_have_one_answer() -> String:
	var loud: Array = BirdWallQuest.tune().loud
	var quiet: Array = BirdWallQuest.tune().quiet
	if loud.size() != BirdWallQuest.PLACES or quiet.size() != BirdWallQuest.PLACES:
		return "Five numbers need five readings."
	var fan: int = BirdWallQuest.tune().fan_at - 1
	var bird: int = BirdWallQuest.tune().bird_at - 1
	var jump: float = quiet[bird][1] - quiet[bird][0]
	for place: int in BirdWallQuest.PLACES:
		if place != fan and loud[place] >= loud[fan]:
			return "Number %d is as loud as the fan." % (place + 1)
		if place != bird and quiet[place][1] - quiet[place][0] > jump - 2:
			return "Number %d jumps about as far as the bird." % (place + 1)
		if quiet[place][1] > loud[place]:
			return "Number %d gets louder when the fan stops." % (place + 1)
	if BirdWallQuest.loudest()[0] in [fan + 1, bird + 1]:
		return "The loudest quiet place should be the pump."
	return "" if "9" in BirdWallQuest.line("hint_pump") and "number 4" in BirdWallQuest.line("found") else "The words don't match the numbers."


func test_alone_with_wendell() -> String:
	return keys._solo(func(farm: Node) -> String:
		_ready_farm(farm)
		var paid := [farm.lab_xp, farm.credits, farm.quest_point_total(HOST)]
		var why := _to_fan(farm)
		if why != "":
			return why
		var loud: Dictionary = farm.side_read(ID, 2)
		if loud.ok or loud.line != BirdWallQuest.line("too_loud") or farm.side_state[ID].found != 0:
			return "The fan did not cover the sound."
		_stand(farm, HOST, BirdWallQuest.SWITCH_CELL)
		if not farm.side_step(ID, "serve").ok:
			return "Could not hold the switch."
		if farm.side_read(ID, 2).ok:
			return "Listened from the switch."
		_stand(farm, HOST, BirdWallQuest.PIPE_CELL)
		var gone: Dictionary = farm.side_read(ID, 2)
		if gone.ok or gone.line != BirdWallQuest.line("sprung"):
			return "The switch stayed down without anybody: %s" % gone
		_stand(farm, HOST, BirdWallQuest.SWITCH_CELL)
		if not farm.side_step(ID, "play").ok or farm.side_step(ID, "serve").ok:
			return "Wendell should have the switch now."
		_stand(farm, HOST, BirdWallQuest.PIPE_CELL)
		if not farm.side_read(ID, 0).ok or not farm.side_read(ID, 1).ok or farm.side_answer(ID, 4.0).ok:
			return "Answered too early, or could not listen."
		var row: Dictionary = farm.side_state[ID].duplicate()
		why = farm.farm_from_dict(Offers.new()._saved(farm))
		_stand(farm, HOST, BirdWallQuest.PIPE_CELL)
		if why != "" or farm.side_state[ID] != row:
			return "Lost the place on load. " + why
		why = _listen(farm)
		if why != "":
			return "After loading: " + why
		for wrong: Array in [[1.0, "hint_fan"], [2.0, "hint_less"], [3.0, "hint_less"], [5.0, "hint_pump"], [7.0, "hint_number"]]:
			var time := GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, wrong[0])
			if reply.ok or reply.line != BirdWallQuest.line(wrong[1]) or farm.side_answer(ID, wrong[0]).ok \
					or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
				return "Wrong hint or cost for %s: %s" % [wrong[0], reply]
			if reply.line not in BirdWallQuest.pipe_card(farm.side_state[ID]).lines:
				return "The card forgot the hint."
		if not farm.side_answer(ID, 4.0).ok or farm.side_state[ID].stage != "found":
			return "The bird was not found."
		_stand(farm, HOST, BirdWallQuest.SWITCH_CELL)
		if farm.side_choose(ID, "pip").ok:
			return "The bird was named from across the room."
		_stand(farm, HOST, BShift.CELLS.juniper)
		if farm.side_choose(ID, "gerald").ok or not farm.side_choose(ID, "pip").ok or not QuestEngine.is_done(farm, ID):
			return "Could not name it."
		return "" if [farm.lab_xp - 80, farm.credits, farm.quest_point_total(HOST) - 1] == paid else "Wrong pay.")


## The bridge's talk names only those who are up there.
func test_nobody_below_talks_at_the_bridge() -> String:
	return keys._solo(func(farm: Node) -> String:
		_ready_farm(farm)
		if BridgeCase.stage_of(farm) != "relieved" or not BirdWallQuest.offered(farm):
			return "The bridge should be relieved with the bird waiting."
		for later: int in 4:
			var said := BridgeCase.talk(farm, GameClock.get_day_index() + later)
			if not said.begins_with(BirdWallQuest.line("away") + "\nAGGIE: ") or said.count("\n") != 1:
				return "The bridge says: " + said
		return "")


## Nothing is kept about who held the switch, so a load frees it.
func test_a_load_frees_the_switch() -> String:
	return keys._solo(func(farm: Node) -> String:
		_ready_farm(farm)
		var why := _to_fan(farm)
		_stand(farm, HOST, BirdWallQuest.SWITCH_CELL)
		if why != "" or not farm.side_step(ID, "serve").ok:
			return "Could not hold the switch. " + why
		why = farm.farm_from_dict(Offers.new()._saved(farm))
		_stand(farm, HOST, BirdWallQuest.SWITCH_CELL)
		if why != "" or BirdWallQuest.is_held(farm):
			return "Somebody still holds the switch after a load. " + why
		if farm.side_state[ID].found != 1 << BirdWallQuest.PLAYER:
			return "The save was not from the moment when somebody held the switch."
		BirdWallQuest.spring_back(farm)
		if farm.side_state[ID].found != 0 or BirdWallQuest.line("fan_on") not in BirdWallQuest.pipe_card(farm.side_state[ID]).lines:
			return "A switch from before the load should let go."
		_stand(farm, HOST, BirdWallQuest.PIPE_CELL)
		if farm.side_read(ID, 0).line != BirdWallQuest.line("too_loud"):
			return "The pipe should say that the fan is too loud after a load."
		_stand(farm, HOST, BirdWallQuest.SWITCH_CELL)
		return "" if farm.side_step(ID, "serve").ok and farm.side_step(ID, "open").ok and farm.side_step(ID, "play").ok else "The switch is stuck.")


func test_an_old_save_gets_an_empty_row() -> String:
	return keys._solo(func(farm: Node) -> String:
		_ready_farm(farm)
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
		var why := _to_fan(farm, who)
		if why != "":
			return why
		_stand(farm, who, BirdWallQuest.SWITCH_CELL)
		_stand(farm, HOST, BirdWallQuest.PIPE_CELL)
		if not net._see([guest]):
			return "The guest never saw the fan."
		var reply: Variant = net._ask(guest, &"side_step", [ID, "serve"])
		if not reply is Dictionary or not reply.ok:
			return "The guest could not hold the switch: %s" % reply
		why = _listen(farm)
		if why != "":
			return why
		_stand(farm, HOST, BirdWallQuest.SWITCH_CELL)
		var taken: Dictionary = farm.side_step(ID, "serve")
		if taken.ok or taken.line != BirdWallQuest.line("friend_has_it") or farm.side_step(ID, "open").ok:
			return "The host took the switch from the guest's hand."
		if not net._see([guest]):
			return "The guest never saw what the host heard."
		reply = net._ask(guest, &"side_step", [ID, "open"])
		if not reply is Dictionary or not reply.ok or BirdWallQuest.is_held(farm):
			return "The guest could not let go: %s" % reply
		_stand(farm, who, BirdWallQuest.PIPE_CELL)
		reply = net._ask(guest, &"side_answer", [ID, 4.0])
		if not reply is Dictionary or not reply.ok:
			return "The guest could not answer: %s" % reply
		_stand(farm, HOST, BirdWallQuest.PIPE_CELL)
		if farm.side_answer(ID, 4.0).line != BirdWallQuest.line("found"):
			return "The host's late answer should hear the same news."
		_stand(farm, who, BShift.CELLS.juniper)
		if not net._see([guest]):
			return "The guest never saw the bird."
		reply = net._ask(guest, &"side_choose", [ID, "peaches"])
		if not reply is Dictionary or not reply.ok:
			return "The guest could not name it: %s" % reply
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == farm.side_state[ID]):
			return "The guest never heard of the ending."
		return "" if QuestEngine.is_done(guest.commands.state, ID) else "The guest missed the ending.")


func test_a_friend_who_leaves_strands_nobody() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_ready_farm(farm)
		var who: String = net._id(guest)
		var why := _to_fan(farm)
		_stand(farm, who, BirdWallQuest.SWITCH_CELL)
		if why != "" or not farm.side_step(ID, "serve", who).ok or not farm.side_read(ID, 0).ok:
			return "The two did not get going. " + why
		farm._walkers().in_area.erase(who)
		var reply: Dictionary = farm.side_read(ID, 1)
		if reply.ok or reply.line != BirdWallQuest.line("sprung"):
			return "The switch stayed down after the guest walked out."
		BirdWallQuest.spring_back(farm)
		if farm.side_state[ID].found != 1:
			return "The switch is still marked as held after the guest walked out."
		if not net._see([guest]) or guest.commands.state.side_state[ID].found != 1:
			return "The guest never heard that the switch came up."
		_stand(farm, HOST, BirdWallQuest.SWITCH_CELL)
		if not farm.side_step(ID, "play").ok:
			return "Wendell could not step in."
		_stand(farm, HOST, BirdWallQuest.PIPE_CELL)
		why = _listen(farm)
		return why if why != "" else "" if farm.side_answer(ID, 4.0).ok else "Could not finish alone.")


func test_only_from_the_right_place() -> String:
	return keys._solo(func(farm: Node) -> String:
		_ready_farm(farm)
		var spots := {"": [BShift.CELLS.juniper, [&"side_step", "talk"]], "asked": [BirdWallQuest.PIPE_CELL, [&"side_read", 0]],
			"fan": [BirdWallQuest.SWITCH_CELL, [&"side_step", "play"]], "found": [BShift.CELLS.juniper, [&"side_choose", "pip"]]}
		for stage: String in spots:
			farm.side_state[ID].merge({"stage": stage, "found": 0}, true)
			var task: Array = spots[stage][1]
			farm._walkers().in_area.erase(HOST)
			if farm.call(task[0], ID, task[1]).ok:
				return "Worked from home at '%s'." % stage
			_stand(farm, HOST, Vector2i(1, 1))
			if farm.call(task[0], ID, task[1]).ok:
				return "Worked from across the room at '%s'." % stage
			_stand(farm, HOST, spots[stage][0])
			farm._in_transit[HOST] = 1
			var moving: bool = farm.call(task[0], ID, task[1]).ok
			farm._in_transit.erase(HOST)
			if moving:
				return "Worked while traveling at '%s'." % stage
			if not farm.call(task[0], ID, task[1]).ok:
				return "Refused in the right place at '%s'." % stage
		return "")


func test_juniper_and_wendell_wait_below() -> String:
	return keys._solo(func(farm: Node) -> String:
		_ready_farm(farm)
		for who: String in ["wendell", "juniper"]:
			if BridgeCase.is_up(farm, who):
				return who + " is up at the bridge while the bird is waiting."
		return "" if BirdWallQuest.offered(farm) else "The bird is not offered.")


func _in_room(body: Callable) -> String:
	var yard := Clock.Yard.new()
	var saved := SaveGame.snapshot()
	var root := yard._tree().root
	var held := [root.size, root.content_scale_size, root.content_scale_aspect, Controls.last_device, GameState.player_places.duplicate(true)]
	var players: Array[String] = CoopSession.players.duplicate()
	var why := await yard._held(func() -> String:
		root.size = Vector2i(1280, 720)
		GameSettings.fill(root)
		GameClock.elapsed_days = 5.25
		GameState.side_state = SideCase.clean()
		GameState.quest_state.erase(ID)
		_ready_farm(GameState)
		var scene := yard._scene(BShift.ID, BShift.CELLS.juniper)
		_stand(GameState, HOST, BShift.CELLS.juniper)
		await keys._physics()
		var issue: String = await body.call(scene, root)
		scene.free()
		CoopWalkers.forget()
		return issue)
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	Controls.last_device = held[3]
	GameState.player_places = held[4]
	CoopSession.players.assign(players)
	return why + SaveGame.restore(saved)


func _go(scene: WalkAreaScene, cell: Vector2i) -> void:
	var at := scene.area.cell_to_world(cell)
	scene.walker.position = at
	CoopWalkers.enter_area(HOST, BShift.ID, [at.x, at.y, at.z, 0.0, 0.0])
	await keys._physics()


## Opens what stands nearest, waits out the guard against a double press and returns the page.
func _use(scene: WalkAreaScene, cell: Vector2i) -> SideCardUI:
	await _go(scene, cell)
	scene._hint_dirty = true
	scene.use_nearest()
	await keys._frames()
	var page := keys._page(scene)
	if page:
		page._hold_until = 0
	return page


func test_the_room_follows_the_quest() -> String:
	return await _in_room(func(scene: WalkAreaScene, _root: Window) -> String:
		var pipe := scene.find_child("BirdPipe", true, false) as BirdPipe
		if pipe == null or pipe.switch_click.enabled or pipe.pipe_click.enabled:
			return "The pipe should be there, and wait for Juniper."
		var page := await _use(scene, BShift.CELLS.juniper)
		if page == null or page.quest != ID:
			return "Juniper did not open her quest."
		var why: String = await keys._use_button(page, BirdWallQuest.line("help"), "keyboard")
		if why != "" or GameState.side_state[ID].stage != "asked":
			return "Could not say yes to Juniper. " + why
		page.free()
		if not pipe.switch_click.enabled or not pipe.pipe_click.enabled:
			return "The pipe did not open with the quest."
		GameState.side_state[ID].merge({"stage": "fan", "found": 0}, true)
		GameState.side_changed.emit()
		if pipe.is_down():
			return "The fan stopped by itself."
		page = await _use(scene, BirdWallQuest.SWITCH_CELL)
		if page == null or page.station != "switch":
			return "The switch did not open."
		why = await keys._use_button(page, BirdWallQuest.line("hold"), "pad")
		if why != "":
			return why
		if not pipe.is_down() or not BirdWallQuest.is_held(GameState):
			return "Holding the switch did not stop the fan."
		if PlayerText.glue(BirdWallQuest.line("held_alone")) not in page._said or PlayerText.glue(BirdWallQuest.line("held")) in page._said:
			return "A player alone is told about a friend: %s" % [page._said]
		page._hold_until = Time.get_ticks_msec() + 60000
		page._send(&"side_step", "open")
		if not pipe.is_down():
			return "A press right after the first one should do nothing."
		page.queue_free()
		await keys._frames()
		if GameState.side_state[ID].found != 0 or pipe.is_down():
			return "Closing the page should let go."
		page = await _use(scene, BirdWallQuest.SWITCH_CELL)
		why = await keys._use_button(page, BirdWallQuest.line("ask_wendell"), "mouse")
		page.free()
		if why != "" or not pipe.is_down():
			return "Wendell did not stop the fan. " + why
		var room := scene.find_child("BShiftRoom", true, false) as BShiftRoom
		if not room._people.wendell.position.is_equal_approx(BirdPipe.HELPER_AT):
			return "Wendell is not at the switch."
		scene.walker.position = Vector3(BirdPipe.HELPER_AT.x, scene.walker.position.y, BirdPipe.HELPER_AT.z)
		await keys._physics()
		if scene.nearest_target().get("hint", "") != pipe.switch_click.hint:
			return "The key talks to Wendell while both his hands are on the switch."
		page = await _use(scene, BirdWallQuest.PIPE_CELL)
		if page == null or page.station != "pipe" or not page._dials.visible:
			return "The pipe has no dials."
		why = await keys._use_button(page, "3", "mouse")
		if why != "" or GameState.side_state[ID].found != (1 << BirdWallQuest.WENDELL) | 1 << 2:
			return "Could not listen at number 3. " + why
		page.free()
		GameState.side_state[ID].merge({"stage": "kept", "pick": "pip", "found": 0}, true)
		GameState.quest_state[ID].steps_done = BirdWallQuest.STAGES.duplicate()
		GameState.side_quests()
		GameState.side_changed.emit()
		if not pipe._tin.visible or pipe._tag.text != "Pip" or pipe.switch_click.enabled or not pipe.pipe_click.enabled:
			return "The tin did not stay."
		for evening: bool in [false, true]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 21.0 if evening else 12.0)
			if pipe.sings() != evening or BirdWallQuest.evening(GameClock.get_hour()) != evening:
				return "The tin sings at the wrong time: %s" % GameClock.get_hour()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 17.9)
		page = await _use(scene, BirdWallQuest.PIPE_CELL)
		for hour: float in [17.9, 18.1, 23.0, 6.1]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(6, hour)
			GameClock.time_advanced.emit(0.0)
			var words := BirdWallQuest.line("singing" if hour in [18.1, 23.0] else "resting").format({"name": "Pip"})
			if PlayerText.glue(words) not in page._said:
				return "The open page missed the change at %s: %s" % [GameClock.get_hour(), page._said]
		page.free()
		return "")


## A friend at the switch: the page of somebody else says so, and everything is free again once they're gone.
func test_the_page_knows_who_holds_the_switch() -> String:
	var why := await _in_room(func(scene: WalkAreaScene, _root: Window) -> String:
		CoopSession.players.assign([HOST, "friend"])
		for leaves: String in ["walks off", "disconnects"]:
			CoopSession.players.assign([HOST, "friend"])
			var at := scene.area.cell_to_world(BirdWallQuest.SWITCH_CELL)
			CoopWalkers.in_area["friend"] = {"area": BShift.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0]}
			CoopWalkers._heard_at["friend"] = Time.get_ticks_msec() + 60000
			GameState.side_state[ID].merge({"stage": "fan", "found": 0}, true)
			if not GameState.side_step(ID, "serve", "friend").ok:
				return "The friend could not hold the switch."
			var page := await _use(scene, BirdWallQuest.SWITCH_CELL)
			if GameState.side_state[ID].found != 1 << BirdWallQuest.PLAYER:
				return "The switch came up in the friend's hand."
			var keys_there: Array = page.describe.call(GameState.side_state[ID]).choices.keys()
			if page._said != [PlayerText.glue(BirdWallQuest.line("friend_has_it"))] or keys_there != ["play"]:
				return "The page talks as if the reader held it: %s %s" % [page._said, keys_there]
			page.free()
			page = await _use(scene, BirdWallQuest.PIPE_CELL)
			if PlayerText.glue(BirdWallQuest.line("quiet")) not in page._said:
				return "The fan should have stopped: %s" % [page._said]
			if leaves == "walks off":
				at = scene.area.cell_to_world(BirdWallQuest.PIPE_CELL)
				CoopWalkers.in_area.friend.pose = [at.x, at.y, at.z, 0.0, 0.0]
			else:
				CoopSession.players.erase("friend")
			await keys._frames()
			if GameState.side_state[ID].found != 0 or PlayerText.glue(BirdWallQuest.line("fan_on")) not in page._said:
				return "When the friend %s the pipe still says: %s" % [leaves, page._said]
			page.free()
			page = await _use(scene, BirdWallQuest.SWITCH_CELL)
			var issue: String = await keys._use_button(page, BirdWallQuest.line("hold"), "pad")
			if issue != "" or not BirdWallQuest.is_held(GameState):
				return "The switch is not free when the friend %s. %s" % [leaves, issue]
			if leaves == "walks off" and PlayerText.glue(BirdWallQuest.line("held")) not in page._said:
				return "The holder is not told that they hold it: %s" % [page._said]
			page.free()
			await keys._frames()
			if GameState.side_state[ID].found != 0:
				return "Closing the page should let go."
		return "")
	CoopWalkers.in_area.erase("friend")
	CoopWalkers._heard_at.erase("friend")
	return why


## A guest's page can close before the host has answered, and the host can be busy when it lets go.
func test_letting_go_is_said_until_it_is_heard() -> String:
	return await _in_room(func(scene: WalkAreaScene, _root: Window) -> String:
		var pipe := scene.find_child("BirdPipe", true, false) as BirdPipe
		GameState.side_state[ID].merge({"stage": "fan", "found": 0}, true)
		await _go(scene, BirdWallQuest.SWITCH_CELL)
		# The answer to Hold comes in after the page has closed.
		if not GameState.side_step(ID, "serve").ok:
			return "Could not hold the switch."
		pipe._answered(&"side_step", [ID, "serve"], {"ok": true})
		# The first try finds the line busy.
		var held: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = Callable()
		pipe._let_go(0.0)
		FarmCommands.guest = false
		FarmCommands.remote = held
		if not pipe.holding or GameState.side_state[ID].found == 0:
			return "Gave up after one try."
		pipe._let_go(BirdPipe.AGAIN_S)
		if pipe.holding or GameState.side_state[ID].found != 0:
			return "The switch stayed down."
		# A friend asked Wendell in the meantime, so there is nothing left to let go of.
		pipe.holding = true
		GameState.side_state[ID].found = 1 << BirdWallQuest.WENDELL
		pipe._let_go(BirdPipe.AGAIN_S)
		return "" if not pipe.holding and pipe.is_down() else "Still letting go of a switch that Wendell has.")


func test_pages_fit_and_tell_their_cost() -> String:
	return await _in_room(func(scene: WalkAreaScene, root: Window) -> String:
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			root.size = size
			GameSettings.fill(root)
			for row: Array in [["juniper", "", 0], ["juniper", "asked", 0], ["juniper", "fan", 0], ["juniper", "found", 0],
					["pipe", "asked", 0], ["pipe", "asked", 31], ["pipe", "fan", 0], ["pipe", "fan", 64 + 7], ["pipe", "fan", 64 + 31], ["pipe", "fan", 128 + 64 + 31], ["pipe", "found", 0],
					["switch", "fan", 0], ["switch", "fan", 32 + 3], ["switch", "fan", 32 + 3, "mine"], ["switch", "fan", 64]]:
				GameState.side_state[ID].merge({"stage": row[1], "found": row[2], "value": 5.0, "pick": ""}, true)
				if row[2] == 32 + 3:
					await _go(scene, BirdWallQuest.SWITCH_CELL)
					GameState.side_step(ID, "serve")
				scene.find_child("BirdPipe", true, false).holding = row.size() > 3
				CoopSession.players.assign([HOST, "friend"] if row[2] == 32 + 3 else [HOST])
				GameState.side_changed.emit()
				if not BirdWallQuest.open(scene, row[0]):
					return "No page for %s." % [row]
				await keys._frames()
				await keys._frames()
				var page := keys._page(scene)
				var view := page.get_viewport().get_visible_rect()
				var issue := ""
				for stop: Control in page._stops:
					if stop.is_visible_in_tree() and (stop.size.x < 48 or stop.size.y < 48 or not view.grow(1).encloses(stop.get_global_rect())):
						issue = "%s is too small or outside at %s: %s" % [stop.get("text"), size, stop.get_global_rect()]
				if row == ["pipe", "fan", 64 + 31] and not page.describe.call(GameState.side_state[ID]).get("cost", false):
					issue = "No word about the hour a wrong number costs."
				if row[2] == 32 + 3 and GameState.side_state[ID].found != 32 + 3:
					issue = "The switch came up."
				if page._scroll.get_v_scroll_bar().visible:
					issue = "%s scrolls at %s." % [row, size]
				page.free()
				if issue != "":
					return issue
		return "")
