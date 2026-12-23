extends RefCounted
## Slice 508: Burrow End in co-op: asking too early, dropping out inside, and a save with the host inside.

const CoopTest: GDScript = preload("res://tests/test_burrow_coop.gd")
const SaveTest: GDScript = preload("res://tests/test_small_fixes_c.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CURLY: String = "curlyhair"
const HOST: String = "player_1"

var _net: CoopTest = CoopTest.new()


func test_a_guest_is_refused_until_the_lamp_is_lit() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		if not _set_book(farm, copy, "letter"):
			return "Setup: the letter stage must reach the guest: %s." % copy.burrow_end_state
		var who: String = _net._id(guest)
		_net._walk(who, BurrowCase.HATCH_AT)
		var answer: Variant = _net._ask(guest, &"burrow_step", ["enter"])
		if not (answer is Dictionary and not answer.get("ok", true) and answer.get("line", "") == BurrowCase.line("not_yet")):
			return "An unlit door answered %s." % [answer]
		if _net._host_walkers()._burrow_pass.has(who):
			return "A refused guest must have no pass."
		_net._say(guest, WalkArea.get_area(BurrowEnd.ID).spawn_cell)
		if _net._inside(guest):
			return "A refused guest got in."
		if not _net._sent(farm, copy) or farm.burrow_end_stage != "letter" or copy.burrow_end_stage != "letter":
			return "A refusal moved the stage: host %s, guest %s." % [farm.burrow_end_stage, copy.burrow_end_stage]
		if not _set_book(farm, copy, "open"):
			return "Setup: the lit lamp must reach the guest: %s." % copy.burrow_end_state
		return "" if _go_in(guest) else "The same guest cannot get in once the lamp is lit.")


func test_a_guest_who_drops_out_inside_is_forgotten_and_can_return() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var other: Node = _net._join()
		if other == null:
			return "Setup: the second guest did not join: %s" % [_net._stopped]
		CoopSession.players.assign(_net._host_end.players)
		if not _set_book(farm, guest.commands.state, "open"):
			return "Setup: the lit lamp must reach the guest."
		if not (_go_in(_net._host_end) and _go_in(guest) and _go_in(other)):
			return "Setup: the host and both guests must get in."
		var who: String = _net._id(guest)
		var key: String = guest.profile._key
		var book: Dictionary = farm.burrow_end_state.duplicate(true)
		var walkers: Node = _net._host_walkers()
		guest.leave()
		if not _net._both(func() -> bool: return not _net._host_end.players.has(who) and not walkers.in_area.has(who)):
			return "The host still has the guest who left in the room."
		CoopSession.players.assign(_net._host_end.players)
		if walkers.is_out(who) or walkers._burrow_pass.has(who):
			return "The host kept a walker or a pass for the guest who left."
		if farm.burrow_end_state != book:
			return "Leaving changed the book: %s, was %s." % [farm.burrow_end_state, book]
		if not (_net._inside(_net._host_end) and _net._inside(other)):
			return "The others must stay inside."
		# The same profile key, so the host knows them again.
		var back: Node = _net._session()
		back.profile._key = key
		var sync: Node = _net._watch(back)
		back.join(_net.LOCAL, _net._host_end.port())
		if not _net._both(func() -> bool: return sync.has_farm()):
			return "The guest could not join again: %s" % [_net._stopped]
		CoopSession.players.assign(_net._host_end.players)
		if _net._inside(back):
			return "A guest who has just joined is already counted as inside."
		return "" if _go_in(back) and _net._inside(other) else "After joining again the guest cannot go in.")


func test_a_save_with_the_host_inside_opens_the_farm() -> String:
	var saves: SaveTest = SaveTest.new()
	return saves._with_save(func() -> String:
		var book: Dictionary = BurrowCase.filled({ "stage": "met", "day": GameClock.get_day_index(), "hatched": [CURLY], "sold": 2 })
		GameState.rover_zone = ""
		GameState._set_place(HOST, ZonePresence.FARM, 0)
		GameState.burrow_end_state = book.duplicate(true)
		CoopWalkers.forget()
		var area: WalkArea = WalkArea.get_area(BurrowEnd.ID)
		CoopWalkers.area_moved(BurrowEnd.ID, area.cell_to_world(area.spawn_cell), 0.0, 0.0)
		if not CoopWalkers.is_in_area(HOST, BurrowEnd.ID):
			return "Setup: the host must be inside."
		var saved: Dictionary = saves._saved_in(BurrowEnd.ID)
		GameState.burrow_end_state["stage"] = "none"
		var problem: String = SaveGame.restore(saved)
		if problem != "":
			return "The save did not load: %s" % problem
		if SaveGame.open_scene != SceneSwitcher.FARM_SCENE:
			return "The save opened %s." % SaveGame.open_scene
		if GameState.burrow_end_state != book:
			return "The load changed the book: %s, was %s." % [GameState.burrow_end_state, book]
		return "" if CoopWalkers.in_area.is_empty() else "Still counted as inside: %s." % [CoopWalkers.in_area.keys()])


## Sets the host's book to `stage`. True once the guest has it too.
func _set_book(farm: GameStateScript, copy: GameStateScript, stage: String) -> bool:
	farm.burrow_end_state.merge({ "stage": stage, "day": GameClock.get_day_index(), "hatched": [CURLY] }, true)
	farm.burrow_end_changed.emit()
	return _net._sent(farm, copy)


## Asks at the door and walks in. True when the host counts `end` as inside.
func _go_in(end: Node) -> bool:
	_net._walk(_net._id(end), BurrowCase.HATCH_AT)
	var answer: Variant = _net._ask(end, &"burrow_step", ["enter"])
	_net._say(end, WalkArea.get_area(BurrowEnd.ID).spawn_cell)
	return answer is Dictionary and answer.get("ok", false) and _net._inside(end)
