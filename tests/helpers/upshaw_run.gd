extends RefCounted
## Runs a hotel job on a private farm, then over a real guest connection. The
## fourth column is the time the experiment needs, in elapsed game days.
const Offers := preload("res://tests/test_load_offers.gd")
const HOST := GameState.HOST_PLAYER_ID
var job: UpshawJob
var route: Array
var before: Callable
var net := preload("res://tests/test_burrow_coop.gd").new()
var keys := preload("res://tests/test_frostline_clock.gd").new()


func _init(rule: UpshawJob, setup: Callable, steps: Array) -> void:
	job = rule
	before = setup
	route = steps


func _stand(farm: Node, who: String, off: float = 0.0) -> void:
	var place: Dictionary = ElevatorTalk.PLACES[job.person]
	var at := ElevatorTalk.talk_spot(place)
	farm._walkers().in_area[who] = {"area": place.area, "pose": [at.x + off, at.y, at.z, 0.0, 0.0]}


func _wait(step: Array) -> void:
	if step.size() > 3:
		GameClock.advance(step[3])


func solo(misses: Dictionary, trials: Dictionary = {}) -> String:
	return keys._solo(func(farm: Node) -> String:
		before.call(farm)
		var level: int = farm.lab_level()
		farm.lab_xp = farm.xp_for_level(level - 1)
		farm.side_quests()
		if job.offered(farm):
			return "Offered one level early."
		farm.lab_xp = farm.xp_for_level(level)
		farm.side_quests()
		if not job.offered(farm) or farm.side_step(job.id, "talk").ok:
			return "The quest was missing or could start at home."
		var pay: Array = [farm.lab_xp, farm.credits, farm.quest_point_total(HOST)]
		for i: int in route.size():
			_stand(farm, HOST)
			var step: Array = route[i]
			var row: Dictionary = farm.side_state[job.id]
			var stage: String = row.stage
			var page := job.card(row)
			var warned := SideCase.titled(page.title, page).contains(PlayerText.glue(SideCase.words("cost")))
			if warned != misses.has(stage):
				return "Wrong warning at " + stage
			if step.size() > 3:
				var now: float = GameClock.elapsed_days
				var early: Dictionary = farm.call(step[0], job.id, step[1])
				if early.ok or early.line == "" or GameClock.elapsed_days != now:
					return "The wait was skipped or cost an hour at " + stage
			_wait(step)
			for value: float in trials.get(stage, []):
				var now: float = GameClock.elapsed_days
				var tried: Dictionary = farm.side_answer(job.id, value)
				if not tried.ok or tried.line == "" or GameClock.elapsed_days != now or farm.side_state[job.id].stage != stage:
					return "Lost a free try at " + stage
			for value: float in misses.get(stage, []):
				var now: float = GameClock.elapsed_days
				var wrong: Dictionary = farm.side_answer(job.id, value)
				if wrong.ok or wrong.line == "" or farm.side_state[job.id].stage != stage or farm.side_answer(job.id, value).ok:
					return "Bad answer accepted or no explanation at " + stage
				if absf(GameClock.elapsed_days - now - SideCase.WRONG_DAYS) > 0.000001:
					return "One mistake should cost one hour, including a duplicate."
			var got: Dictionary = farm.call(step[0], job.id, step[1])
			if not got.ok or farm.side_state[job.id].stage != step[2]:
				return "Stuck at %s with %s." % [step, got]
			if i == 2 or step[2] in ["watch", "warm", "check"]:
				var saved: Dictionary = Offers.new()._saved(farm)
				var held: Dictionary = farm.side_state[job.id].duplicate()
				var why: String = farm.farm_from_dict(saved)
				if why != "" or farm.side_state[job.id] != held:
					return "Lost progress on load. " + why
		var last: Array = route.back()
		if not QuestEngine.is_done(farm, job.id) or farm.call(last[0], job.id, last[1]).ok:
			return "The last step must finish exactly once."
		if [farm.lab_xp - 90, farm.credits, farm.quest_point_total(HOST) - 1] != pay:
			return "Wrong pay."
		var old: Dictionary = Offers.new()._saved(farm)
		old.side_state.erase(job.id)
		old.quest_state.erase(job.id)
		old.quests_known.erase(job.id)
		var why: String = farm.farm_from_dict(old)
		return "" if why == "" and farm.side_state[job.id] == SideCase.EMPTY else "Old book failed. " + why)


func guest() -> String:
	return net._play(func(farm: Node, friend: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 12.0)
		before.call(farm)
		farm.side_quests()
		var who: String = net._id(friend)
		for step: Array in route:
			_wait(step)
			var old: Dictionary = farm.side_state[job.id].duplicate()
			var args := [job.id, step[1]]
			var attempts: Array = []
			farm._walkers().in_area.erase(who)
			attempts.append(net._ask(friend, step[0], args))
			_stand(farm, who, -6.0)
			attempts.append(farm.call(step[0], job.id, step[1], who))
			_stand(farm, who)
			farm._in_transit[who] = 1
			attempts.append(farm.call(step[0], job.id, step[1], who))
			farm._in_transit.erase(who)
			farm._campers[who] = true
			farm._beds().in_bed.append(who)
			attempts.append(farm.call(step[0], job.id, step[1], who))
			farm._beds().in_bed.erase(who)
			farm._campers.erase(who)
			for attempt: Variant in attempts:
				if (attempt is Dictionary and attempt.ok) or farm.side_state[job.id] != old:
					return "Accepted %s away from the giver." % [step]
			var reply: Variant = net._ask(friend, step[0], args)
			var row: Dictionary = farm.side_state[job.id]
			if not reply is Dictionary or not reply.ok or row.stage != step[2] or row.by != who:
				return "Guest failed at %s with %s." % [step, reply]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return friend.commands.state.side_state[job.id] == row):
				return "Missing guest update at " + str(step)
		var late: Node = net._join()
		if late == null or late.commands.state.side_state[job.id] != farm.side_state[job.id]:
			return "Late join missed the repair."
		return "" if QuestEngine.is_done(friend.commands.state, job.id) else "Guest missed the reward.")


## A real click on a figure, and the topic alongside the regular conversation.
func conversation(figure: String) -> String:
	var rooms := preload("res://tests/test_elevator_ui.gd").new()
	var place: Dictionary = ElevatorTalk.PLACES[job.person]
	return await rooms._in_room(place.area, "running", func(scene: WalkAreaScene) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12.0)
		before.call(GameState)
		GameState.side_quests()
		scene.walker.position = ElevatorTalk.talk_spot(place)
		await keys._physics()
		var click := scene.find_child("TalkSpot" + figure, true, false) as Clickable
		if click == null:
			return "Missing " + figure
		click.clicked.emit()
		await keys._frames()
		var talk := scene.get_tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if talk == null or talk.npc_id != job.person:
			return "No conversation."
		var parent := talk.get_parent()
		var topic: Button
		for choice: Button in talk._choices:
			if choice.get_meta(&"stop") == job.line("topic"):
				topic = choice
		if topic == null or talk._choices.size() < 2:
			talk.free()
			return "The hotel job or the usual conversation is missing."
		topic.pressed.emit()
		await keys._frames(5)
		var card := keys._page(parent)
		if card == null:
			return "No card after the conversation."
		var why := await _pages(card)
		if why == "":
			why = _keepsake(scene._elevator._hotel)
		card.free()
		return why if why != "" or not RoverController.input_blocked else "Closing the card left walking blocked.")


func _keepsake(props: UpshawHotelProps) -> String:
	if props == null or not props.find_children("*", "CollisionObject3D", true, false).is_empty():
		return "The hotel props are missing or obstruct a walk."
	props.show_book(GameState)
	if job.person == "merritt":
		if not props.strip.visible or not props.stool.visible or absf(props.stool.position.x - props.strip.position.x) > 0.001:
			return "The seat and the mirror do not line up."
		return ""
	if not props.bobs[0].transform.basis.is_equal_approx(props.bobs[1].transform.basis):
		return "The two clocks disagree after the repair."
	if props.warmer.visible != (job.id == PenhallowWindowJam.ID):
		return "The warmer appeared at the wrong time."
	# Even the front edge of the serving shelf must stay in the wall band.
	for part: MeshInstance3D in props.find_children("*", "MeshInstance3D", true, false):
		for vertex: Vector3 in part.mesh.get_faces():
			var at: Vector3 = props.transform * (part.transform * vertex)
			if at.z > -4.60 or at.x < 4.8 or at.x > 6.85 or at.y > ElevatorRoom.WALL_M:
				return "The new furniture left its section of wall at %s." % at
	return ""


func _pages(card: SideCardUI) -> String:
	if card.quest != job.id or card._drawn == null:
		return "The wrong card opened."
	var root := card.get_tree().root
	var kept := [root.size, root.content_scale_size, root.content_scale_aspect, Controls.last_device]
	var why := ""
	for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = dim
		GameSettings.fill(root)
		var stages: Array[String] = [""]
		stages.append_array(job.stages())
		for stage: String in stages:
			var row: Dictionary = GameState.side_state[job.id]
			row.stage = stage
			row.found = UpshawJob.HINT if stage in ["gain", "recipe", "aligned"] else 0
			if stage == "recipe":
				row.found |= 63
			GameState.side_changed.emit()
			why = await keys._fits(card)
			if why == "" and dim.x == 1280 and stage == "":
				why = await keys._use_button(card, job.line("start"), "keys")
				if why == "" and GameState.side_state[job.id].stage != route[0][2]:
					why = "The first button did not start the job."
			if why == "" and dim.x == 844 and stage == "cold":
				why = await _watch(card)
			if why == "" and dim.x == 844 and stage == "views":
				why = await keys._use_button(card, job.line("stand"), "pad")
				if why == "" and card._drawn.value() != 0.0:
					why = "The front view was unreachable."
			if why != "":
				why = "%s at %s: %s" % [stage, dim, why]
				break
		if why != "":
			break
	root.size = kept[0]
	root.content_scale_size = kept[1]
	root.content_scale_aspect = kept[2]
	Controls.last_device = kept[3]
	return why


func _watch(card: SideCardUI) -> String:
	var drop := job.line("drop", {"jar": job.line("window").to_lower()})
	var why: String = await keys._use_button(card, drop, "mouse")
	if why != "":
		return why
	card._drawn._process(20.0)
	if card._shell.note.text != job.line("too_soon") or GameState.side_state[job.id].found != 0:
		return "A drop timed from the lid counted."
	why = await keys._use_button(card, job.line("mark"), "pad")
	if why == "":
		why = await keys._use_button(card, drop, "keys")
	if why != "":
		return why
	card._drawn._process(20.0)
	await keys._frames()
	return "" if GameState.side_state[job.id].found == 1 else "A drop between the marks was lost."


## Two people take separate readings from the same page. The second command
## has the same stage as the first and must preserve the first person's bit.
func split_readings() -> String:
	return net._play(func(farm: Node, friend: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 12.0)
		before.call(farm)
		farm.side_quests()
		_stand(farm, HOST)
		_stand(farm, net._id(friend))
		var first: int = route.find_custom(func(step: Array) -> bool: return step[0] == &"side_read")
		for i: int in first:
			var step: Array = route[i]
			_wait(step)
			if not farm.call(step[0], job.id, step[1]).ok:
				return "Could not reach the reading."
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return friend.commands.state.side_state[job.id] == farm.side_state[job.id]):
			return "The friend missed the question."
		var mine: int = route[first][1]
		var theirs: int = route[first + 1][1]
		if not farm.side_read(job.id, mine).ok:
			return "The first reading failed."
		var reply: Variant = net._ask(friend, &"side_read", [job.id, theirs])
		if not reply is Dictionary or not reply.ok or farm.side_state[job.id].found != ((1 << mine) | (1 << theirs)):
			return "The second reading lost the first."
		return "")
