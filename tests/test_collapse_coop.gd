extends "res://tests/test_certainty_coop.gd"
## The collapse over a real connection: a guest sees the same colony and the same walk-in, and may take
## what they brought.

const Collapse: GDScript = preload("res://tests/test_collapse.gd")


# Certainty Plus's own run in their own file.
func test_a_guest_subscribes_calibrates_and_cancels() -> String:
	return ""


func test_a_guest_sees_a_stickered_offer_and_not_its_as_found() -> String:
	return ""


func test_a_late_guest_sees_the_stickers() -> String:
	return ""


func _guest_id() -> String:
	for id: String in _host_end.players:
		if id != GameState.HOST_PLAYER_ID:
			return id
	return ""


func test_a_guest_sees_the_recall_and_takes_a_walk_in() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		farm.credibility = 40
		farm.lab_xp = 1000000
		Rules._in_date(farm)
		Rules.reach(farm, "subscribed")
		Rules.let_go(farm, Rules.HYGRO)
		CertaintyCase._put_on(farm, 7)
		CollapseCase._collapse(farm, 7)
		CollapseCase._arrive(farm, 8)
		if not _synced(guest) or copy.collapse_stage != "wonky" or copy.suspect_units != farm.suspect_units or copy.suspect_units.is_empty():
			return "The guest should see the recall: %s, %s" % [copy.certainty_state, copy.suspect_units]
		var here: Dictionary = CollapseCase.at_door(copy)
		if here.is_empty() or here != CollapseCase.at_door(farm) or CollapseCase.spot(copy) != CollapseCase.spot(farm):
			return "Both see the same person: %s" % here
		if (_ask(guest, &"walk_in_step", ["take", 8]) as Dictionary).ok:
			return "The host knows where the guest stands, and it isn't there."
		_walk(_guest_id(), CollapseCase.spot(farm) + Vector2(1, 0))
		if (_ask(guest, &"walk_in_step", ["take", 7]) as Dictionary).ok or CollapseCase.at_door(farm).is_empty():
			return "A card left open from yesterday takes in nobody."
		var answer: Variant = _ask(guest, &"walk_in_step", ["take", 8])
		if not answer is Dictionary or not answer.ok or not _synced(guest):
			return "The guest may take it: %s" % [answer]
		if farm.active_jobs.size() != 1 or copy.active_jobs != farm.active_jobs or not CollapseCase.at_door(copy).is_empty():
			return "It is in the lab for both: %s" % [copy.active_jobs]
		return "The job gives it away." if copy.active_jobs[0].has("as_found") else "")


func test_a_late_guest_sees_the_same_colony() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		farm.credibility = 40
		farm.lab_xp = 1000000
		Rules._in_date(farm)
		Rules.reach(farm, "heard")
		CollapseCase._collapse(farm, 6)
		CollapseCase._arrive(farm, 7)
		var late: Node = _join()
		if late == null:
			return "No late guest."
		var copy: GameStateScript = late.commands.state
		return "" if copy.collapse_stage == "wonky" and not CollapseCase.at_door(farm).is_empty() and CollapseCase.at_door(copy) == CollapseCase.at_door(farm) else "A late guest should see them: %s" % copy.certainty_state)
