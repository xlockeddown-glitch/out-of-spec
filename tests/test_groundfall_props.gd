extends RefCounted
## The camp's drawn pieces (slice 424): Gerald is the size the farm's story says, and the pod's
## round hatch swings on its hinge instead of floating off it.

const LANDED: Dictionary = { "step": 9, "reads": ["shelter", "zero", "span", "here", "card"], "air": 3990, "why": true, "day": 1 }
const RING: Dictionary = { "step": 10, "swapped": true, "sorted": true, "span": true, "days": 35, "doubt": 4, "scrub": 180, "places": 170, "told": 1 }
const VOTE: Dictionary = { "step": 4, "quade": true, "dov": true, "choice": "", "who": "", "day": -1, "met": -1 }


## Runs `body` with a camp in the tree and puts the farm's state back.
func _with_camp(body: Callable) -> String:
	var quests: Dictionary = GameState.quest_state.duplicate(true)
	var ground: Dictionary = GameState.groundfall_state.duplicate(true)
	for quest: String in [GroundfallCase.QUEST, RingCase.QUEST, VoteCase.QUEST]:
		GameState.quest_state.erase(quest)
	GameState.groundfall_state = {}
	var camp: GroundfallCamp = GroundfallCamp.build()
	(Engine.get_main_loop() as SceneTree).root.add_child(camp)
	var problem: String = body.call(camp)
	camp.free()
	GameState.quest_state = quests
	GameState.groundfall_state = ground
	return problem


func _accept(quest: String) -> void:
	GameState.quest_state[quest] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }


func _shown(camp: GroundfallCamp) -> Array[String]:
	var out: Array[String] = []
	for size: String in camp._geralds:
		if camp._geralds[size].is_visible_in_tree():
			out.append(size)
	return out


func test_gerald_grows_with_the_story() -> String:
	return _with_camp(func(camp: GroundfallCamp) -> String:
		_accept(GroundfallCase.QUEST)
		camp.refresh()
		if not _shown(camp).is_empty():
			return "Nobody has seen Gerald before the hatch opens: %s" % [_shown(camp)]
		GameState.groundfall_state = LANDED.duplicate(true)
		camp.refresh()
		if _shown(camp) != ["seedling"]:
			return "He should come down as a seedling: %s" % [_shown(camp)]
		_accept(RingCase.QUEST)
		GameState.groundfall_state["ring"] = RING.duplicate(true)
		camp.refresh()
		if _shown(camp) != ["young"]:
			return "Once the ring has called he should be a young plant: %s" % [_shown(camp)]
		_accept(VoteCase.QUEST)
		for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
			var vote: Dictionary = VOTE.duplicate(true)
			vote.merge({ "choice": choice, "who": "player_1", "day": 1, "met": 2 }, true)
			GameState.groundfall_state["vote"] = vote
			camp.refresh()
			if _shown(camp) != ["full"]:
				return "After the vote (%s) he should have pods: %s" % [choice, _shown(camp)]
		return "")


func test_each_gerald_is_bigger_than_the_last() -> String:
	return _with_camp(func(camp: GroundfallCamp) -> String:
		var last: float = 0.0
		for size: String in GroundfallProps.SIZES:
			var high: float = camp._geralds[size].get_aabb().end.y
			if high < last * 1.2:
				return "The %s Gerald should stand well over the one before: %.2f m, %.2f m" % [size, high, last]
			last = high
		return "")


func test_the_pods_hatch_swings_on_its_hinge() -> String:
	return _with_camp(func(camp: GroundfallCamp) -> String:
		_accept(GroundfallCase.QUEST)
		var hinge: Vector3 = GroundfallProps.hatch_at(0.0) + Vector3(GroundfallProps.HINGE_X, 0, 0)
		for landed: bool in [false, true]:
			GameState.groundfall_state = LANDED.duplicate(true) if landed else {}
			camp.refresh()
			if not camp._hatch.is_visible_in_tree():
				return "The hatch should be on show (landed: %s)." % landed
			var want: float = GroundfallCamp.HATCH_OPEN_DEG if landed else GroundfallCamp.HATCH_AJAR_DEG
			if not is_equal_approx(camp._hatch.rotation_degrees.y, -want):
				return "The hatch should be turned %.0f degrees, not %.0f." % [want, -camp._hatch.rotation_degrees.y]
			var held: Vector3 = camp._hatch.transform * Vector3(GroundfallProps.HINGE_X, 0, 0)
			if held.distance_to(hinge) > 0.001:
				return "The hatch came %.2f m off its hinge at %.0f degrees." % [held.distance_to(hinge), want]
		return "")
