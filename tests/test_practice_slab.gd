extends RefCounted

const Slab := preload("res://scripts/world/practice_slab.gd")

func _slow(r: PracticeSlab) -> int:
	var seen: Dictionary = {Slab.START: true}
	var layer: Array[Vector3i] = [Slab.START]
	var depth: int = 0
	while not layer.is_empty():
		depth += 1
		var more: Array[Vector3i] = []
		for s: Vector3i in layer:
			for h: int in 2:
				for t: int in r.points.size():
					if s.z == 1 - h or t in [s.x, s.y] or r.points[t].distance_to(r.points[s[1 - h]]) > r.reach:
						continue
					var pair: Array[int] = [r.kinds[t], r.kinds[s[1 - h]]]
					if Slab.SLOPER in pair and Slab.JUG not in pair:
						continue
					if t == Slab.BELL:
						return depth
					var next: Vector3i = s
					next[h] = t
					next.z = 1 - h if pair[1] == Slab.EDGE else -1
					if not seen.has(next):
						seen[next] = true
						more.append(next)
		layer = more
	return -1

func test_shortest_over_two_hundred_days() -> String:
	var usec: int = 0
	for day: int in 200:
		for which: int in 2:
			var start: int = Time.get_ticks_usec()
			var r := Slab.route(773 * day, day, which)
			usec += Time.get_ticks_usec() - start
			var n: int = r.shortest.length()
			if n == 0 or n != _slow(r) or r.replay(Slab.pack(r.shortest)) != 2:
				return "No shortest climb on day %d route %d." % [day, which]
			if r != Slab.route(773 * day, day, which) or r.points == Slab.route(773 * day, day + 1, which).points:
				return "The routes did not change with the day."
			if [r.grade(n + 2), r.grade(n + 3), r.grade(n + 6), r.grade(n + 7)] != [2, 1, 1, 0]:
				return "Wrong grade boundaries."
	print("Slab generation including search averaged %d us" % (usec / 400))
	return ""

func test_edges_slopers_and_jugs() -> String:
	var r := Slab.new(2, 1, 0)
	r.kinds[4] = Slab.EDGE
	r.kinds[5] = Slab.JUG
	var ledge := r.step(Slab.START, 0, 4)
	var rested := r.step(ledge, 1, 5)
	if r.reason(Slab.START, 0, 2) != "" or r.reason(ledge, 1, 2) == "" or r.reason(ledge, 1, 5) != "":
		return "A sloper must have a jug."
	if r.reason(rested, 1, 1) == "" or r.reason(rested, 0, 1) != "":
		return "An edge can rest through just one move."
	return ""

const State := preload("res://scripts/autoload/GameState.gd")
const ME := GameState.HOST_PLAYER_ID

func _host(check: Callable) -> String:
	var state := State.new()
	state.build_registry()
	state.set_world_seed(84)
	var commands: Node = FarmCommands.get_script().new()
	commands.state = state
	state.walkers_node = CoopWalkers.get_script().new()
	commands.walkers = state.walkers_node
	state.player_places[ME] = [Shuttle.PHOBOS, 0]
	state.shuttle_trips[ME] = {"moon": Shuttle.PHOBOS, "ends_at": GameClock.elapsed_days + 0.3}
	state.walkers_node.on_moon[ME] = {"moon": Shuttle.PHOBOS, "pose": [3, 0, 27.99, 0, 0]}
	var day := GameClock.get_day_index()
	var answer: String = check.call(state, commands, day, Slab.pack(Slab.route(84, day, 0).shortest))
	state.walkers_node.free()
	state.free()
	commands.free()
	return answer

func test_host_replays_every_move_or_changes_nothing() -> String:
	return _host(func(f: State, commands: Node, day: int, path: String) -> String:
		var position: Dictionary = f.walkers_node.on_moon[ME]
		for why: String in ["wrong moon", "tunnel", "far", "riding", "nan", "moves"]:
			f.player_places[ME] = [Shuttle.DEIMOS if why == "wrong moon" else Shuttle.PHOBOS, 0]
			position.moon = "tunnel" if why == "tunnel" else Shuttle.PHOBOS
			position.pose[2] = NAN if why == "nan" else (28.01 if why == "far" else 27.99)
			f.walkers_node.riding.clear()
			if why == "riding":
				f.walkers_node.riding[ME] = "rover"
			var before := var_to_bytes(f.farm_to_dict())
			var cases: Array = [[day, 0, path]]
			if why == "moves":
				cases = [[day, 0, Slab.pack("e")], [day, 0, path + path], [day, 0, ""], [day, 0, "smooth"],
					[day, 0, path.left(1).repeat(65)], [day, 2, path], [day - 1, 0, path], [NAN, 0, path], [day, 0, {}], []]
			for args: Array in cases:
				if commands.execute(ME, &"climb_slab", args) == "" or before != var_to_bytes(f.farm_to_dict()):
					return "Paid or changed state for " + why + str(args)
		return "")

func test_only_two_daily_routes_pay() -> String:
	return _host(func(f: State, commands: Node, day: int, path: String) -> String:
		var hard := Slab.pack(Slab.route(84, day, 1).shortest)
		for route: int in [0, 1, 0]:
			var result: String = commands.execute(ME, &"climb_slab", [day, route, path if route == 0 else hard])
			if (result == "") != (f.slab_total <= 2 and (route == 1 or f.slab_total == 1)):
				return "Unexpected daily result " + result
		var xp := f.skill_xp("climbing", ME)
		if f.slab_total != 2 or xp != 6 or xp > 2 * int(Forage.KINDS.stone.xp):
			return "Two smooth routes should pay less than two stones."
		var page: Array[Dictionary] = Notebook.sections(Notebook.COLONY, f, ME)
		var line: Dictionary = page.back().rows.front()
		if line.text != "2 routes, 2 smooth" or Notebook.tally([page.back()]) != [1, 1]:
			return "The notebook lost a climb."
		return "")

func test_shared_count_survives_save_and_forgetting() -> String:
	var f := State.new()
	f.build_registry()
	f.set_world_seed(34)
	f.guest_ids = {"hash": "player_2"}
	f.next_player_number = 3
	f.slab_total = 50
	f.slab_climbs["player_2"] = {"day": 0, "easy": 3, "hard": 1, "total": 50, "smooth": 23}
	var book := f.farm_to_dict()
	var errors: Array[String] = []
	f.slab_total = 0
	if f.farm_from_dict(book) != "" or f.slab_total != 50 or f.slab_climbs != book.slab_climbs:
		errors.append("Save lost the fifth flag.")
	f._forget_a_guest([])
	if not f.slab_climbs.is_empty() or f.slab_total != 50 or f.farm_dict_problem(f.farm_to_dict()) != "":
		errors.append("Forgetting a guest took their flag.")
	for bad: Variant in [null, NAN, INF, -1, "2", [], {}, 1000000001]:
		for key: String in ["day", "total", "easy", "hard", "smooth", "slab_total"]:
			var broken := book.duplicate(true)
			if key == "slab_total":
				broken.slab_total = bad
			else:
				broken.slab_climbs.player_2[key] = bad
			if f.farm_dict_problem(broken) == "":
				errors.append("Accepted " + key)
	book.erase("slab_climbs")
	book.erase("slab_total")
	if f.farm_from_dict(book) != "" or f.slab_total or not f.slab_climbs.is_empty():
		errors.append("Inherited climbs.")
	f.free()
	return str(errors) if errors else ""

func test_flags_footprint_and_camera() -> String:
	var errors: Array[String] = []
	var root := (Engine.get_main_loop() as SceneTree).root
	var other := (load(SceneSwitcher.DEIMOS_SCENE) as PackedScene).instantiate() as DeimosHub
	root.add_child(other)
	if other.has_node("PracticeSlab"):
		errors.append("Slab on Deimos.")
	other.free()
	var hub := (load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate() as PhobosHub
	root.add_child(hub)
	var site := Slab.SITE
	var prop := hub.get_node("PracticeSlab") as SlabProp
	var previous := GameState.slab_total
	var triangles: int = 0
	for i: int in Slab.FLAGS.size():
		for total: int in [Slab.FLAGS[i] - 1, Slab.FLAGS[i]]:
			GameState.slab_total = total
			prop._paint()
			var n: int = prop.art.mesh.get_faces().size() / 3
			if total == Slab.FLAGS[i] and n <= triangles or n > 4000 or prop.names.visible != (total >= 50):
				errors.append("Bad flag at %d." % total)
			triangles = n
	GameState.slab_total = previous
	hub.camera.follow_smoothing = 0
	hub.camera._process(0)
	var bounds := Rect2(hub.camera.unproject_position(site), Vector2.ZERO)
	for i: int in 8:
		var corner: Vector3 = prop.global_transform * SlabProp.FOOT.get_endpoint(i)
		bounds = bounds.expand(hub.camera.unproject_position(corner))
		if maxf(absf(corner.x), absf(corner.z)) > PhobosWalker.EDGE_M:
			errors.append("Off the deck.")
	for plan: Array in MoonPlans.PHOBOS_CRATERS:
		for pit: Vector3 in plan:
			var p := prop.to_local(Vector3(pit.x, 0, pit.y))
			if p.distance_to(p.clamp(SlabProp.FOOT.position, SlabProp.FOOT.end)) <= pit.z + MoonPlans.RIM_REACH_M:
				errors.append("In a crater.")
	for at: Vector3 in PhobosHub.SPOTS.values() + [UmbraLedge.POST, PhobosHub.ARRIVE_AT, Vector3(-14, 0, 1)]:
		if site.distance_to(at) <= PhobosHub.REACH_M or bounds.has_point(hub.camera.unproject_position(at)):
			errors.append("Covered %s." % at)
	hub.free()
	return ", ".join(errors)
