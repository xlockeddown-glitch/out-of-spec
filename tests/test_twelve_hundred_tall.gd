extends RefCounted

const NoFirstWeek: GDScript = preload("res://tests/helpers/no_first_week.gd")
const Tall := preload("res://scripts/quest/footnote_quests.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Duel := preload("res://tests/test_loud_case.gd")
const TownTest := preload("res://tests/test_hullabaloo_town.gd")
const ID: String = Tall.ID
const TASKS: Array[Array] = [
	[&"side_step", "talk", HullabalooHub.BUNTING_AT, "asked"],
	[&"side_read", 0, HullabalooHub.OTTO_AT, "asked"],
	[&"side_read", 1, Footnotes.POLE, "asked"],
	[&"side_read", 2, Tall.TIP, "asked"],
	[&"side_answer", 12.0, Footnotes.TOWER, "solved"],
	[&"side_read", 3, Tall.TIP, "found"],
	[&"side_choose", "paint", Footnotes.TOWER, "chosen"],
]

static func offer(farm: Node, edition: String) -> void:
	Offers._before_tower(farm)
	farm.hullabaloo_state.knob.edition = edition
	farm.side_quests()

static func stand(farm: Node, who: String, at: Vector2) -> void:
	farm.player_places[who] = [Shuttle.HULLABALOO, 0]
	var p: Vector3 = HullabalooTown.spot(at)
	farm._walkers().on_moon[who] = {"moon": Shuttle.HULLABALOO, "pose": [p.x, p.y, p.z, 0.0, 0.0]}

func _round_trip(farm: Node) -> String:
	var saved: Dictionary = Offers.new()._saved(farm)
	var copy: Node = Offers.new()._farm()
	var issue: String = copy.farm_from_dict(saved)
	if issue == "" and (copy.side_state != farm.side_state or copy.quest_state.get(ID) != farm.quest_state.get(ID)):
		issue = "Lost progress at %s." % farm.side_state[ID]
	copy.free()
	return issue

func test_offer_through_choice() -> String:
	for edition: String in KnobCase.EDITIONS:
		for pick: String in Tall.OPTIONS:
			var result: String = Duel.new()._with(_play.bind(edition, pick))
			if result != "":
				return result
	return ""

func _play(farm: Node, who: String, edition: String, pick: String) -> String:
	farm.side_quests()
	if farm.quest_state.has(ID):
		return "Offered before the knob."
	offer(farm, edition)
	if not farm.quest_state.has(ID) or farm.side_state[ID].stage != "":
		return "No fresh offer."
	var offer_words: String = "Our tallest sign has lost its smallest print! Come to Ta-Dah!"
	if not "\n".join(farm.phone_log).contains("BUNTING: New quest, Twelve Hundred Tall. " + offer_words):
		return "Both sentences of Bunting's offer need an exclamation mark."
	var cr: int = farm.credits
	var xp: int = farm.lab_xp
	var points: int = QuestEngine.points_of(farm, who)
	var now: float = GameClock.elapsed_days
	var steps: Array = TASKS.duplicate(true)
	steps[4][1] = 11.8 if pick == "paint" else 12.2
	steps[6][1] = pick
	for task: Array in steps:
		var issue: String = _round_trip(farm)
		if issue != "":
			return issue
		stand(farm, who, task[2])
		var answer: Dictionary = farm.call(task[0], ID, task[1], who)
		if not answer.ok or answer.line.is_empty() or farm.side_state[ID].stage != task[3]:
			return "Failed %s with %s." % [task, answer]
		if task[0] == &"side_answer" and not answer.line.contains("TWELVE HUNDRED!"):
			return "Bunting missed the answer."
		if task[1] is int and task[1] == 3 and answer.line != "*centimeters.":
			return "Missing footnote."
	var done: Dictionary = farm.side_state.duplicate(true)
	if not QuestEngine.is_done(farm, ID) or done[ID].pick != pick or done[ID].found != 15:
		return "Incomplete book."
	if not farm.phone_log.has("BUNTING: The zip line is open! Mind the small print!"):
		return "Bunting should cheer both sentences for " + pick
	for task: Array in steps + [[&"side_choose", "footnote" if pick == "paint" else "paint", Footnotes.TOWER]]:
		stand(farm, who, task[2])
		if farm.call(task[0], ID, task[1], who).ok or done != farm.side_state:
			return "Reopened a finished quest."
	if now != GameClock.elapsed_days or farm.lab_xp != xp + 80 or farm.credits != cr or QuestEngine.points_of(farm, who) != points + 1:
		return "Wrong cost or reward."
	return _round_trip(farm)

func test_missing_readings_and_all_hints() -> String:
	return Duel.new()._with(func(farm: Node, who: String) -> String:
		offer(farm, "festival")
		for task: Array in TASKS.slice(0, 4):
			stand(farm, who, Footnotes.TOWER)
			var book: Dictionary = farm.side_state.duplicate(true)
			var now: float = GameClock.elapsed_days
			if farm.side_answer(ID, 10.0, who).ok or book != farm.side_state or now != GameClock.elapsed_days:
				return "Charged before all readings."
			stand(farm, who, task[2])
			if not farm.call(task[0], ID, task[1], who).ok:
				return "Failed setup."
		# The fallen footnote can't be picked up before the sum is done.
		stand(farm, who, Tall.TIP)
		if farm.side_read(ID, 3, who).ok or farm.side_state[ID].stage != "asked":
			return "Found the footnote without an answer."
		stand(farm, who, Footnotes.TOWER)
		var cash: int = farm.credits
		var xp: int = farm.lab_xp
		for miss: Array in [[9.8, "Where is the top?"], [10.0, "over the wall"], [10.2, "over the wall"],
				[1080.0, "meters"], [1200.0, "meters"], [1320.0, "meters"], [11.79, "Compare"], [12.21, "Compare"]]:
			var before: float = GameClock.elapsed_days
			var expected: Dictionary = farm.side_state.duplicate(true)
			expected[ID].value = miss[0]
			var reply: Dictionary = farm.side_answer(ID, miss[0], who)
			if reply.ok or not reply.line.contains(miss[1]) or absf((GameClock.elapsed_days - before) * 1440 - 60) > 1e-7 \
					or farm.side_state != expected or farm.credits != cash or farm.lab_xp != xp:
				return "Wrong charge or hint for %s, got %s." % [miss, reply]
			var page: Array = Tall.card(farm.side_state[ID]).lines
			if not str(page.back()).contains(miss[1]):
				return "The hint for %s is gone when the card opens again." % miss[0]
		return "" if farm.side_answer(ID, 12.0, who).ok else "Could not retry.")

func test_old_book_before_day_one_and_next_morning() -> String:
	var week: Dictionary = NoFirstWeek.off()
	var problem: String = Duel.new()._with(func(farm: Node, _who: String) -> String:
		GameClock.elapsed_days = -0.25
		var issue: String = _round_trip(farm)
		if issue != "":
			return issue
		GameClock.elapsed_days = 5.0
		# Earlier offers have already taken their own mornings.
		Offers._before_knob(farm)
		var earlier: Array[String] = []
		for quest: Dictionary in QuestEngine.quests():
			if not QuestQueue.is_queued(quest):
				earlier.append(quest.id)
		QuestEngine.update(farm, farm.players_present(), true, {}, earlier)
		Offers._before_tower(farm)
		farm.quests_known.assign(QuestEngine.all_ids())
		var saved: Dictionary = Offers.new()._saved(farm)
		saved.side_state.erase(ID)
		var other: Node = Offers.new()._farm()
		issue = other.farm_from_dict(saved)
		if issue == "":
			other.update_quests_on_load()
			if other.side_state[ID] != SideCase.EMPTY or other.quest_state.has(ID):
				issue = "Invented progress on load."
			GameClock.elapsed_days += 1.0
			other._on_day_started(GameClock.get_day_index())
			if not other.quest_state.has(ID):
				issue = "Missed the morning offer."
		other.free()
		return issue)
	NoFirstWeek.back(week)
	return problem

func test_shadow_from_drawn_roof_and_sun() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var field: Footnotes = hub.get_node("Town/Footnotes")
		var paint: MultiMeshInstance3D = field.get_node("Tower/Paint")
		var sun: DirectionalLight3D = hub.get_node("Sun")
		var light: Vector3 = field.global_basis.inverse() * -sun.global_basis.z
		var ray := Vector2(light.x, -light.z) / -light.y
		var reach: float = 0
		for p: Vector3 in field.copies.Tower[0] * paint.multimesh.mesh.get_faces():
			reach = maxf(reach, (Vector2(p.x, -p.z) - Footnotes.TOWER + p.y * ray).dot(ray.normalized()))
		var tip: Vector2 = Footnotes.TOWER + ray.normalized() * reach
		return "" if absf(reach - 10.8) <= 0.1 and tip.distance_to(Tall.TIP) < 0.1 else "Shadow ends at %s." % tip)

func test_use_the_hub_and_card() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var who: String = GameState.local_player_id
		var old: Dictionary = GameState.side_state.duplicate(true)
		for key: String in ["Pole", "Tip", "Tower"]:
			hub.walker.position = hub._spots()[key]
			(hub.get_node(key + "Click") as Clickable).activate()
		if GameState.side_state != old or QuestsUI.other_panel_open(hub.get_tree()):
			return "An idle landmark started the quest."
		offer(GameState, "festival")
		# From the camera's side of the tower the grip hangs nearer, but the card is what a player came for.
		hub.walker.position = HullabalooTown.spot(Footnotes.TOWER + Vector2(-3.2, 2.6))
		if hub._keyboard_pick() != hub.get_node("TowerClick"):
			return "The tower card lost its prompt."
		for key: String in ["Bunting", "Otto", "Pole", "Tip", "Tower", "Tip", "Tower"]:
			hub.walker.position = hub._spots()[key] + Vector3.RIGHT * 2.6
			CoopWalkers.moon_moved(Shuttle.HULLABALOO, hub.walker.position, 0, 0)
			(hub.get_node(key + "Click") as Clickable).activate()
			if key != "Tower":
				continue
			var card: SideCardUI
			for child: Node in hub.get_children():
				if child is SideCardUI:
					card = child
			if card == null:
				return "Tower did not open the card."
			if GameState.side_state[ID].stage == "asked":
				if card._number == null or card._lines.get_child_count() < 4:
					return "Lost a reading or the number pad."
				var unit := card._number.get_parent().get_child(1) as Label
				await hub.get_tree().process_frame
				if unit.text != "m" or unit.size.x < unit.get_theme_font(&"font").get_string_size("m", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x \
						or not card._actions.get_global_rect().encloses(unit.get_global_rect()):
					return "The unit is cut off."
				card._number.text = "12"
				card._answer()
			elif GameState.side_state[ID].stage == "found":
				(card._stops.back() as Button).pressed.emit()
			else:
				return "Unexpected card at %s." % GameState.side_state[ID]
			if hub.get_viewport().gui_get_focus_owner() != card._close:
				return "Repeat press could make a choice."
			card.free()
		return "" if GameState.side_state[ID].pick == "footnote" and GameState.side_state[ID].by == who else "Missing choice.")
