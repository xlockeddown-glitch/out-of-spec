extends RefCounted
## Slice 605: "A Small Cloud Follows You Home", alone: the rules, the dip, the cloud and the card.

const Offers := preload("res://tests/test_load_offers.gd")
const Duel := preload("res://tests/test_loud_case.gd")
const Cases := preload("res://tests/test_maybe_case.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const Pages := preload("res://tests/test_maybe_ui.gd")
const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const SETTINGS_PATH: String = "user://test_small_cloud_settings.cfg"
const ID: String = YardQuests.ID
const FRIEND: String = "player_2"
const TASKS: Array[Array] = [
	[&"side_step", "talk", "tibby", "asked"],
	[&"side_step", "open", "cloud_oven", "loose"],
	[&"side_read", YardQuests.PLATE, "cloud_oven", "loose"],
	[&"side_read", YardQuests.DIP, "dip_baths", "timed"],
	[&"side_answer", 30.0, "cloud_oven", "lagged"],
	[&"side_answer", 150.0, "cloud_oven", "baked"],
	[&"side_choose", "yard", "cloud_oven", "settled"],
]


static func offer(farm: Node) -> void:
	Offers._before_cloud(farm)
	farm.side_quests()


static func stand(farm: Node, who: String, spot: String, off_m: float = 0.0) -> void:
	var tibby: bool = spot == "tibby"
	var room: String = MaybeShed.ID if tibby else MaybeYard.ID
	var cell: Vector2i = MaybeRoom.CELLS[spot] if tibby else MaybeYard.CELLS[spot]
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(cell)
	farm._walkers().in_area[who] = {"area": room, "pose": [at.x + off_m, at.y, at.z, 0.0, 0.0]}


## The book at `stage`, as if `who` had just acted.
static func at_stage(farm: Node, stage: String, who: String, more: Dictionary = {}) -> void:
	farm.side_state[ID] = SideCase.EMPTY.merged({"stage": stage, "found": 0 if stage in ["asked", "loose"] else 3, "by": who}, true).merged(more, true)
	farm.side_changed.emit()


func _round_trip(farm: Node) -> String:
	var saved: Dictionary = Offers.new()._saved(farm)
	var copy: Node = Offers.new()._farm()
	var issue: String = copy.farm_from_dict(saved)
	if issue == "" and (copy.side_state != farm.side_state or copy.quest_state.get(ID) != farm.quest_state.get(ID)):
		issue = "Lost progress at %s." % farm.side_state[ID]
	if issue == "" and YardQuests.card(copy.side_state[ID]) != YardQuests.card(farm.side_state[ID]):
		issue = "The card changed over a save at %s." % farm.side_state[ID]
	copy.free()
	return issue


# --- The rules -----------------------------------------------------------------------------

func test_solving_the_cannon_offers_it_the_same_day() -> String:
	var cases := Cases.new()
	return cases._with_farm(func(farm: Node, _commands: Node) -> String:
		for id: String in [Cases.AIR, Cases.NOSE, Cases.HEAT, Cases.CANNON]:
			farm.side_quests()
			if farm.quest_state.has(ID):
				return "Offered before %s was solved." % id
			var why: String = cases._solve(farm, id)
			if why != "":
				return "%s: %s" % [id, why]
		return "" if farm.quest_state.has(ID) else "Solving the cannon did not offer the quest.")


func test_offer_to_finish_with_each_choice() -> String:
	for pick: String in YardQuests.OPTIONS:
		for dip_first: bool in [false, true]:
			var result: String = Duel.new()._with(_play.bind(pick, dip_first))
			if result != "":
				return "%s, dip first %s: %s" % [pick, dip_first, result]
	return ""


func _play(farm: Node, who: String, pick: String, dip_first: bool) -> String:
	offer(farm)
	if not farm.quest_state.has(ID) or farm.side_state[ID] != SideCase.EMPTY:
		return "No fresh offer."
	var had: Array = [farm.credits, farm.lab_xp, QuestEngine.points_of(farm, who)]
	var now: float = GameClock.elapsed_days
	var tasks: Array = TASKS.duplicate(true)
	tasks[6][1] = pick
	if dip_first:
		tasks[2] = [&"side_read", YardQuests.DIP, "dip_baths", "loose"]
		tasks[3] = [&"side_read", YardQuests.PLATE, "cloud_oven", "timed"]
	for task: Array in tasks:
		stand(farm, who, task[2])
		var reply: Dictionary = farm.call(task[0], ID, task[1], who)
		if not reply.ok or reply.line == "" or farm.side_state[ID].stage != task[3] or farm.side_state[ID].by != who:
			return "Failed %s with %s." % [task, reply]
		if QuestEngine.is_done(farm, ID) != (task[3] == "settled"):
			return "Done at the wrong time: %s." % task[3]
		var issue: String = _round_trip(farm)
		if issue != "":
			return issue
	if farm.side_state[ID].pick != pick or GameClock.elapsed_days != now:
		return "Wrong choice, or time was charged."
	if [farm.credits, farm.lab_xp, QuestEngine.points_of(farm, who)] != [had[0], had[1] + 80, had[2] + 1]:
		return "Wrong pay."
	return ""


func test_the_numbers_and_the_fixed_lines() -> String:
	var dipped: float = 20.0 + 0.632 * (100.0 - 20.0)
	if not is_equal_approx(YardQuests.DIPPED_C, dipped) or not is_equal_approx(YardQuests.BEHIND_C, 0.5 * 60.0) \
			or not is_equal_approx(YardQuests.OPEN_AT_C, 180.0 - 0.5 * 60.0):
		return "A right value does not follow from the numbers."
	if absf(DipTest.value_at(YardQuests.LAG_S) - dipped) > 0.05 or absf(DipTest.value_at(0.0) - 20.0) > 1e-6:
		return "The dip does not reach 63.2 % after one minute."
	var words: Dictionary = {
		YardQuests.reading(YardQuests.PLATE): "The oven climbs 0.50 °C every second. Clouds want 180 °C.",
		YardQuests.reading(YardQuests.DIP): "70.6 °C after 60 seconds. That's 63.2 % of the way.",
		YardQuests.line("again") % YardQuests.DIPPED_C: "Stop at 70.6 °C. Dip it again.",
		YardQuests.line("behind"): "So it isn't lying! It's telling the truth about a minute ago!",
	}
	for said: String in words:
		if said != words[said]:
			return "Says '%s'." % said
	return ""


func test_every_line_the_code_asks_for_is_there() -> String:
	var asked: RegEx = RegEx.create_from_string("\\bline\\(\"([a-z_]+)\"")
	var keys: Array[String] = ["seconds", "climb", "really", "loose"]
	for path: String in ["res://scripts/quest/yard_quests.gd", "res://scripts/world/dip_test.gd"]:
		for hit: RegExMatch in asked.search_all(FileAccess.get_file_as_string(path)):
			keys.append(hit.get_string(1))
	if keys.size() < 15:
		return "Only %d lines found in the code." % keys.size()
	for part: String in ["ask/timed", "ask/lagged", "ask/baked", "said/yard", "said/dome",
			"spots/open", "spots/plate", "spots/card", "spots/dip", "spots/stop", "spots/counted"]:
		keys.append(part)
	for key: String in keys:
		if YardQuests.line(key).strip_edges() in ["", "<null>"]:
			return "There are no words for '%s'." % key
	return ""


func test_every_slip_its_hour_and_its_hint_after_a_save() -> String:
	return Duel.new()._with(func(farm: Node, who: String) -> String:
		offer(farm)
		stand(farm, who, "cloud_oven")
		var seconds: String = "Those are the seconds. The card asks for degrees."
		var divided: String = "Half a degree each second. How many degrees in all those seconds?"
		var climb: String = "How far does the oven climb while the thermometer catches up?"
		var thunder: String = "The dial said 180, but the oven was really at 210, so the cloud came out as thunder."
		var added: String = "The oven is ahead of its dial already. Go the other way."
		var really: String = "What does the dial say when the oven is really at 180?"
		var slips: Dictionary = {
			"timed": [[118, divided], [120, divided], [122, divided], [58, seconds], [60, seconds], [62, seconds],
				[27.9, climb], [32.1, climb], [117.9, climb], [122.1, climb], [57.9, climb], [62.1, climb]],
			"lagged": [[177, thunder], [180, thunder], [183, thunder], [207, added], [210, added], [213, added],
				[146.9, really], [153.1, really], [176.9, really], [183.1, really], [206.9, really], [213.1, really]],
		}
		for stage: String in slips:
			at_stage(farm, stage, who)
			for slip: Array in slips[stage]:
				var before: float = GameClock.elapsed_days
				var reply: Dictionary = farm.side_answer(ID, float(slip[0]), who)
				if reply.ok or reply.line != slip[1] or farm.side_state[ID].stage != stage:
					return "%s at %s: %s" % [slip[0], stage, reply]
				if absf((GameClock.elapsed_days - before) * 1440.0 - 60.0) > 1e-7:
					return "%s at %s did not cost an hour." % [slip[0], stage]
				var copy: Node = Offers.new()._farm()
				var issue: String = copy.farm_from_dict(Offers.new()._saved(farm))
				var lines: Array = YardQuests.card(copy.side_state[ID]).lines
				copy.free()
				if issue != "" or lines.back() != slip[1]:
					return "%s at %s: the card says %s after a save. %s" % [slip[0], stage, lines.back(), issue]
		return "")


## Its hint could not be kept, so nobody pays for it.
func test_a_slip_the_book_cannot_keep_is_free() -> String:
	return Duel.new()._with(func(farm: Node, who: String) -> String:
		offer(farm)
		stand(farm, who, "cloud_oven")
		for slip: Array in [["timed", 0.0, "climb"], ["lagged", 0.0, "really"], ["lagged", 28.0, "really"], ["lagged", 32.0, "really"]]:
			at_stage(farm, slip[0], who, {"value": 30.0 if slip[0] == "lagged" else 0.0})
			var book: Dictionary = farm.side_state.duplicate(true)
			var now: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, slip[1], who)
			if reply.ok or reply.line != YardQuests.hint(slip[0], slip[1]) or not reply.line.begins_with(YardQuests.line(slip[2]).left(20)):
				return "%s: %s" % [slip, reply]
			if farm.side_state != book or GameClock.elapsed_days != now:
				return "%s cost something." % [slip]
		return "")


func test_both_ends_of_each_right_answer() -> String:
	return Duel.new()._with(func(farm: Node, who: String) -> String:
		offer(farm)
		stand(farm, who, "cloud_oven")
		for right: Array in [["timed", 28.0], ["timed", 30.0], ["timed", 32.0], ["lagged", 147.0], ["lagged", 150.0], ["lagged", 153.0]]:
			at_stage(farm, right[0], who)
			var before: float = GameClock.elapsed_days
			if not farm.side_answer(ID, right[1], who).ok or GameClock.elapsed_days != before:
				return "%s at %s should be right and free." % [right[1], right[0]]
			# The last right answer is no slip at the next question.
			if right[0] == "timed" and YardQuests.card(farm.side_state[ID]).lines.back() != YardQuests.line("ask/lagged"):
				return "The next card opens with a hint nobody paid for."
		return "")


func test_refusals_are_free_and_say_why() -> String:
	return Duel.new()._with(func(farm: Node, who: String) -> String:
		stand(farm, who, "tibby")
		if farm.side_step(ID, "talk", who).ok:
			return "Started before the offer."
		offer(farm)
		for task: Array in TASKS:
			var book: Dictionary = farm.side_state.duplicate(true)
			var now: float = GameClock.elapsed_days
			var refused: Array = []
			stand(farm, who, task[2], WalkArea.REACH_M + 0.6)
			refused.append(farm.call(task[0], ID, task[1], who))
			stand(farm, who, task[2])
			farm._walkers().in_area[who].area = MaybeYard.ID if task[2] == "tibby" else MaybeShed.ID
			refused.append(farm.call(task[0], ID, task[1], who))
			farm._walkers().in_area.erase(who)
			refused.append(farm.call(task[0], ID, task[1], who))
			stand(farm, who, "dip_baths" if task[2] == "cloud_oven" else "cloud_oven")
			refused.append(farm.call(task[0], ID, task[1], who))
			stand(farm, who, task[2])
			for other: Array in TASKS:  # Every act of another stage.
				if other[3] != task[3] and other[0] != task[0]:
					refused.append(farm.call(other[0], ID, other[1], who))
			farm.robots[who] = {}
			refused.append(farm.call(task[0], ID, task[1], who))
			farm.robots.erase(who)
			stand(farm, farm.MANAGER_ID, task[2])
			refused.append(farm.call(task[0], ID, task[1], farm.MANAGER_ID))
			for reply: Dictionary in refused:
				if reply.ok or reply.line == "":
					return "%s: %s" % [task, refused]
			if book != farm.side_state or now != GameClock.elapsed_days:
				return "A refusal cost something at %s." % [task]
			stand(farm, who, task[2], WalkArea.REACH_M + 0.4)  # The host forgives half a meter.
			if not farm.call(task[0], ID, task[1], who).ok:
				return "Refused %s within reach." % [task]
		return "")


func test_the_choice_changes_until_the_day_ends() -> String:
	return Duel.new()._with(func(farm: Node, who: String) -> String:
		offer(farm)
		for task: Array in TASKS:
			stand(farm, who, task[2])
			farm.call(task[0], ID, task[1], who)
		var xp: int = farm.lab_xp
		for pick: String in ["dome", "yard", "dome"]:
			if not farm.side_choose(ID, pick, who).ok or farm.side_state[ID].pick != pick:
				return "Could not change to %s the same day." % pick
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
		var late: Dictionary = farm.side_choose(ID, "yard", who)
		if late.ok or late.line == "" or farm.side_state[ID].pick != "dome":
			return "The choice should stand the next day: %s." % late
		return "" if farm.lab_xp == xp else "A changed choice paid again.")


func test_a_save_from_before_this_slice() -> String:
	return Duel.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_cloud(farm)
		farm.quests_known.assign(QuestEngine.all_ids().filter(func(id: String) -> bool: return id != ID))
		var saved: Dictionary = Offers.new()._saved(farm)
		saved.side_state.erase(ID)
		var other: Node = Offers.new()._farm()
		var issue: String = other.farm_from_dict(saved)
		if issue == "":
			other.update_quests_on_load()
			other.side_quests()
			if other.side_state[ID] != SideCase.EMPTY or not other.quest_state.has(ID):
				issue = "The older farm has no clean book, or no offer."
		other.free()
		return issue)


# --- In the rooms ----------------------------------------------------------------------------

## Runs `body` on this screen's own farm with the quest offered, and puts everything back.
func _here(body: Callable) -> String:
	var areas: Dictionary = CoopWalkers.in_area
	var places: Dictionary = GameState.player_places.duplicate(true)
	var settings: String = GameSettings.path
	var waits: bool = GameClock.morning_waits
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	CoopWalkers.in_area = {}
	DipTest.misses = 0
	var out: String = await StateHelper.new()._with_state(func() -> String:
		var yard := Yard.new()
		return await yard._held(func() -> String:
			GameClock.elapsed_days = 5.0
			GameClock.morning_waits = false
			GameState.side_state = SideCase.clean()
			GameState.quest_state.erase(ID)
			offer(GameState)
			var said: Variant = await body.call(yard)
			return said if said is String else "The check stopped early."))
	DipTest.misses = 0
	GameClock.morning_waits = waits
	CoopWalkers.in_area = areas
	GameState.player_places = places
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = settings
	GameSettings.reset()
	return out


func _go(scene: WalkAreaScene, spot: String) -> void:
	scene.walker.position = scene.area.cell_to_world(MaybeRoom.CELLS[spot] if spot == "tibby" else MaybeYard.CELLS[spot])
	CoopWalkers.area_moved(scene.area.id, scene.walker.position, 0.0, 0.0)


func _card_of(scene: WalkAreaScene) -> SideCardUI:
	for child: Node in scene.get_children():
		if child is SideCardUI and not child.is_queued_for_deletion():
			return child
	return null


func test_play_it_in_the_rooms() -> String:
	return await _here(func(yard: Yard) -> String:
		# Noon. A new farm's phone keeps a line of the first minutes after 06:00 for a little later (MorningPost).
		GameClock.elapsed_days = 5.25
		var scene: WalkAreaScene = yard._scene(MaybeShed.ID)
		_go(scene, "tibby")
		scene.use_nearest()
		var told: String = scene._hint.text
		scene.free()
		if told != YardQuests.line("tibby"):
			return "Tibby says '%s'." % told
		scene = yard._scene(MaybeYard.ID)
		var issue: String = _use_the_yard(scene)
		scene.free()
		return issue)


func _use_the_yard(scene: WalkAreaScene) -> String:
	var row: Dictionary = GameState.side_state[ID]
	_go(scene, "dip_baths")
	scene.use_nearest()
	if scene._hint.text != MaybeYard.LINES.dip_baths:
		return "Before the storm is loose the baths say '%s'." % scene._hint.text
	_go(scene, "cloud_oven")
	scene.use_nearest()
	scene.use_nearest()
	row = GameState.side_state[ID]
	if row.stage != "loose" or row.found != 1 or scene._hint.text != YardQuests.reading(YardQuests.PLATE):
		return "Two presses at the oven: %s, '%s'." % [row, scene._hint.text]
	_go(scene, "dip_baths")
	scene.use_nearest()
	DipTest.of(scene).seconds = YardQuests.LAG_S
	scene.use_nearest()
	if GameState.side_state[ID].stage != "timed" or scene._hint.text != YardQuests.reading(YardQuests.DIP):
		return "The dip: %s, '%s'." % [GameState.side_state[ID], scene._hint.text]
	scene.use_nearest()
	if scene._hint.text != MaybeYard.LINES.dip_baths or DipTest.of(scene).running:
		return "After the reading the baths say '%s'." % scene._hint.text
	_go(scene, "cloud_oven")
	for answer: String in ["30", "150"]:
		scene.use_nearest()
		var page: SideCardUI = _card_of(scene)
		if page == null or page._number == null:
			return "The oven opened no number card for %s." % answer
		page._number.text = answer
		page._answer()
		if page.get_viewport().gui_get_focus_owner() != page._close:
			return "A quick second press must not land on an answer."
		page.free()
	scene.use_nearest()
	var last: SideCardUI = _card_of(scene)
	if last == null or GameState.side_state[ID].stage != "baked" or last._stops.size() != 3:
		return "No choice at %s." % GameState.side_state[ID]
	var phone := scene.find_children("*", "Node", true, false).filter(func(node: Node) -> bool: return node is YardQuests.PhoneLine)[0] as YardQuests.PhoneLine
	(last._stops[1] as Button).pressed.emit()
	if GameState.side_state[ID].pick != "yard" or last._shell.note.text != PlayerText.glue(YardQuests.line("said/yard")):
		return "The choice: %s, '%s'." % [GameState.side_state[ID], last._shell.note.text]
	scene._toast_left = 0.0
	phone._process(0.1)
	if phone.waiting.is_empty():
		return "The thanks came over the open card, or not at all."
	last.free()
	scene._toast("An answer.")
	phone._process(0.1)
	if scene._hint.text != "An answer.":
		return "The thanks covered an answer."
	var thanks: String = phone.waiting[0]
	scene._toast_left = 0.0
	phone._process(0.1)
	return "" if scene._hint.text == thanks else "The thanks never showed."


func test_the_dip() -> String:
	return await _here(func(yard: Yard) -> String:
		var me: String = GameState.local_player_id
		var scene: WalkAreaScene = yard._scene(MaybeYard.ID, MaybeYard.CELLS.dip_baths)
		var issue: String = _dip(scene, me)
		scene.free()
		return issue)


func _dip(scene: WalkAreaScene, me: String) -> String:
	at_stage(GameState, "loose", me)
	_go(scene, "dip_baths")
	var click: Clickable = scene._interactions["maybe_yard:dip_baths"][1]
	var dip: DipTest = DipTest.of(scene)
	var old: Dictionary = GameState.side_state.duplicate(true)
	var now: float = GameClock.elapsed_days
	if not click.hint.contains(YardQuests.line("spots/dip")):
		return "The spot says '%s'." % click.hint
	# Too early, too late, too early: free, and the thermometer goes away.
	for at: float in [50.0, 70.0, 10.0]:
		scene.use_nearest()
		if not dip.running or not click.hint.contains(YardQuests.line("spots/stop")):
			return "The dip did not start, or the spot says '%s'." % click.hint
		dip.seconds = at
		dip._write()
		if dip._label.text != "%.1f °C   %d s" % [DipTest.value_at(at), int(at)]:
			return "The label says '%s'." % dip._label.text
		click.activate()  # The mouse stops it as the key does.
		if dip.running or not scene._hint.text.begins_with("Stop at 70.6 °C. Dip it again."):
			return "Stopped at %s s: '%s'." % [at, scene._hint.text]
	if GameState.side_state != old or GameClock.elapsed_days != now:
		return "A miss cost something."
	# Three quiet ends: walking off, a page, and the reading of a friend.
	for way: String in ["walk", "page", "friend"]:
		_go(scene, "dip_baths")
		scene.use_nearest()
		scene._hint.text = "quiet"
		var page := Control.new()
		if way == "walk":
			scene.walker.position += Vector3.RIGHT * (WalkArea.REACH_M + 1.0)
		elif way == "page":
			page.add_to_group(QuestsUI.MODAL_GROUP)
			scene.add_child(page)
		else:
			GameState.side_state[ID].found = 2
		dip._process(0.1)
		page.free()
		if dip.running or scene._hint.text != "quiet":
			return "The end by %s: running %s, '%s'." % [way, dip.running, scene._hint.text]
		GameState.side_state[ID].found = 0
	_go(scene, "dip_baths")
	scene.use_nearest()
	if not click.hint.contains(YardQuests.line("spots/counted")):
		return "Tibby should count now: '%s'." % click.hint
	dip.seconds = 3.0
	scene.use_nearest()
	if GameState.side_state[ID].found != 1 << YardQuests.DIP or DipTest.misses != 0:
		return "The fourth stop did not count."
	# On time by the clock alone: six real seconds.
	at_stage(GameState, "loose", me)
	scene.use_nearest()
	for tick: int in 60:
		dip._process(0.1)
	scene.use_nearest()
	return "" if GameState.side_state[ID].found == 1 << YardQuests.DIP else "Six seconds was not on time."


# --- The cloud ---------------------------------------------------------------------------------

func _beside(parent: Node, who: Node3D) -> bool:
	var cloud := parent.get_node_or_null(StormCloud.NAME) as StormCloud
	if cloud == null or who == null:
		return false
	var off: Vector3 = cloud.global_position - who.global_position
	return Vector2(off.x, off.z).length() < 1.2 and off.y > 0.9 and off.y < 2.8


func test_the_storm_follows_whoever_acted_last_in_the_rooms() -> String:
	return await _here(func(yard: Yard) -> String:
		var me: String = GameState.local_player_id
		for id: String in [MaybeShed.ID, MaybeYard.ID]:
			at_stage(GameState, "asked", me)
			var scene: WalkAreaScene = yard._scene(id, MaybeYard.DOOR_LAND if id == MaybeYard.ID else MaybeYard.SHED_LAND)
			var friend := Node3D.new()
			scene.add_child(friend)
			friend.global_position = scene.walker.global_position + Vector3(0, 0, 9)
			var people: Dictionary = {me: scene.walker, FRIEND: friend}
			StormCloud.in_room(scene, people, 0.1)
			var issue: String = "" if scene.get_node_or_null(StormCloud.NAME) == null else "It is out before the oven is open."
			for stage: String in StormCloud.OUT:
				for who: String in [me, FRIEND, me]:
					at_stage(GameState, stage, who)
					StormCloud.in_room(scene, people, 0.1)
					if not _beside(scene, people[who]):
						issue = "At '%s' in %s it is not at %s's side." % [stage, id, who]
			var cloud: Node = scene.get_node(StormCloud.NAME)
			if not cloud.find_children("*", "CollisionObject3D", true, false).is_empty() or not cloud.find_children("*", "Light3D", true, false).is_empty():
				issue = "It can be bumped into, or it lights the ground."
			at_stage(GameState, "loose", "player_9")
			StormCloud.in_room(scene, people, 0.1)
			if scene.get_node_or_null(StormCloud.NAME) != null:
				issue = "Its friend is gone and it is still drawn."
			at_stage(GameState, "loose", me)
			await yard._tree().process_frame
			if not _beside(scene, scene.walker):
				issue = "The room itself does not draw it."
			at_stage(GameState, "baked", me)
			StormCloud.in_room(scene, people, 0.1)
			if scene.get_node_or_null(StormCloud.NAME) != null:
				issue = "It still follows after the good cloud."
			scene.free()
			if issue != "":
				return issue
		return "")


func test_it_comes_home_on_foot_and_in_the_rover() -> String:
	return await _here(func(yard: Yard) -> String:
		var me: String = GameState.local_player_id
		at_stage(GameState, "timed", me)
		WalkAreaScene.begin(MaybeShed.ID, Transform3D(Basis.IDENTITY, Vector3(MaybeShed.PARK_AT.x, Terrain.height(MaybeShed.PARK_AT, {}, true) + 0.5, MaybeShed.PARK_AT.y)))
		SideRooms.set_arrival(MaybeYard.GATE)
		CoopWalkers.in_area.erase(me)
		var farm: Node = Yard.FarmScene.instantiate()
		yard._tree().root.add_child(farm)
		var issue: String = await _at_home(farm, me, yard)
		farm.free()
		return issue)


func _at_home(farm: Node, me: String, yard: Yard) -> String:
	await yard._physics()
	await yard._tree().process_frame
	await yard._tree().process_frame  # The signal comes before that frame's own _process.
	var walkers: FarmWalkers = farm._walkers
	if walkers._own == null or not _beside(walkers, walkers._own):
		return "On foot it does not follow."
	CoopWalkers.out.erase(me)
	await yard._physics()
	await yard._tree().process_frame
	await yard._tree().process_frame
	if walkers._own != null or not _beside(walkers, farm._rover):
		return "In the rover it does not follow."
	at_stage(GameState, "timed", "player_9")
	StormCloud.on_farm(walkers, 0.1)
	if walkers.get_node_or_null(StormCloud.NAME) != null:
		return "Its friend has left the game and it is still drawn."
	at_stage(GameState, "timed", me)
	for away: String in ["moon", "room", ""]:
		if away == "moon":
			GameState.player_places[me] = [Shuttle.HULLABALOO, 0]
		elif away == "room":
			stand(GameState, me, "cloud_oven")
		StormCloud.on_farm(walkers, 0.1)
		GameState.player_places.erase(me)
		CoopWalkers.in_area.erase(me)
		if (walkers.get_node_or_null(StormCloud.NAME) != null) != (away == ""):
			return "Away '%s' it is wrong on the farm." % away
	return _over_the_dome(farm, walkers, me)


func _over_the_dome(farm: Node, walkers: FarmWalkers, me: String) -> String:
	for pick: String in ["yard", "dome", "yard", "dome"]:
		at_stage(GameState, "settled", me, {"pick": pick})
		StormCloud.on_farm(walkers, 0.1)
		if (walkers.get_node_or_null(StormCloud.DOME_NAME) != null) != (pick == "dome") or walkers.get_node_or_null(StormCloud.NAME) != null:
			return "The choice '%s' is not what the farm shows." % pick
	var cloud: Node3D = walkers.get_node(StormCloud.DOME_NAME)
	var day: int = GameClock.get_day_index()
	GameClock.elapsed_days = floorf(GameClock.elapsed_days / 7.0) * 7.0 + 7.0  # Day indexes start at 1.
	StormCloud.on_farm(walkers, 0.1)
	var rain := walkers.get_node_or_null(StormCloud.RAIN_NAME) as StormCloud.Shower
	if not YardQuests.tuesday() or rain == null or rain.multimesh.instance_count > 60:
		return "The Tuesday cloud has no small shower."
	var wet: String = _shower(rain, cloud)
	if wet != "":
		return wet
	GameClock.elapsed_days = floorf(GameClock.elapsed_days / 7.0) * 7.0 + 1.0
	StormCloud.on_farm(walkers, 0.1)
	if YardQuests.tuesday() or walkers.get_node_or_null(StormCloud.RAIN_NAME) != null:
		return "The dome is raining on Wednesday."
	GameClock.elapsed_days = float(day) + 0.5
	StormCloud.on_farm(walkers, 0.1)
	if Vector2(cloud.global_position.x, cloud.global_position.z).distance_to(PlaceLabels.DOME_AT) > 0.01:
		return "It hangs beside the dome."
	var roof: float = -INF
	for part: MeshInstance3D in farm.find_child("Lab", true, false).find_children("*", "MeshInstance3D", true, false):
		var box: AABB = part.global_transform * part.get_aabb()
		if Rect2(box.position.x, box.position.z, box.size.x, box.size.z).has_point(PlaceLabels.DOME_AT):
			roof = maxf(roof, box.end.y)
	var low: float = INF
	for part: MeshInstance3D in cloud.find_children("*", "MeshInstance3D", true, false):
		low = minf(low, (part.global_transform * part.get_aabb()).position.y)
	print("Dome roof %.2f, cloud from %.2f" % [roof, low])
	if roof == -INF or low - roof < 1.5 - 0.01:
		return "The roof ends at %.2f and the cloud starts at %.2f." % [roof, low]
	return ""


## Headless, a MultiMesh forgets its transforms, so this asks `drop_at`.
## The drops fall from under the cloud onto the roof, and hang still with reduced effects.
func _shower(rain: StormCloud.Shower, cloud: Node3D) -> String:
	var under: float = cloud.global_position.y - StormCloud.LOW_M
	var fell: int = 0
	for index: int in rain.multimesh.instance_count:
		var before: Vector3 = rain.drop_at(index)
		var at: Vector3 = rain.to_global(before)
		if at.y > under + 0.01 or at.y < under - StormCloud.CLEAR_M - 0.01 \
				or Vector2(at.x - cloud.global_position.x, at.z - cloud.global_position.z).length() > StormCloud.DRAWN_M * StormCloud.DOME_SIZE / 2.0:
			return "A drop at %s is not between the cloud and the roof." % at
		rain._process(0.05)
		fell += int(rain.drop_at(index).y < before.y)
	if fell < rain.multimesh.instance_count * 0.8:
		return "Only %d drops fall." % fell
	GameSettings.set_reduced_effects(true)
	var still: Vector3 = rain.drop_at(7)
	rain._process(0.05)
	GameSettings.set_reduced_effects(false)
	return "" if rain.drop_at(7) == still else "With reduced effects the rain still falls."


## It has to be found at play distance: its size, how light it is, and its face toward the camera.
func test_the_storm_is_easy_to_see() -> String:
	return await _here(func(yard: Yard) -> String:
		var stage := Node3D.new()
		yard._tree().root.add_child(stage)
		var cloud := StormCloud.new()
		stage.add_child(cloud)
		var friend := Node3D.new()  # Beside it, as in the game: a parent that turned would turn the storm too.
		stage.add_child(friend)
		var issue: String = _seen(cloud, friend)
		stage.free()
		return issue)


func _seen(cloud: StormCloud, beside: Node3D) -> String:
	var issues := PackedStringArray()
	var body: MeshInstance3D = cloud.find_child("Solid", true, false)
	var wide: float = body.get_aabb().size.x * body.global_basis.get_scale().x
	if wide < 0.95 or wide > 1.15:
		issues.append("It is %.2f m wide." % wide)
	var paint: PackedColorArray = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var lumps: Array = Array(paint).filter(func(color: Color) -> bool: return color.v > 0.5)
	var light: Array = lumps.map(func(color: Color) -> float: return color.get_luminance())
	if light.min() < 0.63 or light.max() < 0.88:
		issues.append("Its body is %.2f light and its top %.2f." % [light.min(), light.max()])
	var look := body.material_override as StandardMaterial3D
	if not look.emission_enabled or look.emission_energy_multiplier < 0.1:
		issues.append("It has no light of its own at night.")
	var camera := Vector3(1, 0, 1).normalized()
	for turn: int in 8:
		beside.rotation.y = turn * TAU / 8.0
		for tick: int in 40:
			cloud.follow(beside, null, 0.1)
		var off: Vector3 = cloud.global_position - beside.global_position
		var face: Vector3 = cloud.global_basis.z
		if face.dot(camera) < 0.85:
			issues.append("Its friend turns by %d and it looks away." % (turn * 45))
		if off.dot(camera) > 0.0 or absf(off.dot(Vector3(1, 0, -1).normalized())) < 0.9:
			issues.append("Its friend turns by %d and it hangs before the face." % (turn * 45))
	return " ".join(issues)


func test_reduced_effects_stop_the_spark_the_blink_and_the_bob() -> String:
	return await _here(func(yard: Yard) -> String:
		var stage := Node3D.new()
		yard._tree().root.add_child(stage)
		var cloud := StormCloud.new()
		stage.add_child(cloud)
		var issue: String = _sulks(cloud, stage)
		stage.free()
		return issue)


func _sulks(cloud: StormCloud, beside: Node3D) -> String:
	if cloud._eyes.size() != 2:
		return "It has %d eyes to blink with." % cloud._eyes.size()
	var open: float = cloud._eyes[0].scale.y
	cloud._spark_in = 0.05
	cloud.follow(beside, null, 0.1)
	if not cloud._spark.visible or cloud._eyes[0].scale.y >= open or cloud._drawn.position.y == 0.0:
		return "No spark, no blink or no bob."
	if cloud._spark_in < 20.0 or cloud._spark_in > 40.0:
		return "The next spark comes in %s s." % cloud._spark_in
	cloud.follow(beside, null, 0.29)
	if cloud._spark.visible or cloud._eyes[0].scale.y != open:
		return "The spark lasts too long."
	cloud._spark_in = 0.05
	cloud.follow(beside, null, 0.1)
	GameSettings.set_reduced_effects(true)
	for tick: int in 100:
		if tick == 50:
			cloud._spark_in = 0.05
		cloud.follow(beside, null, 1.0)
		if cloud._spark.visible or cloud._eyes[0].scale.y != open or cloud._drawn.position.y != 0.0:
			return "With reduced effects something moves or flashes after %d s." % tick
	return ""


# --- What the yard and the wall show --------------------------------------------------------------

func test_the_yard_in_every_stage() -> String:
	return await _here(func(yard: Yard) -> String:
		var me: String = GameState.local_player_id
		var scene: WalkAreaScene = yard._scene(MaybeYard.ID, MaybeYard.CELLS.dip_baths)
		var room: Node = scene.find_child("MaybeYardRoom", true, false)
		var most: int = 0
		var issue: String = ""
		for look: Array in [["", "", 1], ["asked", "", 1], ["loose", "", 0], ["timed", "", 0], ["lagged", "", 0],
				["baked", "", 2], ["settled", "yard", 2], ["settled", "dome", 1]]:
			if look[0] == "":
				GameState.side_state = SideCase.clean()
				GameState.side_changed.emit()
			else:
				at_stage(GameState, look[0], me, {"pick": look[1]})
			StormCloud.in_room(scene, {me: scene.walker}, 0.1)
			if look[0] == "loose":
				_go(scene, "dip_baths")
				scene.use_nearest()
			if int(room.has_node("Sway")) + int(room.has_node("Sway2")) != look[2]:
				issue = "%s should show %d clouds." % [look, look[2]]
			var faces: int = 0
			var follower: Node = scene.get_node_or_null(StormCloud.NAME)
			var parts: Array = scene._root.find_children("*", "MeshInstance3D", true, false)
			if follower != null and not scene._root.is_ancestor_of(follower):
				parts += follower.find_children("*", "MeshInstance3D", true, false)
			for part: MeshInstance3D in parts:
				faces += part.mesh.get_faces().size() / 3
			most = maxi(most, faces)
			var lights: Array = scene._root.find_children("*", "Light3D", true, false).filter(func(light: Node) -> bool: return room.is_ancestor_of(light))
			if faces > 60000 or lights.size() > 4 or lights.filter(func(light: Light3D) -> bool: return light.shadow_enabled).size() > 1:
				issue = "%s: %d triangles, %d lights." % [look, faces, lights.size()]
		scene.free()
		print("Test Yard at its heaviest: %d triangles" % most)
		return issue)


func _box_of(node: Node3D) -> AABB:
	var out := AABB()
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = part.global_transform * part.get_aabb()
		out = box if out.size == Vector3.ZERO else out.merge(box)
	return out


func test_the_eighth_card_on_the_wall() -> String:
	return await _here(func(yard: Yard) -> String:
		var me: String = GameState.local_player_id
		var scene: WalkAreaScene = yard._scene(MaybeShed.ID)
		var room := scene.find_child("MaybeRoom", true, false) as MaybeRoom
		var card := room.find_child("WeatherCard", true, false) as Node3D
		var issue: String = "" if room.sorry_cards.size() == 7 else "The seven cards changed."
		for stage: String in ["asked", "loose", "lagged", "baked", "settled"]:
			at_stage(GameState, stage, me, {"pick": "yard" if stage == "settled" else ""})
			if card.visible != (stage in ["baked", "settled"]):
				issue = "The card at '%s'." % stage
		var mine: AABB = _box_of(card)
		for other: Node3D in room.sorry_cards.values() + [room._frame]:
			if _box_of(other).intersects(mine):
				issue = "It hangs over %s." % other.name
		scene.free()
		return issue)


func test_the_eighth_card_in_the_page() -> String:
	var pages := Pages.new()
	return await pages._run(func() -> void:
		var counted: String = ""
		for stage: String in ["lagged", "baked"]:
			at_stage(GameState, stage, GameState.local_player_id)
			pages._open("wall")
			if pages._shows("Sorry about the weather.") != (stage == "baked"):
				pages._problems.append("The page at '%s'." % stage)
			for label: Label in pages._screen.find_children("*", "Label", true, false):
				if "cards pinned" in label.text:
					if counted != "" and counted != label.text:
						pages._problems.append("The count changed to '%s'." % label.text)
					counted = label.text
		if counted == "":
			pages._problems.append("The page lost its count.")
		GameState.side_state = SideCase.clean())
