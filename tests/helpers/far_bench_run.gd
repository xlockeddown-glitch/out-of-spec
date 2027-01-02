extends RefCounted
## Run the same route alone, from a saved hint and through a guest's real command path.

const Solo := preload("res://tests/test_loud_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Clock := preload("res://tests/test_frostline_clock.gd")
var job: FarBenchQuest
var route: Array
var level: int
var id: String


func _init(rule: FarBenchQuest, steps: Array, lab: int) -> void:
	job = rule
	id = rule.id
	route = steps
	level = lab


func stand(farm: Node, who: String, off: float = 0.0) -> void:
	farm.player_places[who] = [job.zone, 0]
	var walkers: Node = farm._walkers()
	walkers.out.erase(who)
	walkers.in_area.erase(who)
	if job.zone == PolarDepth.ZONE:
		farm.rover_zone = job.zone
		farm.rover_transforms[farm.TUNNEL_ROVER] = farm.TUNNEL_START
		var at := TunnelRock.at_in(PolarDepth.hub_grid_for(farm.world_seed), PolarDepth.plan_for(farm.world_seed).sign)
		walkers.in_zone[who] = {"zone": job.zone, "depth": 0, "pose": [at.x + off, 0.0, at.z, 0.0, 0.0]}
	else:
		var board: Vector3 = DeimosHub.DEIMOS_SPOTS.Board if job.zone == Shuttle.DEIMOS else PhobosHub.SPOTS.Board
		walkers.on_moon[who] = {"moon": CoopWalkers.moon_room(job.zone, 0), "pose": [board.x + off, 0.0, board.z, 0.0, 0.0]}


func solo(xp: int, after: Callable = Callable()) -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		farm.lab_xp = farm.xp_for_level(level)
		if job.zone == PolarDepth.ZONE and job.zone not in farm.zones_unlocked:
			farm.zones_unlocked.append(job.zone)
		farm.side_quests()
		if farm.quest_state.has(id):
			return "Offered before a visit."
		Offers._before_far_board(farm, job.zone, level - 1)
		farm.side_quests()
		if farm.quest_state.has(id):
			return "Offered below the lab level."
		farm.lab_xp = farm.xp_for_level(level)
		farm.side_quests()
		stand(farm, who, 16.0)
		if not farm.quest_state.has(id) or farm.side_step(id, "talk").ok:
			return "Missing offer or usable out of reach."
		stand(farm, who)
		var reward := [farm.credits, farm.lab_xp + xp, QuestEngine.points_of(farm, who) + 1]
		var saved := false
		for action: Array in route:
			var stage: String = farm.side_state[id].stage
			var page := job.card(farm.side_state[id])
			if not page.choices.has(action[1]) or bool(page.get("cost", false)) != (action[0] == &"side_answer"):
				return "Missing key or wrong cost at " + stage
			if action[0] == &"side_answer":
				for wrong: float in page.choices:
					if wrong == action[1]:
						continue
					var start := GameClock.elapsed_days
					for attempt: int in 2:
						var reply: Dictionary = farm.side_answer(id, wrong)
						if reply.ok or reply.line.is_empty() or not job.card(farm.side_state[id]).lines.has(reply.line) \
								or not is_equal_approx(GameClock.elapsed_days - start, SideCase.WRONG_DAYS):
							return "Bad hint or cost for %s at %s." % [wrong, stage]
					if not saved:
						var why := reload_hint(farm, who, action[1])
						if why != "":
							return why
						saved = true
			var before := GameClock.elapsed_days
			var result: Dictionary = farm.call(action[0], id, action[1])
			if not result.ok or farm.side_state[id].stage != action[2] or before != GameClock.elapsed_days:
				return "Stopped at %s with %s." % [stage, result]
			if farm.call(action[0], id, action[1], who, stage).ok or GameClock.elapsed_days != before:
				return "A late press counted twice at " + stage
		if not saved or not QuestEngine.is_done(farm, id) or [farm.credits, farm.lab_xp, QuestEngine.points_of(farm, who)] != reward:
			return "Missing save, ending or reward."
		return after.call(farm, who) if after.is_valid() else "")


func reload_hint(farm: Node, who: String, right: float) -> String:
	var data := Offers.new()._saved(farm)
	var copy := Offers.new()._farm()
	copy.walkers_node = farm.walkers_node
	var why: String = copy.farm_from_dict(data.duplicate(true))
	if why == "":
		stand(copy, who)
		if copy.side_state[id] != farm.side_state[id] or not copy.side_answer(id, right).ok:
			why = "Lost the hint or could not continue."
	copy.free()
	data.side_state.erase(id)
	data.quest_state.erase(id)
	data.quests_known.erase(id)
	copy = Offers.new()._farm()
	if why == "":
		why = copy.farm_from_dict(data)
		if why == "" and copy.side_state[id] != SideCase.EMPTY:
			why = "An old save acquired progress."
	copy.free()
	return why


func guest_run() -> String:
	var net := preload("res://tests/test_burrow_coop.gd").new()
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_far_board(farm, job.zone, level)
		farm.side_quests()
		var who: String = net._id(guest)
		stand(farm, who)
		for action: Array in route:
			var prior: Dictionary = farm.side_state[id].duplicate()
			var place: Array = farm.player_places[who]
			for away: String in ["home", "travel", "camp"]:
				match away:
					"home": farm.player_places[who] = [ZonePresence.FARM, 0]
					"travel": farm._in_transit[who] = place
					"camp":
						farm._campers[who] = true
						farm._beds().in_bed.append(who)
				var denied: Variant = farm.call(action[0], id, action[1], who) if away == "camp" \
					else net._ask(guest, action[0], [id, action[1]])
				farm._beds().in_bed.erase(who)
				farm._campers.erase(who)
				farm._in_transit.erase(who)
				farm.player_places[who] = place
				if not denied is Dictionary or denied.ok or farm.side_state[id] != prior:
					return "Expected refusal during %s at %s." % [away, action]
			var reply: Variant = net._ask(guest, action[0], [id, action[1]])
			var row: Dictionary = farm.side_state[id]
			if not reply is Dictionary or not reply.ok or row.stage != action[2] or row.by != who:
				return "Guest failed at %s with %s." % [action, reply]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return guest.commands.state.side_state[id] == row):
				return "Guest missed " + str(action)
		if not QuestEngine.is_done(guest.commands.state, id):
			return "Guest missed the reward."
		var late: Node = net._join()
		if late == null or late.commands.state.side_state[id] != farm.side_state[id]:
			return "A late guest missed the ending."
		return "")


func window() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		Offers._before_far_board(farm, job.zone, level)
		farm.side_quests()
		stand(farm, who)
		if not farm.side_step(id, "talk").ok:
			return "Did not start."
		farm.player_places.erase(who)
		var shut: float = Shuttle.next_window(job.zone, GameClock.elapsed_days).end
		GameClock.elapsed_days = shut
		var flight := Shuttle.next_bookable(job.zone, shut)
		var quest := DataManager.get_record(&"quests", id, "quests")
		if not QuestLead.waits(farm, who, quest):
			return "The shut moon still leads."
		for row: Dictionary in QuestLog.open_of(farm, who):
			if row.id == id and row.step.contains(Shuttle.clock_text(flight)) and row.step.contains(SP811.integer(floori(flight) + 1)):
				GameClock.elapsed_days = flight
				stand(farm, who)
				if not QuestLead.waits(farm, who, quest) and farm.side_step(id, route[1][1]).ok:
					return ""
		return "Missing the next flight or the first reading.")


func sizes() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var held := [root.size, root.content_scale_size, root.content_scale_aspect, GameState.side_state, GameState.quest_state, RoverController.input_blocked]
	var check := Clock.new()
	var why := ""
	GameState.side_state = SideCase.clean()
	GameState.quest_state = {id: {"done": -1}}
	for size: Vector2i in Clock.SIZES:
		root.size = size
		GameSettings.fill(root)
		job.open_board(root, func() -> void: pass)
		var page := check._page(root)
		if page == null:
			why = "No card."
			break
		for action: Array in route:
			var row: Dictionary = GameState.side_state[id]
			if action[0] == &"side_answer":
				row.value = job.card(row).choices.keys().filter(func(n: float) -> bool: return n != action[1]).front()
				row.found = FarBenchQuest.HINT
			GameState.side_changed.emit()
			why = await check._fits(page)
			if why != "":
				break
			row.merge({"stage": action[2], "found": 0, "value": action[1] if action[1] is float else 0.0}, true)
		if why == "":
			GameState.side_changed.emit()
			why = await check._fits(page)
		page.free()
		GameState.side_state = SideCase.clean()
		if why != "" or RoverController.input_blocked != held[5]:
			why = why if why != "" else "The board kept the controls."
			break
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	GameState.side_state = held[3]
	GameState.quest_state = held[4]
	RoverController.input_blocked = held[5]
	return why


func moon_board() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var held := [root.physics_object_picking, GameState.quest_state, GameState.side_state, RoverController.input_blocked,
		GameState.shuttle_trips, Clickable.hovered]
	GameState.shuttle_trips = {GameState.local_player_id: {"moon": job.zone, "ends_at": GameClock.elapsed_days + 1}}
	Clickable.hovered = null
	RoverController.input_blocked = false
	GameState.quest_state = {id: {"done": -1, "steps_done": []}}
	GameState.side_state = SideCase.clean()
	var scene := SceneSwitcher.DEIMOS_SCENE if job.zone == Shuttle.DEIMOS else SceneSwitcher.PHOBOS_SCENE
	var hub := (load(scene) as PackedScene).instantiate() as PhobosHub
	root.add_child(hub)
	hub.walker.global_position = hub._spots().Board
	var picked := hub._key_pick()
	if picked == hub.board_click:
		picked.activate()
	var page := Clock.new()._page(hub)
	var ok := page != null and page.quest == id and page._again != null and page._again.visible
	if page and page._again:
		page._hold_until = 0
		page._again.pressed.emit()
		ok = ok and hub._hint.text == hub._board_text() and GameState.side_state[id].stage == ""
	var shelf := hub.get_node("MailTimers" if job.zone == Shuttle.DEIMOS else "ParcelTray") as FarBenchProps
	ok = ok and not shelf.visible
	GameState.side_state[id].stage = job.stages().back()
	GameState.side_changed.emit()
	ok = ok and shelf.visible and shelf.mesh.get_surface_count() == 1 and shelf.position.y > 2.5
	hub.free()
	root.physics_object_picking = held[0]
	GameState.quest_state = held[1]
	GameState.side_state = held[2]
	RoverController.input_blocked = held[3]
	GameState.shuttle_trips = held[4]
	Clickable.hovered = held[5]
	return "" if ok else "Missing radio, notices or equipment at the board."
