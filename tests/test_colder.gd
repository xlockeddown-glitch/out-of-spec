extends RefCounted

const Q := preload("res://scripts/quest/gallery_quests.gd")
const G := preload("res://scripts/world/lower_gallery.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Solo := preload("res://tests/test_loud_case.gd")

static func stand(farm: Node, who: String, spot: String) -> void:
	var area: String = SingingCave.ID if spot == "radio" else G.ID
	var at: Vector3 = WalkArea.get_area(area).cell_to_world(G.RADIO if spot == "radio" else G.CELLS[spot])
	farm._walkers().in_area[who] = {"area": area, "pose": [at.x, at.y, at.z, 0.0, 0.0]}

static func offer(farm: Node, nook: int) -> void:
	for seed_number: int in 200:
		farm.set_world_seed(seed_number + 1)
		if Q.second(farm) == nook:
			break
	Offers._done(farm, SomewhereCase.QUEST_ID)
	farm.side_quests()

static func tasks(nook: int) -> Array:
	return [["radio", &"side_step", "talk"], ["lamp", &"side_read", 0], ["A", &"side_read", 1],
		["A", &"side_answer", 1.9 if nook % 2 else 2.1], ["A", &"side_read", 2], ["B", &"side_read", 3],
		["1", &"side_answer", 1.0], ["C", &"side_read", 7], ["A", &"side_read", 5], [str(nook), &"side_answer", float(nook)]]

func test_way_back_to_the_cave() -> String:
	for step: String in Q.new().stages():
		if QuestGuide.place_of(Q.ID, step) != "nana_cave":
			return "Lost the way back to the cave at " + step
	return ""

func test_every_hide() -> String:
	for nook: int in range(2, 10):
		var why: String = Solo.new()._with(_play.bind(nook))
		if why != "":
			return why
	return ""

func _play(farm: Node, who: String, nook: int) -> String:
	farm.side_quests()
	if farm.quest_state.has(Q.ID):
		return "Offered too soon."
	offer(farm, nook)
	var now: float = GameClock.elapsed_days
	var xp: int = farm.lab_xp
	var cr: int = farm.credits
	var points: int = QuestEngine.points_of(farm, who)
	if not farm.quest_state.has(Q.ID) or Q.second(farm) != nook:
		return "Wrong offer or seed."
	for task: Array in tasks(nook):
		stand(farm, who, task[0])
		if task[1] == &"side_answer":
			var page: Dictionary = Q.card(farm.side_state[Q.ID], task[0], farm)
			if task[0] != "A" and (page.action != &"side_answer" or not page.choices.has(task[2]) or not page.choices.keys()[0] is float):
				return "Missing curtain choice."
			if task[0] == "1" and (not str(page.lines).contains("never meet") or str(page.lines).contains("Nook 2")):
				return "Lost the short rings or kept an old hint."
		var answer: Dictionary = farm.call(task[1], Q.ID, task[2], who)
		if not answer.ok or (task[1] == &"side_read" and task[2] == 1 and answer.line != "BALLAST: Six, about."):
			return "%s failed at %s with %s." % [nook, task, answer]
	if not QuestEngine.is_done(farm, Q.ID) or GameClock.elapsed_days != now or farm.credits != cr or farm.lab_xp != xp + 80 or QuestEngine.points_of(farm, who) != points + 1:
		return "Wrong reward or cost."
	return ""

func test_guards_and_paid_hints() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		offer(farm, 7)
		var now: float = GameClock.elapsed_days
		stand(farm, who, "radio")
		for busy: String in ["offered", "read_one", "read_two"]:
			farm.breakfast_stage = busy
			if farm.side_step(Q.ID, "talk").line != Q.line("busy"):
				return "Breakfast needs Pim."
		farm.breakfast_stage = ""
		for task: Array in tasks(7).slice(0, 3):
			stand(farm, who, "A")
			if farm.side_answer(Q.ID, 2.0).ok or GameClock.elapsed_days != now:
				return "Early answer counted."
			stand(farm, who, task[0])
			if not farm.call(task[1], Q.ID, task[2]).ok:
				return "Missing setup."
		var card: Dictionary = Q.card(farm.side_state[Q.ID], "A", farm)
		if Q.line("ratio") in card.lines or card.unit != "meters" or not card.lines[0].contains("12.0 meters"):
			return "Free hint or missing units."
		for miss: Array in [[0.0, "Divide what"], [0.4, "Undo"], [0.6, "Undo"], [1.0, "Six,"], [6.0, "six more"], [3.0, "Divide what"]]:
			var issue: String = _miss(farm, miss[0], miss[1])
			if issue != "":
				return issue
		if not farm.side_answer(Q.ID, 2.0).ok:
			return "Could not retry."
		for bit: int in [2, 5]:
			stand(farm, who, "A")
			if not farm.side_read(Q.ID, bit).ok:
				return "No reading."
			now = GameClock.elapsed_days
			stand(farm, who, "1")
			if farm.side_answer(Q.ID, 1.0).line != Q.line("posts") or GameClock.elapsed_days != now:
				return "One post counted."
			stand(farm, who, "B")
			if not farm.side_read(Q.ID, bit + 1).ok or farm.side_answer(Q.ID, 1.0).ok or GameClock.elapsed_days != now:
				return "Looked from a distance."
			stand(farm, who, "2" if bit == 2 else "1")
			var issue: String = _miss(farm, 2.0 if bit == 2 else 1.0, "post B" if bit == 2 else "Nook 1")
			if issue != "":
				return issue
			if bit == 2:
				stand(farm, who, "1")
				if not farm.side_answer(Q.ID, 1.0).ok:
					return "Pim did not bolt."
		return "")

func _miss(farm: Node, value: float, part: String) -> String:
	var before: float = GameClock.elapsed_days
	var reply: Dictionary = farm.side_answer(Q.ID, value)
	if reply.ok or not reply.line.contains(part) or absf((GameClock.elapsed_days - before) * 1440 - 60) > 1e-7:
		return "Wrong hint or cost for %s: %s." % [value, reply]
	var paid: float = GameClock.elapsed_days
	if farm.side_answer(Q.ID, value) != reply or GameClock.elapsed_days != paid:
		return "Repeated guess cost another hour."
	var copy: Node = Offers.new()._farm()
	var why: String = copy.farm_from_dict(Offers.new()._saved(farm))
	if why == "" and (Q.second(copy) != Q.second(farm) or reply.line not in Q.card(copy.side_state[Q.ID], "map", copy).lines):
		why = "Lost a hint on load."
	copy.free()
	return why

func test_paid_hint_preserves_the_margin() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		offer(farm, 7)
		# From B, 23.3 meters is outside 22 plus or minus one. Rounding to 23 hides the miss.
		for task: Array in tasks(7).slice(0, 7) + [["B", &"side_read", 6], ["C", &"side_read", 7]]:
			stand(farm, who, task[0])
			if not farm.call(task[1], Q.ID, task[2], who).ok:
				return "Could not ask B and C in the second round."
		stand(farm, who, "6")
		return _miss(farm, 6.0, "23.3 meters"))

func test_loading_a_copy_leaves_the_live_farm_alone() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		var tubes: GDScript = preload("res://scripts/world/tuning_tubes.gd")
		var kept: Array = tubes.evening.duplicate()
		var last_ms: int = Q._last_ms
		Q._last_farm = farm.get_instance_id()
		Q._last_ms = 5000
		tubes.evening = [1]
		var copy: Node = Offers.new()._farm()
		var why: String = copy.farm_from_dict(Offers.new()._saved(farm))
		copy.free()
		if why == "" and (Q._last_farm != farm.get_instance_id() or Q._last_ms != 5000 or tubes.evening != [1]):
			why = "Loading a copy farm wiped the live farm's race state or evening tune."
		if why == "" and farm == GameState:
			why = farm.farm_from_dict(Offers.new()._saved(farm))
			if why == "" and (Q._last_farm != 0 or Q._last_ms != 0 or not tubes.evening.is_empty()):
				why = "Loading the live farm kept a stale race or evening tune."
		tubes.evening = kept
		Q._last_ms = last_ms
		return why)

func test_old_save_and_day_zero() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		GameClock.elapsed_days = -0.25
		var saved: Dictionary = Offers.new()._saved(farm)
		saved.erase("side_state")
		var copy: Node = Offers.new()._farm()
		var why: String = copy.farm_from_dict(saved)
		if why == "" and copy.side_state[Q.ID] != SideCase.EMPTY:
			why = "Old farm invented progress."
		copy.free()
		return why)

func test_pim_has_one_place() -> String:
	var held: Array = [GameState.side_state, GameState.second_state, GameState.quest_state, GameState.breakfast_stage, GameClock.elapsed_days]
	GameState.side_state = SideCase.clean()
	GameState.second_state = SecondCase.clean()
	GameState.second_state[SomewhereCase.KEY] = SomewhereCase.clean()
	GameState.quest_state = {SecondCase.QUEST_ID: {}}
	GameState.breakfast_stage = ""
	var main := preload("res://scripts/main_farm.gd").new()
	var out := CoopWalkers.out.duplicate(true)
	var pim := ClaimPatch.ground(SecondCase.spot(BreakfastCase.KEEPER))
	CoopWalkers.stand(GameState.local_player_id, pim)
	var ship := QuillShip.build()
	(Engine.get_main_loop() as SceneTree).root.add_child(ship)
	var why: String = ""
	for choice: String in SomewhereCase.CHOICES:
		SomewhereCase.of(GameState.second_state).choice = choice
		for stage: String in ["", "agreed", "halved", "bolted", "found"]:
			GameState.side_state[Q.ID].stage = stage
			GameState.side_changed.emit()
			for minute: int in [599, 600, 959, 960]:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(7, minute / 60.0)
				ship._process(0)
				var away: bool = stage in ["agreed", "halved", "bolted"] or (stage == "found" and minute in [600, 959])
				for child: String in ["NameTag", "CuteBlobShadow"]:
					if ship._pim.get_node(child).is_visible_in_tree() == away:
						why = "Wrong ship " + child
				if main._second_target().get("who", "") != ("" if away else BreakfastCase.KEEPER):
					why = "Wrong ship prompt at %s, %d." % [stage, minute]
				if Q.pim_in_gallery(GameState) != away or ship._away.visible != away or ship._pim.visible == away or (away and ship._pim.get_node("Solid").collision_layer != 0):
					why = "Lost Pim at %s, %s, %d." % [choice, stage, minute]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
		CoopWalkers.stand(GameState.local_player_id, pim + Vector3.LEFT)
		if main._second_target().get("who") != SecondCase.CLOCK_KEEPER:
			why = "The board took Ballast's prompt."
		CoopWalkers.stand(GameState.local_player_id, pim)
		GameState.quest_state[BreakfastCase.QUEST_ID] = {"done": -1}
		for busy: String in ["offered", "read_one", "read_two"]:
			GameState.breakfast_stage = busy
			GameState.breakfast_changed.emit()
			if Q.pim_in_gallery(GameState) or not ship._pim.visible or main._second_target().get("second") != "breakfast":
				why = "Breakfast lost Pim."
		GameState.breakfast_stage = ""
	ship.free()
	main.free()
	CoopWalkers.out = out
	GameState.side_state = held[0]
	GameState.second_state = held[1]
	GameState.quest_state = held[2]
	GameState.breakfast_stage = held[3]
	GameClock.elapsed_days = held[4]
	return why

func test_bolt_stays_on_floor() -> String:
	for n: int in range(2, 10):
		var last: Vector2i = G.CELLS["1"]
		var path: Array[Vector2i] = G.route(n)
		if path.size() < 8 or path.size() > 12 or path.front() != last:
			return "Wrong dash to %d." % n
		for cell: Vector2i in path.slice(1):
			if last.distance_to(cell) != 1 or WalkArea.get_area(G.ID).char_at(cell) != WalkArea.FLOOR:
				return "Pim left the path to %d." % n
			last = cell
	return ""

func test_sixty_days_after_load() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		var copy: Node = Offers.new()._farm()
		var why: String = copy.farm_from_dict(Offers.new()._saved(farm))
		var last: int = 0
		for day: int in 60:
			var nook: int = Q.daily_nook(farm, day)
			if nook == last or nook < 1 or nook > 9 or nook != Q.daily_nook(copy, day):
				why = "Repeated or changed on day %d." % day
			last = nook
		copy.free()
		return why)

func test_load_after_the_bolt_while_breakfast_waits() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		offer(farm, 8)
		for task: Array in tasks(8).slice(0, 7):
			stand(farm, who, task[0])
			if not farm.call(task[1], Q.ID, task[2]).ok:
				return "Could not start the bolt."
		var issue: String = farm.farm_from_dict(Offers.new()._saved(farm))
		if issue != "":
			return issue
		farm.breakfast_stage = "offered"
		if not Q.pim_in_gallery(farm) or not Q.readings(farm.side_state[Q.ID], farm).is_empty():
			return "Breakfast interrupted an open hunt or old rings returned."
		for task: Array in tasks(8).slice(7):
			stand(farm, who, task[0])
			if not farm.call(task[1], Q.ID, task[2]).ok:
				return "The hunt was stuck after loading at " + str(task)
		return "" if QuestEngine.is_done(farm, Q.ID) and not Q.pim_in_gallery(farm) else "Breakfast never got Pim back.")
