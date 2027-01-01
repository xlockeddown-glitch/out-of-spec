extends RefCounted
## Slice 571: everyday talk, gifts and three small questions with Hester and Desmond at the Umbra camp.

const Meters := preload("res://tests/test_umbra_meters.gd")
const Pages := preload("res://tests/test_umbra_pages.gd")
const TextSize := preload("res://tests/test_text_size.gd")
const Q := preload("res://scripts/quest/umbra_quests.gd")
## Each stage of the story and the quest that is open in it.
const OPEN: Dictionary[String, String] = {"": Q.PONCHO, "camped": Q.PONCHO, "viewed": Q.BLINK, "blinked": Q.LINE,
	"timed": Q.EDGE, "centered": Q.WIDEST, "sided": Q.DARK, "dark": ""}
## The stage each question can first be asked in.
const FIRST: Dictionary[String, String] = {"viewer": "blinked", "lamp": "timed", "seats": "sided"}
## The dark lines that know about the lamp.
const KNEW: Array[int] = [16, 18, 24]

var _meters := Meters.new()
var _net := _meters._net
var _pages := Pages.new()


func _entry(done: bool) -> Dictionary:
	return {"accepted": 5, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": 6 if done else -1}


## The Society's story at `stage`, with its quest open or, with `open` false, everything so far done.
func _at_stage(farm: Node, stage: String, open: bool = true) -> void:
	farm.quest_state = {"shuttle_exam": _entry(true)}
	for id: String in [Q.PONCHO, Q.BLINK, Q.LINE, Q.EDGE, Q.WIDEST, Q.DARK]:
		if open and id == OPEN[stage]:
			farm.quest_state[id] = _entry(false)
			break
		if not open and id == OPEN[stage] and stage != "":
			break
		farm.quest_state[id] = _entry(true)
	var state: Dictionary = UmbraCase.clean()
	state.stage = stage
	farm.umbra_state = state


func _visit(farm: Node, walkers: Node, npc: String) -> void:
	_meters._stand(walkers, farm.local_player_id, Q.spot(UmbraTalk.PEOPLE.find(npc)))


## Every line the two can say about the story to somebody who has given these answers.
func _said(farm: Node, npc: String, who: String) -> Array[String]:
	var out: Array[String] = [UmbraTalk.now_line(farm, npc, who)]
	for day: int in [20, 21]:
		out.append(UmbraTalk.later_line(farm, npc, who, day))
	for day: int in range(20, 60):
		out.append(NpcMoods.after_line(farm, npc, who, day))
	for mood: Dictionary in NpcMoods.definition(npc).moods.values():
		out.append_array(mood.lines + mood.friend_lines)
	return out


func test_nobody_talks_before_the_society_comes() -> String:
	return _meters._alone(func(farm: Node, walkers: Node, _heard: Array[int]) -> String:
		for npc: String in UmbraTalk.PEOPLE:
			_visit(farm, walkers, npc)
			if farm.npc_reach_problem(npc) != Q.words("closed") or farm.talk_to_npc(npc) == "" or farm.npc_gift(npc, "lensberry") == "":
				return "%s talked before the camp opened." % npc
			if UmbraTalk.now_line(farm, npc, farm.local_player_id) != "" or UmbraTalk.business(farm, npc):
				return "%s had words ready before the camp opened." % npc
			_at_stage(farm, "")
			if farm.npc_reach_problem(npc) != "" or farm.talk_to_npc(npc) != "":
				return "%s can't be talked to in the open camp." % npc
			_meters._stand(walkers, farm.local_player_id, Vector2.ZERO)
			if farm.npc_reach_problem(npc) != UmbraMeters.line("too_far"):
				return "%s can be talked to from across the farm." % npc
			walkers.out.erase(farm.local_player_id)
			if farm.npc_reach_problem(npc) != UmbraMeters.line("on_foot") or farm.npc_reach_problem(npc, farm.MANAGER_ID) == "":
				return "%s talked to a rover or the manager." % npc
			farm.quest_state = {}
		return "")


func test_quest_business_comes_first_at_every_stage() -> String:
	return _meters._alone(func(farm: Node, walkers: Node, _heard: Array[int]) -> String:
		var who: String = farm.local_player_id
		for stage: String in OPEN:
			for open: bool in [true, false]:
				_at_stage(farm, stage, open)
				var due: bool = stage == "" or (open and stage != "dark")
				if UmbraTalk.business(farm, "hester") != due or UmbraTalk.business(farm, "desmond"):
					return "Business at '%s', quest open %s, should be %s." % [stage, open, due]
				# The key goes to one page or the other. The everyday talk can be had either way.
				for npc: String in UmbraTalk.PEOPLE:
					_visit(farm, walkers, npc)
					if farm.npc_reach_problem(npc) != "":
						return "No everyday talk with %s at '%s'." % [npc, stage]
					if (UmbraTalk.now_line(farm, npc, who) == "") != (npc == "hester" and due):
						return "%s's own line at '%s' is '%s'." % [npc, stage, UmbraTalk.now_line(farm, npc, who)]
		return "")


func test_every_gift_exists_and_gets_its_line() -> String:
	var lines: Dictionary[String, Dictionary] = {
		"hester": {"lensberry": "", "lantern_toast": "It's round and dark at the edges, just like an eclipse! You do listen.", "dust_turnip": "Thank you, dear. Pop it in the tin.",
			"five_alarm_chilli": "My eyes are streaming, dear, and I need them for the eclipse."},
		"desmond": {"berry_broth": "It's nice and warm. I'll just hold it for a while.", "dust_turnip": "Thank you. I'll find a place for it.",
			"bubble_pods": "Thank you. Those are the ones that pop, aren't they? It's just that I sleep in that tent."},
	}
	return _meters._alone(func(farm: Node, walkers: Node, _heard: Array[int]) -> String:
		_at_stage(farm, "camped")
		for npc: String in UmbraTalk.PEOPLE:
			var gifts: Dictionary = NpcMoods.definition(npc).gifts
			for id: String in gifts.liked + gifts.disliked:
				if farm.crop(id).is_empty():
					return "%s's gift %s is no crop." % [npc, id]
			for id: String in gifts.dishes.liked.keys() + gifts.dishes.disliked.keys():
				if Cooking.recipe(id).is_empty():
					return "%s's gift %s is no dish." % [npc, id]
			for id: String in lines[npc]:
				if farm.crop(id).is_empty() and Cooking.recipe(id).is_empty():
					return "%s doesn't exist." % id
				var reply: String = NpcMoods.gift_reply(npc, id)
				if reply == "" or (lines[npc][id] != "" and reply != lines[npc][id]):
					return "%s says '%s' to %s." % [npc, reply, id]
			_visit(farm, walkers, npc)
			farm.harvest_bin.assign([{"crop_id": "bubble_pods", "in_spec": true}, {"crop_id": "bubble_pods", "in_spec": true}])
			if farm.npc_gift(npc, "bubble_pods") != "" or farm.harvest_bin.size() != 1 or farm.npc_gift(npc, "bubble_pods") == "":
				return "%s should take one gift a day." % npc
			if int(NpcMoods.bond(farm, npc, farm.local_player_id).friendship) < 1:
				return "A gift to %s did nothing for the friendship." % npc
		return "")


func test_each_question_is_answered_once_and_kept() -> String:
	return _meters._alone(func(farm: Node, walkers: Node, _heard: Array[int]) -> String:
		var who: String = farm.local_player_id
		for id: String in FIRST:
			var npc: String = UmbraTalk.TOPICS[id]
			for pick: int in [1, 2]:
				farm.npc_bonds = {}
				_visit(farm, walkers, npc)
				if id == "seats":  # He has one thing to ask at a time.
					_at_stage(farm, "sided")
					if farm.npc_choose(npc, "umbra_seats_1") == "" or farm.npc_choose(npc, "umbra_lamp_2") != "":
						return "The seats came before the lamp."
				for stage: String in OPEN:
					_at_stage(farm, stage)
					var early: bool = UmbraCase.ORDER.find(stage) < UmbraCase.ORDER.find(FIRST[id])
					var over: bool = stage == "dark" and id != "viewer"
					if (UmbraTalk.topic(farm, npc, who) == id) == (early or over):
						return "%s at '%s': %s." % [id, stage, UmbraTalk.topic(farm, npc, who)]
					if (early or over) and farm.npc_choose(npc, "umbra_%s_%d" % [id, pick]) == "":
						return "%s was answered at '%s'." % [id, stage]
				_at_stage(farm, FIRST[id])
				for wrong: String in ["umbra_%s_0" % id, "umbra_%s_3" % id, "umbra_", "umbra_nothing_1"]:
					if farm.npc_choose(npc, wrong) == "":
						return "%s was taken." % wrong
				var state: Dictionary = farm.umbra_state.duplicate(true)
				var friends: int = int(NpcMoods.bond(farm, npc, who).friendship)
				var xp: int = farm.lab_xp
				if farm.npc_choose(npc, "umbra_%s_%d" % [id, pick]) != "" or UmbraTalk.answer(farm, id, who) != pick:
					return "%s: answer %d wasn't kept." % [id, pick]
				if farm.npc_choose(npc, "umbra_%s_%d" % [id, 3 - pick]) == "" or UmbraTalk.topic(farm, npc, who) == id:
					return "%s was asked twice." % id
				if farm.umbra_state != state or farm.lab_xp != xp or int(NpcMoods.bond(farm, npc, who).friendship) != friends:
					return "%s changed more than words." % id
				if UmbraTalk.answer(farm, id, "player_2") != 0:
					return "%s was answered for a friend." % id
				var other: Node = _meters._farm()
				var fault: String = other.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
				var kept: int = UmbraTalk.answer(other, id, who)
				other.free()
				if fault != "" or kept != pick:
					return "%s after loading is %d: %s." % [id, kept, fault]
				farm.npc_bonds[who][npc].fired["umbra:" + id] = 7
				if UmbraTalk.answer(farm, id, who) != 0:
					return "A bad answer counts."
		return "")


func test_an_old_save_without_the_two_loads() -> String:
	return _meters._alone(func(farm: Node, _walkers: Node, _heard: Array[int]) -> String:
		_at_stage(farm, "blinked")
		var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		for npc: String in UmbraTalk.PEOPLE:
			(old.get("npc_moods", {}) as Dictionary).erase(npc)
		var fault: String = farm.farm_from_dict(old)
		if fault != "":
			return fault
		for npc: String in UmbraTalk.PEOPLE:
			if NpcMoods.view(farm, npc).mood != NpcMoods.definition(npc).normal_mood or UmbraTalk.later_line(farm, npc, farm.local_player_id, 21) == "" and npc == "hester":
				return "%s has nothing to say on an old farm." % npc
		return "")


func test_host_and_guests_each_answer_for_themselves() -> String:
	return _meters._play(func(farm: Node, one: Node, two: Node) -> String:
		_at_stage(farm, "timed")
		farm.umbra_changed.emit()
		farm.quests_changed.emit()
		var picks: Array = [[_net._host_end, 2], [one, 1], [two, 2]]
		for row: Array in picks:
			_net._walk(_net._id(row[0]), Vector2.ZERO)
			if _net._ask(row[0], &"npc_choose", ["desmond", "umbra_lamp_1"]) == "":
				return "The lamp was seen from home."
			_net._walk(_net._id(row[0]), Q.spot(Q.DESMOND))
			var problem: String = _net._ask(row[0], &"npc_choose", ["desmond", "umbra_lamp_%d" % row[1]])
			if problem != "" or _net._ask(row[0], &"npc_choose", ["desmond", "umbra_lamp_1"]) == "":
				return "An answer once each: %s." % problem
		if not _meters._sent(farm, [one, two]):
			return "The camp was not sent."
		for end: Node in [one, two]:
			var copy: Node = end.commands.state
			if not _net._both(func() -> bool: return picks.all(func(row: Array) -> bool: return UmbraTalk.answer(copy, "lamp", _net._id(row[0])) == row[1])):
				return "A guest has other answers: %s." % copy.npc_bonds
		if not UmbraTalk.knows_lamp(farm, _net._id(one)) or UmbraTalk.knows_lamp(farm, _net._id(two)):
			return "The wrong player knows about the lamp."
		return "")


func test_knowing_about_the_lamp_changes_four_lines() -> String:
	return _meters._alone(func(farm: Node, _walkers: Node, _heard: Array[int]) -> String:
		var lines: Array = DataManager.get_value(UmbraCase.TABLE, "dark/lines", [])
		var changed: Array[String] = []
		_at_stage(farm, "sided")
		NpcMoods.bond(farm, "desmond", "asked", true).fired["umbra:lamp"] = 1
		NpcMoods.bond(farm, "desmond", "left", true).fired["umbra:lamp"] = 2
		for stage: String in OPEN:
			for open: bool in [true, false]:
				_at_stage(farm, stage, open)
				var before: Dictionary = farm.umbra_state.duplicate(true)
				for npc: String in UmbraTalk.PEOPLE:
					var usual: String = UmbraTalk.now_line(farm, npc, "nobody")
					var knows: String = UmbraTalk.now_line(farm, npc, "asked")
					if UmbraTalk.now_line(farm, npc, "left") != usual:
						return "Leaving the lamp alone changed '%s'." % usual
					if knows != usual and knows not in changed:
						changed.append(knows)
				if farm.umbra_state != before:
					return "A line changed the story."
		for at: int in lines.size():
			if at == UmbraDark.REPLY or lines[at].is_empty():
				continue
			var speaker: String = lines[at].keys()[0]
			var usual: String = lines[at][speaker]
			var knows: String = UmbraTalk.dark_line(farm, "asked", at, usual)
			if UmbraTalk.dark_line(farm, "left", at, usual) != usual or UmbraTalk.dark_line(farm, "nobody", at, usual) != usual:
				return "Dark line %d changed for somebody who doesn't know." % at
			if (knows != usual) != (at in KNEW) or (at in KNEW and speaker != "Desmond"):
				return "Dark line %d for somebody who knows: '%s'." % [at, knows]
			if knows != usual:
				changed.append(knows)
		return "" if changed.size() == 4 else "%d lines changed: %s" % [changed.size(), changed])


func test_the_lines_fit_the_stage() -> String:
	# Words of the dark as something seen, and as something still to come.
	var seen: Array[String] = ["i've seen one now", "up on the ledge", "thinking about the ledge", "all the way home", "i sat beside", "lamp off"]
	var waiting: Array[String] = ["i've waited", "in writing", "put myself down"]
	return _meters._alone(func(farm: Node, _walkers: Node, _heard: Array[int]) -> String:
		var spoken: Dictionary[String, bool] = {}
		for pick: int in [0, 1, 2]:
			var who := "player_%d" % (pick + 1)
			for id: String in UmbraTalk.TOPICS:
				if pick != 0:
					NpcMoods.bond(farm, UmbraTalk.TOPICS[id], who, true).fired["umbra:" + id] = pick
			for stage: String in OPEN:
				_at_stage(farm, stage)
				# He can't be by the bags and beside Hester on one page.
				var desmond: String = " ".join(_said(farm, "desmond", who)).to_lower()
				if "stay with the bags" in desmond and "beside hester" in desmond:
					return "At '%s' Desmond sits in two places: %s" % [stage, desmond]
				for npc: String in UmbraTalk.PEOPLE:
					for said: String in _said(farm, npc, who):
						spoken[said.to_lower()] = true
						for word: String in (waiting if stage == "dark" else seen):
							if word in said.to_lower():
								return "At '%s' %s says: %s" % [stage, npc, said]
		# Each word on the lists is in some line, or the list checks nothing.
		for word: String in seen + waiting:
			if not spoken.keys().any(func(said: String) -> bool: return word in said):
				return "Nobody says '%s' at any stage." % word
		return "")


func _talk_page(npc: String) -> ConversationUI:
	for old: Node in _pages._world._tree().get_nodes_in_group(ConversationUI.GROUP):
		old.free()
	if not ConversationUI.open_for(_pages._root(), npc):
		return null
	await _pages._world._frames(4)
	return _pages._world._tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI


func _press(button: Button, how: String) -> void:
	button.grab_focus()
	_pages._press(how, button.get_global_rect().get_center())


func _find(screen: Node, words: String) -> Button:
	for button: Button in screen.find_children("*", "Button", true, false):
		if button.text.get_slice(". ", 1) == words and button.is_visible_in_tree():  # "2. " in front is its key.
			return button
	return null


func _back_and_forth() -> String:
	_at_stage(GameState, "viewed")
	var tree: SceneTree = _pages._world._tree()
	for how: String in ["key", "pad", "mouse"]:
		if not UmbraTalkUI.open_for(_pages._root(), Q.HESTER):
			return "No quest page."
		await _pages._world._frames(4)
		var page := tree.get_first_node_in_group(UmbraPage.GROUP) as UmbraTalkUI
		page._hold_until = 0
		if page._buttons.talk not in page._stops() or page._stops().back() != page._buttons.close:
			return "The way to the talk is not beside Close."
		_press(page._buttons.talk, how)
		await _pages._world._frames(6)
		var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if screen == null or is_instance_valid(page):
			return "'Just talk' by %s did not change the page." % how
		var quest: Button = _find(screen, UmbraTalk.value("quest"))
		if quest == null:
			return "The talk has no way to the quest."
		_press(quest, how)
		await _pages._world._frames(6)
		if is_instance_valid(screen) or tree.get_nodes_in_group(UmbraPage.GROUP).size() != 1:
			return "The way back to the quest by %s did not work." % how
		(tree.get_first_node_in_group(UmbraPage.GROUP) as UmbraTalkUI).close()
		await _pages._world._frames(3)
		if RoverController.input_blocked:
			return "The keys stayed blocked after both pages."
	_at_stage(GameState, "dark")
	var calm: ConversationUI = await _talk_page("hester")
	var none: bool = calm != null and _find(calm, UmbraTalk.value("quest")) == null
	if calm != null:
		calm.free()
	return "" if none else "A quest button with no quest."


func test_each_page_leads_to_the_other() -> String:
	return await _pages._play(false, "viewed", Q.spot(Q.HESTER), _back_and_forth)


func _e_on_the_farm(farm: Node) -> String:
	var world: RefCounted = _pages._world
	# The people come out once the camp has settled with nobody standing in it.
	_at_stage(GameState, "")
	GameState.quests_changed.emit()
	for tick: int in UmbraCamp.SETTLE_FRAMES + 3:
		await world._tree().physics_frame
	await world._frames(3)
	# [stage, who, whether the quest page opens]
	for row: Array in [["", Q.HESTER, true], ["dark", Q.HESTER, false], ["", Q.DESMOND, false], ["dark", Q.DESMOND, false]]:
		_at_stage(GameState, row[0])
		GameState.quests_changed.emit()
		# On the side away from the notice board, which takes E too.
		await world._stand(Q.spot(row[1]) + Q.spot(Q.BOARD).direction_to(Q.spot(row[1])) * 0.8)
		await world._frames(3)
		if farm.verb_target().get("umbra", -1) != row[1]:
			return "At '%s', E beside %d takes %s." % [row[0], row[1], farm.verb_target()]
		_pages._root().push_input(world._press(KEY_E))
		await world._frames(5)
		var quest := world._tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraTalkUI
		var talk := world._tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if (quest != null) != row[2] or (talk != null) == row[2] or (talk != null and talk.npc_id != UmbraTalk.PEOPLE[row[1]]):
			return "At '%s', E beside %d opened %s and %s." % [row[0], row[1], quest, talk]
		(quest if quest != null else talk).close()
		await world._frames(3)
	return ""


func test_e_beside_each_of_them_opens_the_right_page() -> String:
	var saved: Dictionary = _pages._world._saved()
	var farm: Node = await _pages._world._open_farm()
	var got: Variant = await _e_on_the_farm(farm)
	for group: StringName in [UmbraPage.GROUP, ConversationUI.GROUP]:
		for node: Node in _pages._world._tree().get_nodes_in_group(group):
			node.free()
	_pages._world._end_farm(farm)
	_pages._world._put_back(saved)
	return got if got is String else "The test stopped early."


func _answers_on_the_page() -> String:
	for id: String in FIRST:
		var npc: String = UmbraTalk.TOPICS[id]
		for pick: int in [1, 2]:
			GameState.npc_bonds = {}
			_at_stage(GameState, FIRST[id])
			if id == "seats":
				NpcMoods.bond(GameState, npc, GameState.local_player_id, true).fired["umbra:lamp"] = 2
			await _pages._stand(Q.spot(UmbraTalk.PEOPLE.find(npc)))
			var screen: ConversationUI = await _talk_page(npc)
			var button: Button = _find(screen, UmbraTalk.value(id + "/say")[pick - 1]) if screen != null else null
			if button == null:
				return "%s is not on the page." % id
			_press(button, "key")
			await _pages._world._frames(4)
			if screen._reply != UmbraTalk.value(id + "/reply")[pick - 1] or UmbraTalk.answer(GameState, id, GameState.local_player_id) != pick:
				return "%s, answer %d, got '%s'." % [id, pick, screen._reply]
			screen.free()
	return ""


func test_the_questions_on_the_talk_page() -> String:
	return await _pages._play(false, "blinked", Q.spot(Q.HESTER), _answers_on_the_page)


func _fits() -> String:
	var root: Window = _pages._root()
	root.content_scale_size = Vector2i(1152, 648)
	root.content_scale_factor = TextSize.LARGEST
	var size := TextSize.new()
	for stage: String in OPEN:
		_at_stage(GameState, stage)
		for npc: String in UmbraTalk.PEOPLE:
			GameState.npc_bonds = {}
			await _pages._stand(Q.spot(UmbraTalk.PEOPLE.find(npc)))
			var screen: ConversationUI = await _talk_page(npc)
			if screen == null:
				return "No talk with %s at '%s'." % [npc, stage]
			var problem: String = size._outside(screen)
			for label: Label in screen.find_children("*", "Label", true, false):
				if label.is_visible_in_tree() and label.size.x + 1.0 < label.get_minimum_size().x:
					problem = "'%s' is cut." % label.text
			screen.free()
			if problem != "":
				return "%s at '%s': %s" % [npc, stage, problem]
		if UmbraTalk.business(GameState, "hester"):
			await _pages._stand(Q.spot(Q.HESTER))
			UmbraTalkUI.open_for(root, Q.HESTER)
			await _pages._world._frames(4)
			var page := _pages._world._tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraTalkUI
			var problem: String = size._outside(page) if page != null else "it did not open"
			if page != null:
				page.free()
			if problem != "":
				return "Hester's quest page at '%s': %s" % [stage, problem]
	return ""


func test_both_pages_fit_a_phone_with_large_text() -> String:
	return await _pages._play(false, "", Q.spot(Q.HESTER), _fits)


func test_every_line_is_short_enough_for_the_page() -> String:
	var lines: Array[String] = []
	var take: Callable = func(value: Variant, again: Callable) -> void:
		if value is String:
			lines.append(value)
		elif value is Array:
			for part: Variant in value:
				again.call(part, again)
		elif value is Dictionary:
			for key: String in value:
				if key != "_note":
					again.call(value[key], again)
	take.call(DataManager.get_value(UmbraCase.TABLE, "talk", {}), take)
	take.call(DataManager.get_value(UmbraCase.TABLE, "dark/knew", {}), take)
	for npc: String in UmbraTalk.PEOPLE:
		take.call(NpcMoods.definition(npc), take)
	if lines.size() < 120:
		return "Only %d lines were read." % lines.size()
	for said: String in lines:
		if said.length() > 160 or "*" in said.trim_suffix("*") or "—" in said:
			return "Too long or badly marked: %s" % said
	for id: String in UmbraTalk.TOPICS:
		for pair: String in ["say", "reply"]:
			if (UmbraTalk.value("%s/%s" % [id, pair]) as Array).size() != 2:
				return "%s/%s needs two lines." % [id, pair]
		for said: String in UmbraTalk.value(id + "/say"):
			if said.length() > 36:
				return "Too long for a button: %s" % said
	return ""
