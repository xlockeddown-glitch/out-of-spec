extends "res://tests/coop_farm.gd"

const HOST := GameState.HOST_PLAYER_ID
const ACTION := &"open_stray_case"

func _halve(order: Array[int]) -> String:
	var lock := StrayCases.new()
	lock.order = order
	while lock.up.size() < order.size():
		var left: Array[int] = []
		for i: int in order.size():
			if i not in lock.up and i not in lock.ruled:
				left.append(i)
		if left.is_empty() or lock.count > 28:
			return "The marks lost the next pin."
		var target: int = order[lock.up.size()]
		var pin: int = left[left.size() / 2]
		var clue := lock.press(pin)
		if target != pin and (pin not in lock.ruled or target in lock.ruled or not clue.contains("left" if target < pin else "right")):
			return "Untrue clue for %s." % [order]
	return "" if StrayCases.grade(order.size(), lock.count) == "clean" else "Halving lost clean on %s." % [order]

func test_halving_every_five_and_five_hundred_sevens() -> String:
	for which: int in 2:
		var seen: Dictionary = {}
		for day: int in [120, 500][which]:
			var order := StrayCases.pins(384, day, which)
			if seen.has(order) or order != StrayCases.pins(384, day, which) or order == StrayCases.pins(384, day + 1, which):
				return "Repeated or unstable lock."
			seen[order] = true
			var problem := _halve(order)
			if problem != "":
				return problem
	return ""

func test_every_clue_and_grade_edges() -> String:
	for next: int in 7:
		for pin: int in 7:
			var lock := StrayCases.new()
			lock.order.assign(range(7))
			lock.order.erase(next)
			lock.order.push_front(next)
			if lock.press(pin) != ("Click!" if next == pin else ("Try to the left." if next < pin else "Try to the right.")):
				return "Bad clue."
	for edge: Array in [[5, 11, 17], [7, 17, 27]]:
		for pair: Array in [[edge[1], "clean"], [edge[1]+1, "tidy"], [edge[2], "tidy"], [edge[2]+1, "open"]]:
			if StrayCases.grade(edge[0], pair[0]) != pair[1]:
				return "Bad grade at %s." % [pair]
	return ""

func test_wild_presses_and_twelve_notes() -> String:
	var lock := StrayCases.new()
	lock.order = StrayCases.pins(8, 1, 1)
	for i: int in 1000:
		lock.press(lock.order.back())
	for pin: int in lock.order:
		lock.press(pin)
	var host := StrayCases.new()
	host.order = lock.order
	if lock.count != 1007 or lock.presses.length() > CoopSession.MAX_TEXT or not host.replay(lock.presses) \
			or StrayCases.grade(7, host.count, 1.5) != "open":
		return "A wild player cannot finish."
	var seen: Array[String] = []
	for i: int in 12:
		var note := StrayCases.inside(12, i)
		if note.length() > 90 or note in seen or note != StrayCases.inside(12, i + 12):
			return "Bad rotation at " + note
		seen.append(note)
	return ""

func _args(farm: GameStateScript, which: int) -> Array:
	var day := GameClock.get_day_index()
	return [day, which, "".join(StrayCases.pins(farm.world_seed, day, which)), "clean"]

func _stand(farm: GameStateScript, who: String, distance: float = 0.0) -> void:
	var at := StrayCases.AT + Vector3.RIGHT * distance
	farm.player_places[who] = [Shuttle.DEIMOS, 0]
	farm.walkers_node.on_moon[who] = {"moon": Shuttle.DEIMOS, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}

func test_host_replays_every_press() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var args := _args(farm, 0)
		var day: int = args[0]
		var before := farm.farm_to_dict()
		var cmd: Node = _host_end.commands
		if cmd.execute(HOST, ACTION, args).ok:
			return "Opened on the farm."
		_stand(farm, HOST, 3.01)
		if cmd.execute(HOST, ACTION, args).ok:
			return "Opened outside reach."
		_stand(farm, HOST, 2.99)
		var wild: String = args[2].right(1).repeat(7) + args[2]
		for bad: Array in [[], [day, NAN, "", "clean"], [day, 2, args[2], "clean"], [day, 0, "xxxx", "open"],
				[day, 0, "00000", "clean"], [day, 0, args[2] + "0", "clean"],
				[day, 0, wild.right(1).repeat(51) + args[2], "open"], [day, 0, [2], "clean"]]:
			if cmd.execute(HOST, ACTION, bad).ok or farm.farm_to_dict() != before:
				return "Accepted or changed state for %s." % [bad]
		farm.walkers_node.riding[HOST] = "rover"
		if cmd.execute(HOST, ACTION, args).ok or ACTION not in CoopWalkers.ON_FOOT or ACTION in CoopWalkers.WHILE_RIDING:
			return "Not on foot only."
		farm.walkers_node.riding.clear()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day + 1, 6)
		if cmd.execute(HOST, ACTION, args).ok or not farm.stray_cases.is_empty():
			return "A stale case crossed 06:00."
		return "" if cmd.execute(HOST, ACTION, _args(farm, 0)).ok else "Refused just inside reach.")

func test_two_each_and_late_join() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who := copy.local_player_id
		_stand(farm, HOST)
		_stand(farm, who, 4.01)
		if _ask(guest, ACTION, _args(copy, 0)).ok:
			return "Guest used the host's feet."
		# The host allows a guest one late step.
		_stand(farm, who, 3.99)
		var credits := farm.credits
		for which: int in 2:
			for link: Dictionary in _host_end._links.values():
				link.tokens = float(SessionScript.BURST)
			var args := _args(copy, which)
			var pending := _request(guest, ACTION, args)
			var reply: Dictionary = _host_end.commands.execute(HOST, ACTION, args)
			if not reply.ok or not _both(func() -> bool: return not pending.is_empty()) or pending != [reply]:
				return "Two players got different cases. %s %s" % [reply, pending]
			var before := farm.farm_to_dict()
			if _ask(guest, ACTION, args).ok or farm.farm_to_dict() != before:
				return "Paid the same case twice."
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.stray_cases == farm.stray_cases):
			return "No shelf update."
		var late := _join()
		if late == null or late.commands.state.stray_cases != farm.stray_cases or farm.stray_cases.total != 4:
			return "Late join lost the shelf."
		for id: String in [HOST, who]:
			var xp := farm.skill_xp("bypass", id)
			if xp != 6 or xp > Forage.KINDS.stone.xp * 2 or farm.credits != credits:
				return "A day must fit within two stone pickups."
			var section := _section("LOST PROPERTY", copy, id)
			if Notebook.tally([section]) != [1, 1] or section.rows[0].text != "2 opened, 2 clean, 2 of 12 things":
				return "Wrong personal tally."
		return "")

func test_shared_count_survives_save_and_forgetting() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	var who := "player_2"
	var row := {"day": 0, "opened": 5, "clean": 2, "mask": 3}
	farm.next_player_number = 3
	farm.guest_ids["a".repeat(64)] = who
	farm.stray_cases = {"total": 40, "players": {who: row}}
	var saved := farm.farm_to_dict()
	var other: GameStateScript = GameStateScript.new()
	other.build_registry()
	var problem := other.farm_from_dict(saved)
	if other.stray_cases != farm.stray_cases:
		problem += " Shared count lost on save."
	other._forget_a_guest([])
	if other.stray_cases != {"total": 40, "players": {}} or other.farm_dict_problem(other.farm_to_dict()) != "":
		problem += " Forgetting damaged the shelf."
	saved.erase("stray_cases")
	if other.farm_from_dict(saved) != "" or not other.stray_cases.is_empty():
		problem += " Old save inherited a shelf."
	for bad: Variant in [null, [], NAN, "bad", -1, 1000000001, {}]:
		saved.stray_cases = bad
		if not bad is Dictionary and other.farm_dict_problem(saved) == "":
			problem += " Bad book."
		for key: String in row:
			var broken := row.duplicate()
			broken[key] = bad
			saved.stray_cases = {"total": 40, "players": {who: broken}}
			if other.farm_dict_problem(saved) == "":
				problem += " Bad " + key
		saved.stray_cases = {"total": bad, "players": {who: row}}
		if other.farm_dict_problem(saved) == "":
			problem += " Bad total."
	farm.free()
	other.free()
	return problem

func test_trolley_camera_clearance_and_shelf() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var phobos := (load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate()
	root.add_child(phobos)
	var errors: Array[String] = []
	if phobos.has_node("LostProperty"):
		errors.append("Luggage on Phobos.")
	phobos.free()
	var hub := (load(SceneSwitcher.DEIMOS_SCENE) as PackedScene).instantiate() as DeimosHub
	root.add_child(hub)
	var shelf := hub.get_node("LostProperty") as StrayShelf
	var before := GameState.stray_cases
	var spots := ZoneTrailsOpen.sites(Shuttle.DEIMOS)
	spots.merge({"Arrival": hub.ARRIVE_AT, "Shuttle": hub.shuttle.position, "Hab": Vector3(4, 0, -15)})
	for spot: Vector3 in spots.values():
		if spot.distance_to(shelf.position) <= hub.REACH_M + StrayCases.REACH and spot != hub.ARRIVE_AT:
			errors.append("Reach overlaps %s." % spot)
		if not StrayShelf.clear(AABB(spot - Vector3.ONE, Vector3.ONE * 2)):
			errors.append("Blocked site.")
	for pits: Array in MoonPlans.DEIMOS_CRATERS:
		for pit: Vector3 in pits:
			var radius := pit.z + MoonPlans.RIM_REACH_M
			if not StrayShelf.clear(AABB(Vector3(pit.x, 0, pit.y) - Vector3.ONE * radius, Vector3.ONE * radius * 2)):
				errors.append("Crater overlap.")
	for dash: Dictionary in ZoneTrailsOpen.markers(ZoneTrailsOpen.survey(hub, Shuttle.DEIMOS), Shuttle.DEIMOS, GameState.world_seed):
		if not StrayShelf.clear(AABB(dash.at - Vector3.ONE, Vector3.ONE * 2)):
			errors.append("Trail overlap.")
	hub.camera.follow_smoothing = 0
	hub.camera._process(0)
	await root.get_tree().physics_frame
	for pick: Clickable in [hub.stray_click, hub.board_click, hub.cache_click, hub.console_click, hub.pod_click, hub.camp_click, hub.deep_hatch_click]:
		var px := hub.camera.unproject_position(pick.global_position)
		var start := hub.camera.project_ray_origin(px)
		var ray := PhysicsRayQueryParameters3D.create(start, start + hub.camera.project_ray_normal(px) * 90, 8)
		ray.collide_with_areas = true
		if hub.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != pick:
			errors.append("Camera missed " + pick.name)
	for pair: Array in [[0,0],[1,1],[4,1],[5,2],[11,2],[12,3],[23,3],[24,4],[39,4],[40,5]]:
		GameState.stray_cases = {"total": pair[0], "players": {HOST: {"opened": pair[0]}}}
		GameState.stray_cases_changed.emit()
		if shelf.names.pixel_size > StrayShelf.LETTER + 0.0001 or shelf.stage != pair[1] or shelf.names.visible != (pair[0] == 40):
			errors.append("Wrong stage.")
	var triangles := 0
	var surfaces := 0
	for mesh: MeshInstance3D in shelf.find_children("*", "MeshInstance3D", true, false):
		triangles += mesh.mesh.get_faces().size() / 3
		surfaces += mesh.mesh.get_surface_count()
	print("Lost property: %d triangles in %d mesh surfaces." % [triangles, surfaces])
	if triangles > 3600 or triangles < 1000 or surfaces > 2:
		errors.append("Leave room for the painted lettering.")
	GameState.stray_cases = before
	hub.free()
	return "\n".join(errors)

func test_screen_controls_retry_and_departure() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var scale := tree.root.content_scale_factor
	var clock := GameClock.elapsed_days
	var places := GameState.player_places.duplicate(true)
	var trips := GameState.shuttle_trips.duplicate(true)
	var remote := FarmCommands.remote
	var guest := FarmCommands.guest
	var poses := CoopWalkers.on_moon.duplicate(true)
	tree.root.content_scale_factor = GameSettings.TEXT_SIZES.back()
	GameState.player_places[HOST] = [Shuttle.DEIMOS, 0]
	GameState.shuttle_trips[HOST] = {"moon": Shuttle.DEIMOS, "ends_at": clock + 1}
	var hub := (load(SceneSwitcher.DEIMOS_SCENE) as PackedScene).instantiate() as DeimosHub
	hub.change_scene = func(_path: String) -> void: pass
	tree.root.add_child(hub)
	# A running clock would end the trip halfway through.
	var ran := GameClock.is_processing()
	GameClock.set_process(false)
	var problem: String = await _screen(hub, tree)
	GameClock.set_process(ran)
	hub.free()
	tree.root.content_scale_factor = scale
	GameClock.elapsed_days = clock
	GameState.player_places = places
	GameState.shuttle_trips = trips
	CoopWalkers.on_moon = poses
	FarmCommands.remote = remote
	FarmCommands.guest = guest
	return problem

func _screen(hub: DeimosHub, tree: SceneTree) -> String:
	var root := tree.root
	hub.walker.position = StrayCases.AT + Vector3.BACK * 3.01
	if hub._can_prompt(hub.stray_click):
		return "Trolley prompt too far away."
	hub.walker.position.z -= 0.02
	if not hub._can_prompt(hub.stray_click) or hub.stray_click.verb != "Open a stray case":
		return "Missing trolley prompt."
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	Input.action_press(&"ui_right")
	root.push_input(key)
	Input.action_release(&"ui_right")
	await tree.process_frame
	var page := hub.get_node("StrayCase") as StrayCaseUI
	if not page.message.text.ends_with("until another pin clicks into place."):
		return "The hint reads as a mouse click: %s" % page.message.text
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 0.95
	root.push_input(motion)
	if not page.buttons[2].has_focus():
		return "Held stick moved focus."
	for strength: float in [0.0, 0.8, 1.0]:
		motion.axis_value = strength
		root.push_input(motion)
	if not page.buttons[3].has_focus():
		return "One stick push must move once."
	key.physical_keycode = KEY_LEFT
	key.keycode = KEY_LEFT
	root.push_input(key)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	root.push_input(pad)
	if not page.buttons[2].has_focus() or page.lock.count != 1:
		return "Keyboard move or controller press lost."
	for down: bool in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = page.buttons[1].get_global_rect().get_center()
		mouse.pressed = down
		root.push_input(mouse, true)
	if page.lock.count != 2:
		return "Mouse press lost."
	# A note typed over the lock keeps its own keys; the hub behind gets no other key.
	var focus := root.gui_get_focus_owner()
	key.physical_keycode = KEY_RIGHT
	key.keycode = KEY_RIGHT
	PlaytestNotes._closing = true
	page._input(key)
	PlaytestNotes._closing = false
	if root.gui_get_focus_owner() != focus:
		return "Typing a note moved a pin."
	key.physical_keycode = KEY_Z
	key.keycode = KEY_Z
	key.pressed = false
	root.push_input(key)
	key.pressed = true
	key.physical_keycode = KEY_F11
	key.keycode = KEY_F11
	page._input(key)
	if root.is_input_handled():
		return "The lock kept the note key."
	key.physical_keycode = KEY_Z
	key.keycode = KEY_Z
	page._input(key)
	if not root.is_input_handled():
		return "A key went through the lock."
	page.queue_free()
	await tree.process_frame
	hub.stray_click.activate()
	page = hub.get_node("StrayCase") as StrayCaseUI
	if page.lock.count or not GameState.stray_cases.is_empty():
		return "Kept partial work."
	page.swap.pressed.emit()
	await tree.process_frame
	if page.buttons.size() != 7 or page.shell.panel.size.x > 1536 or page.shell.panel.size.y > 864:
		return "Seven pins overflow."
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _args_sent: Array) -> Dictionary: return {"ok": false}
	for pin: int in page.lock.order:
		page.buttons[pin].pressed.emit()
	if not page.message.text.contains("wasn't saved") or page.retry.visible or page.row.visible:
		return "Displayed a refusal as opened."
	page.queue_free()
	await tree.process_frame
	hub._open_case()
	page = hub.get_node("StrayCase") as StrayCaseUI
	var calls: Array[Array] = []
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(GameState.world_seed)
	farm.walkers_node = WalkersScript.new()
	_stand(farm, HOST)
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		calls.append(args.duplicate())
		if calls.size() == 1:
			return null
		FarmCommands.guest = false
		var answer: Dictionary = farm.callv(action, args + [HOST])
		FarmCommands.guest = true
		return answer
	for pin: int in page.lock.order:
		page.buttons[pin].pressed.emit()
	var waiting := page.retry.visible and page.row.visible
	page.retry.pressed.emit()
	var paid := farm.skill_xp("bypass", HOST)
	farm.walkers_node.free()
	farm.free()
	FarmCommands.guest = false
	if not waiting or calls.size() != 2 or calls[0] != calls[1] or paid != 3 or not page.message.text.contains("clean"):
		return "An unanswered case lost its retry."
	# No answer is not a refusal, and a send that was saved after all says so.
	page.queue_free()
	await tree.process_frame
	hub._open_case()
	page = hub.get_node("StrayCase") as StrayCaseUI
	FarmCommands.guest = true
	var reply := {"ok": false}
	FarmCommands.remote = func(_action: StringName, _args_sent: Array) -> Dictionary: return reply
	for reason: String in [FarmCommands.WAITING_TEXT, FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER]:
		reply.reason = reason
		if page.lock.count:
			page.retry.pressed.emit()
		else:
			for pin: int in page.lock.order:
				page.buttons[pin].pressed.emit()
		if not page.retry.visible or page.finished:
			return "Read no answer as a refusal."
	var before := GameState.stray_cases
	GameState.stray_cases = {"total": 1, "players": {HOST: {"opened": 1, "clean": 1, "day": page.day, "mask": 1 << page.which}}}
	reply.reason = "That case is no longer waiting."
	page.retry.pressed.emit()
	GameState.stray_cases = before
	FarmCommands.guest = false
	if not page.finished or page.retry.visible or not page.message.text.contains("saved the first time"):
		return "Called a saved case lost."
	GameClock.elapsed_days += 1.0
	page._process(0)
	if not page.is_queued_for_deletion() or not hub._hint.text.contains("new day"):
		return "Missing new day farewell."
	await tree.process_frame
	hub._open_case()
	page = hub.get_node("StrayCase") as StrayCaseUI
	page.sending = true
	GameClock.elapsed_days += 1.0
	page._process(0)
	if not page.is_queued_for_deletion() or not hub._hint.text.contains("No answer"):
		return "A day turn hid an unanswered case."
	await tree.process_frame
	GameState.stray_cases = {"total": 2, "players": {HOST: {"opened": 2, "clean": 2, "day": GameClock.get_day_index(), "mask": 3}}}
	var offered := hub._can_prompt(hub.stray_click) or hub._case_in_reach()
	GameState.stray_cases = before
	if offered or not hub._case_in_reach():
		return "The trolley prompt must stop after two cases, and only then."
	RoverController.input_blocked = true
	offered = hub._case_in_reach()
	RoverController.input_blocked = false
	Clickable.hovered = hub.board_click
	offered = offered or hub._case_in_reach()
	Clickable.hovered = null
	if offered:
		return "The trolley took a key meant for something else."
	hub._open_case()
	if not hub.has_node("StrayCase"):
		return "No case the next day."
	GameState.shuttle_trips.erase(HOST)
	GameState.shuttle_trips_changed.emit()
	await tree.process_frame
	await tree.process_frame
	return "Trip left a lock." if hub.has_node("StrayCase") else ""


func _section(title: String, farm: Node, who: String) -> Dictionary:
	for section: Dictionary in Notebook.sections(Notebook.COLONY, farm, who):
		if section.title == title:
			return section
	return {"title": title, "rows": []}


func test_a_forgotten_guest_leaves_a_valid_farm() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		_stand(farm, who)
		if not _ask(guest, ACTION, _args(farm, 0)).ok or not farm.stray_cases.players.has(who):
			return "Setup: the guest opened no case."
		guest.leave()
		if not _both(func() -> bool: return who not in _host_end.players):
			return "Setup: the guest never left."
		# A full list of known guests makes the host forget one when somebody new joins.
		while farm.guest_ids.size() < GameStateScript.MAX_KNOWN_GUESTS:
			farm.guest_ids[str(farm.next_player_number).sha256_text()] = "player_%d" % farm.next_player_number
			farm.next_player_number += 1
		var late := _join()
		if late == null or who in farm.guest_ids.values():
			return "Setup: nobody was forgotten."
		if farm.stray_cases != {"total": 1, "players": {}} or farm.farm_dict_problem(farm.farm_to_dict()) != "":
			return "Forgetting broke the save. " + farm.farm_dict_problem(farm.farm_to_dict())
		_now += 1000000
		_host_sync.tick(_now)
		var copy: GameStateScript = late.commands.state
		if not _both(func() -> bool: return copy.stray_cases == farm.stray_cases):
			return "The new guest kept another shelf."
		_stand(farm, copy.local_player_id)
		if not _ask(late, ACTION, _args(copy, 0)).ok or farm.stray_cases.total != 2:
			return "The new guest could not open a case."
		return farm.farm_dict_problem(farm.farm_to_dict()))

func test_many_days_and_a_clock_set_back_still_save() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_stand(farm, HOST)
		var today := GameClock.get_day_index()
		var total := 0
		# The long jump's record is kept in the same place and has to stay.
		var jumped := {"day": today, "jumps": {HOST: 700}, "ring": [], "bell": [], "record": {"who": HOST, "cm": 700}}
		farm.moon_play = jumped
		for day: int in [today, today + 1, today + 2, today + 5, today + 1, today]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 8.0)
			for which: int in 2:
				if not farm.open_stray_case.callv(_args(farm, which) + [HOST]).ok:
					return "Refused case %d on day %d." % [which, day]
				total += 1
				var problem := farm.farm_dict_problem(farm.farm_to_dict())
				if problem != "":
					return "Day %d: %s" % [day, problem]
		if farm.moon_play != jumped:
			return "The jumps are gone: %s" % farm.moon_play
		var row: Dictionary = farm.stray_cases.players[HOST]
		return "" if farm.stray_cases.total == total and row.opened == total and row.day == today else "Lost count: %s" % [farm.stray_cases])
