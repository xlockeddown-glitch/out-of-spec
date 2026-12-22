extends "res://tests/test_collapse_coop.gd"
## On Behalf Of over a real connection: a guest can do all of it, and two players make one result.

const Case: GDScript = preload("res://tests/test_on_behalf.gd")


# The collapse's own runs in their own file.
func test_a_guest_sees_the_recall_and_takes_a_walk_in() -> String:
	return ""


func test_a_late_guest_sees_the_same_colony() -> String:
	return ""


func _at(farm: Node, who: String, job: String) -> void:
	_walk(who, OnBehalfCase.spot(farm, job) + Vector2(1, 0))


func _guest_does(farm: Node, guest: Node, job: String, pick: String) -> Variant:
	_at(farm, _guest_id(), job)
	return _ask(guest, &"on_behalf_step", [job, int(OnBehalfCase.state_of(farm)[job]) if Case.RIGHT.has(job) else 0, pick])


func test_a_guest_does_all_of_it() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		Case.offered(farm)
		if not _synced(guest) or copy.on_behalf_stage != "offered" or not OnBehalfCase.props_shown(copy):
			return "The guest should see her: %s" % copy.certainty_state
		if (_ask(guest, &"on_behalf_step", ["hear", 0, ""]) as Dictionary).ok:
			return "The host knows where the guest stands."
		for bad: Array in [["hear"], ["hear", "0", ""], ["hear", 0.0, ""], ["hear", 0, 3], ["hear", 0, "", "player_1"], [["hear"], 0, ""]]:
			var turned: Variant = _ask(guest, &"on_behalf_step", bad)
			if turned is Dictionary and turned.get("ok", false):
				return "%s is no command." % [bad]
		var jobs: Array = [["hear", ""], ["ref", "lab"]]
		for id: String in Case.RIGHT:
			for pick: String in Case.RIGHT[id]:
				jobs.append([id, pick])
		jobs.append(["label", "plain"])
		for job: Array in jobs:
			var answer: Variant = _guest_does(farm, guest, job[0], job[1])
			if not answer is Dictionary or not answer.ok or not _synced(guest) or copy.certainty_state != farm.certainty_state:
				return "%s: %s" % [job, answer]
		if copy.on_behalf_stage != "done" or OnBehalfCase.wall(copy) != OnBehalfCase.wall(farm) or OnBehalfCase.wall(copy).is_empty():
			return "The same end for both: %s" % copy.certainty_state
		return "" if QuestEngine.is_done(farm, OnBehalfCase.QUEST) else "The quest is done.")


func test_two_players_at_two_stops_and_at_one() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		Case.offered(farm)
		Case.go(farm, "hear")
		Case.go(farm, "ref", "lab")
		_at(farm, _guest_id(), "door")
		Case.stand(farm, "scale")
		if not farm.on_behalf_step("scale", 0, "write").ok or not (_ask(guest, &"on_behalf_step", ["door", 0, "two"]) as Dictionary).ok:
			return "Each at their own."
		Case.stand(farm, "door")
		if not farm.on_behalf_step("door", 1, "setting").ok:
			return "The host finishes the guest's door."
		var clock: float = GameClock.elapsed_days
		var late: Dictionary = _ask(guest, &"on_behalf_step", ["door", 1, "reading"])
		if late.ok or late.line != OnBehalfCase.line(farm, "moved_on") or GameClock.elapsed_days != clock:
			return "The second answer changes nothing: %s" % late
		return "" if OnBehalfCase.state_of(farm).door == 2 and OnBehalfCase.state_of(farm).scale == 1 and _synced(guest) else str(OnBehalfCase.state_of(farm)))


func test_a_late_guest_sees_it_as_it_stands() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		Case.offered(farm)
		Case.go(farm, "hear")
		Case.go(farm, "ref", "send")
		var late: Node = _join()
		if late == null:
			return "No late guest."
		var copy: GameStateScript = late.commands.state
		return "" if copy.certainty_state == farm.certainty_state and OnBehalfCase.ref_open(copy) else "A late guest: %s" % copy.certainty_state)
