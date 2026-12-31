extends RefCounted

const Q := preload("res://scripts/quest/pim_map_quest.gd")
const ID := Q.ID
const HOST := GameState.HOST_PLAYER_ID
const ZONE := OlympusDepth.ZONE
const Offers := preload("res://tests/test_load_offers.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const Breakfast := preload("res://tests/test_breakfast.gd")
const PIN_PATH := "user://pim_map_pin_test.cfg"
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_bearings_and_chalk() -> String:
	var data := Q.tune()
	if data.forward != [40.0, 95.0, 148.0] or data.back != [220.0, 283.0, 320.0]:
		return "The six sights changed."
	for i: int in 3:
		var error: int = data.back[i] - data.forward[i] - 180
		var leg := Q.stop(i + 1) - Q.stop(i)
		var angle := rad_to_deg(atan2(leg.x, -leg.z))
		if error != [0, 8, -8][i] or not is_equal_approx(angle, float([40, 95, 140][i])):
			return "Check the sights and chalk on leg " + str(i)
	return "" if Q.bearing() == data.back[2] - 180 and Q.bearing() == data.forward[2] - 8 else "Wrong correction."

func _farm(body: Callable) -> String:
	var held := [GameClock.elapsed_days, GameClock.morning_waits, FarmCommands.guest]
	GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 7)
	GameClock.morning_waits = true
	FarmCommands.guest = false
	var farm: Node = Offers.GameStateScript.new()
	farm._set_up_farm(77)
	farm.walkers_node = Walkers.new()
	Offers._before_pim_map(farm)
	var result: Variant = body.call(farm)
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = held[0]
	GameClock.morning_waits = held[1]
	FarmCommands.guest = held[2]
	return result if result is String else "Test stopped early."

func _borrow(farm: Node) -> bool:
	farm.side_quests()
	var at := SecondCase.spot("pim")
	farm._walkers().stand(HOST, Vector3(at.x, 0, at.y))
	return farm.side_step(ID, "talk").ok and farm.side_state[ID].stage == "asked"

func _stand(farm: Node, i: int, who: String = HOST) -> void:
	var at := Q.stop(i)
	farm.rover_zone = ZONE
	farm.player_places[who] = [ZONE, 0]
	farm._walkers().out.erase(who)
	farm._walkers().in_zone[who] = {"zone": ZONE, "depth": 0, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}

func _sights(farm: Node, count: int = 4) -> bool:
	if not _borrow(farm):
		return false
	for i: int in count:
		_stand(farm, i)
		if not farm.side_read(ID, i).ok or farm.side_state[ID].stage != ("sighted" if i == 3 else "asked"):
			return false
	return true

func test_both_gates() -> String:
	return _farm(func(farm: Node) -> String:
		farm.zones_unlocked.erase(ZONE)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before Olympus."
		farm.zones_unlocked.append(ZONE)
		farm.quest_state[GalleryQuests.ID].done = -1
		farm.side_state[GalleryQuests.ID].stage = "halved"
		farm.side_quests()
		return "Offered before hide and seek." if farm.quest_state.has(ID) else "")

func test_three_endings() -> String:
	var endings := {"warning": "warned", "rock": "explained", "magnet": "drawn"}
	for pick: String in endings:
		var why := _farm(func(farm: Node) -> String:
			var before := [farm.lab_xp, farm.credits, farm.quest_point_total(HOST), GameClock.elapsed_days]
			var answer: float = {"warning": 139.5, "rock": 140.0, "magnet": 140.5}[pick]
			if not _sights(farm) or not farm.side_answer(ID, 1002).ok or not farm.side_answer(ID, answer).ok:
				return "Stopped at %s for %s" % [farm.side_state[ID], pick]
			var reply: Dictionary = farm.side_choose(ID, pick)
			if not reply.ok or reply.line != Q.line(endings[pick]) or farm.side_state[ID].pick != pick \
					or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, pick).ok:
				return "Check ending " + pick
			if [farm.lab_xp - 80, farm.credits, farm.quest_point_total(HOST) - 1, GameClock.elapsed_days] != before:
				return "Check reward " + pick
			return "")
		if why != "":
			return why
	return ""

func test_wrong_answers() -> String:
	return _farm(func(farm: Node) -> String:
		if not _sights(farm):
			return "Missing sights."
		for guess: float in [1000, 1001, 1003, 1002, 150, 148, 139.49, 140.51]:
			var stage: String = farm.side_state[ID].stage
			var time: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, guess)
			if guess == 1002:
				if not reply.ok or farm.side_state[ID].stage != "found":
					return "Whale failed after a miss."
				continue
			var hint := Q.words("why" if stage == "found" else ("lunch" if guess == 1003 else "ends"))
			if Q.card(farm.side_state[ID], 3).hint != hint or reply.ok or reply.line != hint or hint.contains("{") or farm.side_state[ID].stage != stage \
					or farm.side_answer(ID, guess).ok or not is_equal_approx(GameClock.elapsed_days, time + SideCase.WRONG_DAYS):
				return "Check feedback or time for %s: %s" % [guess, reply]
		return "" if farm.side_answer(ID, 140).ok else "Correct answer refused.")

func test_wrong_place() -> String:
	return _farm(func(farm: Node) -> String:
		farm.side_quests()
		if farm.side_step(ID, "talk").ok or not _borrow(farm) or farm.side_read(ID, 0).ok:
			return "Check the ship."
		_stand(farm, 0)
		farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Q.stop(1))
		if farm.side_read(ID, 1).ok:
			return "Used the parked rover instead of the walker."
		farm.player_places[HOST] = [ZONE, 1]
		if farm.side_read(ID, 0).ok:
			return "Read from below."
		_stand(farm, 0)
		farm._walkers().in_area[HOST] = {"area": OlympusCrawl.ID}
		if farm.side_read(ID, 0).ok:
			return "Read from a crawl."
		farm._walkers().in_area.clear()
		for i: int in 4:
			_stand(farm, i)
			if not farm.side_read(ID, i).ok:
				return "Missing stop."
		for task: Array in [["side_answer", 1002.0], ["side_answer", 140.0], ["side_choose", "rock"]]:
			farm.player_places[HOST] = [ZonePresence.FARM, 0]
			if farm.call(task[0], ID, task[1]).ok:
				return "Answered from home."
			_stand(farm, 3)
			if not farm.call(task[0], ID, task[1]).ok:
				return "Could not answer at Lunch."
		return "")

func test_old_and_midway_saves() -> String:
	return _farm(func(farm: Node) -> String:
		if not _sights(farm, 2):
			return "Could not reach Boot."
		var save: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var why: String = farm.farm_from_dict(save.duplicate(true))
		if why != "" or farm.side_state[ID].found != 3:
			return "Lost the first two stops. " + why
		_stand(farm, 2)
		if not farm.side_read(ID, 2).ok:
			return "Could not resume."
		save.quest_state.erase(ID)
		save.side_state.erase(ID)
		save.quests_known.erase(ID)
		why = farm.farm_from_dict(save)
		return why if farm.side_state[ID] == SideCase.EMPTY else "Old book had progress.")

func test_guest_answers_at_whale() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 7)
		Offers._before_pim_map(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		net._walk(who, SecondCase.spot("pim"))
		for i: int in [-1, 0, 1, 3, 2]:
			if i >= 0:
				_stand(farm, i, who)
			var page := Q.card(farm.side_state[ID], i)
			var done: Variant = net._ask(guest, page.action, [ID, page.choices.keys()[0]])
			if not (done is Dictionary and done.ok):
				return "Guest stopped at %d: %s" % [i, done]
		var question := Q.card(farm.side_state[ID], 2)
		var reply: Variant = net._ask(guest, question.action, [ID, question.choices.find_key("Whale")])
		if not (reply is Dictionary and reply.ok) or farm.side_state[ID].stage != "found" or farm.side_state[ID].by != who:
			return "Guest could not identify Whale: %s" % [reply]
		var found: Dictionary = farm.side_state[ID].duplicate()
		farm.player_places[who] = [ZonePresence.FARM, 0]
		reply = net._ask(guest, &"side_answer", [ID, 140.0])
		if not (reply is Dictionary) or reply.ok or farm.side_state[ID] != found:
			return "A guest at home was not refused: %s" % [reply]
		_stand(farm, 2, who)
		reply = net._ask(guest, &"side_answer", [ID, 140.0])
		if not (reply is Dictionary and reply.ok) or farm.side_state[ID].stage != "fixed":
			return "Guest could not give the bearing: %s" % [reply]
		reply = net._ask(guest, Q.card(farm.side_state[ID], 2).get("action", &"side_choose"), [ID, "rock"])
		if not (reply is Dictionary and reply.ok) or farm.side_state[ID].stage != "named" or farm.side_state[ID].pick != "rock" \
				or not QuestEngine.is_done(farm, ID):
			return "Guest could not finish the map: %s" % [reply]
		net._host_sync.send_farm()
		return "" if net._both(func() -> bool: return guest.commands.state.side_state[ID] == farm.side_state[ID]) else "Guest lost the answer.")


## One world seed for each of the hall's outlines.
static func _seeds() -> Array[int]:
	var by_outline := {}
	var world_seed := 1
	while by_outline.size() < OlympusDepth.HUB_PLANS.size():
		by_outline.get_or_add(ZoneDepth.hub_variant(ZONE, world_seed), world_seed)
		world_seed += 1
	var out: Array[int] = []
	for i: int in OlympusDepth.HUB_PLANS.size():
		out.append(by_outline[i])
	return out


## Builds the real hall under `world_seed`, with the finished map and the camp open.
func _in_hub(world_seed: int, body: Callable) -> String:
	var held := [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout.duplicate(true), CoopWalkers.out.duplicate(true)]
	var result: String = await StateHelper.new()._with_state(func() -> String:
		GameState.world_seed = world_seed
		GameState.rover_zone = ZONE
		GameState.rover_depth = 0
		GameState.camps_open.assign([ZONE])
		GameState.side_state[ID] = SideCase.EMPTY.merged({"stage": "named", "found": Q.ALL, "pick": "rock"}, true)
		CoopWalkers.out.clear()
		ZoneDepth.set_local(0, {})
		var hub: OlympusHub = load("res://scenes/olympus_caves.tscn").instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(hub)
		var problem: String = body.call(hub)
		hub.get_parent().remove_child(hub)
		hub.free()
		return problem)
	ZoneDepth.local_zone = held[0]
	ZoneDepth.local_depth = held[1]
	ZoneDepth.local_layout = held[2]
	CoopWalkers.out = held[3]
	return result


static func _floor(world_seed: int, at: Vector3) -> bool:
	var grid := OlympusDepth.hub_grid_for(world_seed)
	var cell := Vector2i(roundi(at.x / TunnelRock.CELL_M + (grid[0].length() - 1) * 0.5),
		roundi(at.z / TunnelRock.CELL_M + (grid.size() - 1) * 0.5))
	return grid[cell.y][cell.x] in ".AB"


func test_marks_are_reachable_in_every_outline() -> String:
	var spots := {0: Q.stop(0), 1: Q.stop(1), 2: Q.stop(2), 3: Q.stop(3), PimChalk.BOARD: PimChalk.board_at()}
	var problems: Array[String] = []
	for world_seed: int in _seeds():
		var why: String = await _in_hub(world_seed, func(hub: OlympusHub) -> String:
			var bad: Array[String] = []
			for id: int in spots:
				var at: Vector3 = spots[id]
				# The middle and the rim of everywhere this mark answers from.
				for i: int in 25:
					var p := at if i == 0 else at + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0) * float(Q.tune().reach_m)
					if OlympusDepth.near_hatch(p) or OlympusDepth.near_sign(p) or OlympusCrawl.near_hub_hatch(p) \
							or Camp.near(ZONE, p) or GameState.within_reach(p, GameState.TUNNEL_EXIT):
						bad.append("%d shares its reach at %s" % [id, p])
						break
				if not _floor(world_seed, at) or OlympusLook.in_hub_block(world_seed, at, Q.tune().reach_m):
					bad.append("%d is off the floor or in a block" % id)
				hub._rover.global_position = at
				var near := hub._olympus_near()
				if near.get("kind") != "chalk" or near.get("id") != id:
					bad.append("%d answers %s" % [id, near])
			return "; ".join(bad))
		if why != "":
			problems.append("Outline %d: %s" % [ZoneDepth.hub_variant(ZONE, world_seed), why])
	return " | ".join(problems)


func test_flat_rover_on_a_mark_gets_the_tow() -> String:
	return await _in_hub(_seeds()[0], func(hub: OlympusHub) -> String:
		GameState.rover_fuel[GameState._tank_id(hub._rover.rover_id)] = 0.0
		for at: Vector3 in [Q.stop(0), Q.stop(1), Q.stop(2), Q.stop(3), PimChalk.board_at()]:
			hub._rover.global_position = at
			hub._hub_near = hub._olympus_near()
			hub._resolve_hub()
			var verb: String = str(hub.verb_target().get("verb", ""))
			if not verb.begins_with(hub.VERB_TOW):
				return "A flat rover at %s is offered '%s'." % [at, verb]
		return "")


func test_an_open_breakfast_log_leaves_the_map_reachable() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var held := [CoopWalkers.out.duplicate(true), QuestPin.path, RoverController.input_blocked]
	QuestPin.path = PIN_PATH
	DirAccess.remove_absolute(PIN_PATH)
	QuestPin.reset()
	var result: String = await StateHelper.new()._with_state(func() -> String:
		Offers._before_pim_map(GameState)
		GameState.side_quests()
		Breakfast.offer(GameState)
		GameState.breakfast_stage = "offered"
		var at := SecondCase.spot("pim")
		CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0, at.y))
		if not BreakfastCase.has_log(GameState) or not PimMapQuest.can_ask(GameState):
			return "Both should be open."
		if PimMapQuest.takes_talk(GameState):
			return "The log comes first when the map is not pinned."
		QuestPin.pin(ID)
		if not PimMapQuest.takes_talk(GameState):
			return "The pinned map should come first."
		QuestPin.unpin()
		if not BreakfastUI.open_for(tree.root):
			return "The log did not open."
		var log_page := tree.get_first_node_in_group(BreakfastUI.GROUP) as BreakfastUI
		var key: Button = StateHelper.new()._find_button(log_page, PimMapQuest.line("verb"))
		if key == null or not key.is_visible_in_tree() or key not in log_page._stops:
			log_page.free()
			return "The log has no way to the map."
		key.pressed.emit()
		var pages := tree.root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is PimMapUI)
		if pages.size() != 1 or not RoverController.input_blocked:
			return "The map page did not open."
		pages[0].free()
		if RoverController.input_blocked:
			return "The farm stayed blocked."
		if not GameState.side_step(ID, "talk").ok:
			return "Could not borrow."
		QuestPin.pin(ID)
		if PimMapQuest.takes_talk(GameState) or PimMapQuest.can_ask(GameState):
			return "After borrowing, Pim opens the log again."
		return "")
	QuestPin.path = held[1]
	QuestPin.reset()
	DirAccess.remove_absolute(PIN_PATH)
	CoopWalkers.out = held[0]
	RoverController.input_blocked = held[2]
	return result


func test_news_from_elsewhere_keeps_the_message() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.side_state[ID] = SideCase.EMPTY.merged({"stage": "asked"}, true)
		var page := PimMapUI.new()
		page.mark = 0
		var old_block := RoverController.input_blocked
		(Engine.get_main_loop() as SceneTree).root.add_child(page)
		page._shell.note.text = SideCase.words("number")
		page._shell.footer.show()
		GameState.side_changed.emit()
		var problem := ""
		if page._shell.note.text != SideCase.words("number") or not page._shell.footer.visible:
			problem = "Another quest's news wiped the message."
		GameState.side_state[ID].found = 1
		GameState.side_changed.emit()
		if problem == "" and (page._shell.note.text != "" or page._shell.footer.visible):
			problem = "An old message stayed on a new page."
		page.free()
		RoverController.input_blocked = old_block
		return problem)
