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
	if lock.count != 1007 or lock.presses.length() > CoopSession.MAX_TEXT or not host.replay(lock.presses, "open"):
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
				[day, 0, "00000", "clean"], [day, 0, wild, "clean"], [day, 0, args[2] + "0", "clean"],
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
		_stand(farm, who, 3.01)
		if _ask(guest, ACTION, _args(copy, 0)).ok:
			return "Guest used the host's feet."
		_stand(farm, who)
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
			var page := Notebook.sections(Notebook.COLONY, copy, id)
			if Notebook.tally([page.back()]) != [1, 1] or page.back().rows[0].text != "2 opened, 2 clean, 2 of 12 things":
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
		if shelf.stage != pair[1] or shelf.names.visible != (pair[0] == 40):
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
