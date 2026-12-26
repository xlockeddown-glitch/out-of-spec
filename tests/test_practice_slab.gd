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
			if which == 1 and n <= Slab.route(773 * day, day, 0).shortest.length():
				return "Harder took no extra moves."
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
	state.walkers_node.on_moon[ME] = {"moon": Shuttle.PHOBOS, "pose": [3.0, 0.0, 27.99, 0.0, 0.0]}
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
		for attempt: int in 3:
			var route: int = attempt % 2
			var result: String = commands.execute(ME, &"climb_slab", [day, route, path if route == 0 else hard])
			if (result == "") != (attempt < 2) or f.slab_total != mini(attempt + 1, 2):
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
	var saved_rows := GameState.slab_climbs
	GameState.slab_climbs = {"player_4": {"total": 1}, ME: {"total": 22}, "player_2": {"total": 3}, "player_3": {"total": 5}}
	var triangles: int = 0
	for i: int in Slab.FLAGS.size():
		for total: int in [Slab.FLAGS[i] - 1, Slab.FLAGS[i]]:
			GameState.slab_total = total
			prop._paint()
			var n: int = prop.art.mesh.get_faces().size() / 3
			if Slab.flags(total) != i + int(total == Slab.FLAGS[i]) or (total == Slab.FLAGS[i] and n <= triangles) or n > 4000 or prop.names.visible != (total >= 50):
				errors.append("Bad flag at %d." % total)
			triangles = n
	if prop.names.text != "\n".join([CoopUI.player_name(ME), CoopUI.player_name("player_3"), CoopUI.player_name("player_2")]):
		errors.append("Wrong climbers on the sign.")
	print("Slab with fifth flag and sign: %d mesh triangles" % triangles)
	GameState.slab_climbs = saved_rows
	GameState.slab_total = previous
	hub.camera.follow_smoothing = 0
	hub.camera._process(0)
	await hub.get_tree().physics_frame
	var screen := hub.camera.unproject_position(hub.slab_click.global_position)
	var origin := hub.camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + hub.camera.project_ray_normal(screen) * 80, 9)
	query.collide_with_areas = true
	if hub.get_world_3d().direct_space_state.intersect_ray(query).get("collider") != hub.slab_click:
		errors.append("Cannot click through the camera.")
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

func _play(page: SlabUI, path: String) -> void:
	for i: int in path.length():
		var move: int = path.unicode_at(i) - 65
		page.pick(page.state[move % 2])
		page.pick(move / 2)

func test_screen_moves_controller_and_interruptions() -> String:
	var errors: Array[String] = []
	var hub := (load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate() as PhobosHub
	var trips := GameState.shuttle_trips.duplicate(true)
	var time := GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 5.99)
	var who := GameState.local_player_id
	GameState.shuttle_trips[who] = {"moon": Shuttle.PHOBOS, "ends_at": GameClock.elapsed_days + 1.0}
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	hub.change_scene = func(_scene: String) -> void: pass
	hub.walker.position = Slab.SITE + Vector3.RIGHT * 9.01
	if hub._can_prompt(hub.slab_click):
		errors.append("Out of reach.")
	for stop: String in ["walk", "storm", "menu", "talk", "lost", "day", "trip"]:
		hub.walker.position = Slab.SITE + Vector3.RIGHT * 8.99
		Input.action_press(&"ui_up")
		hub.slab_click.activate()
		var page := hub.get_node("UI/SlabUI") as SlabUI
		if stop == "walk":
			var root := hub.get_tree().root
			var scale := root.content_scale_factor
			root.content_scale_factor = GameSettings.TEXT_SIZES.back()
			await hub.get_tree().process_frame
			if page.size.x < 880 or page.size.y < 720:
				errors.append("Clipped at large text.")
			root.content_scale_factor = scale
		Input.action_release(&"ui_up")
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_Y
		stick.axis_value = -0.9
		page._input(stick)
		if page.cursor != 0:
			errors.append("Held at opening.")
		stick.axis_value = 0
		page._input(stick)
		stick.axis_value = -1
		page._input(stick)
		page._input(stick)
		var press := InputEventJoypadButton.new()
		press.button_index = JOY_BUTTON_DPAD_RIGHT
		press.pressed = true
		page._input(press)
		press.pressed = false
		page._input(press)
		stick.axis = JOY_AXIS_RIGHT_X
		page._input(stick)
		if page.cursor != 4:
			errors.append("Stick or D-pad.")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = page.size / 2 - Vector2(440, 360) + page._point(1)
		page._gui_input(click)
		var key := InputEventKey.new()
		key.keycode = KEY_LEFT
		key.pressed = true
		page._input(key)
		if page.hand != 1 or page.cursor != 0:
			errors.append("Mouse and keyboard lost the hand.")
		press.button_index = JOY_BUTTON_A
		press.pressed = true
		page._input(press)
		if page.hand != 0:
			errors.append("Pad could not pick a hand.")
		page.pick(Slab.BELL)
		if page.path != "" or page.state != Slab.START or page.note == "":
			errors.append("A bad move cost something.")
		_play(page, page.route.shortest.left(1))
		if page.path.length() != 1:
			errors.append("Stale draft.")
		if stop == "walk":
			page.pick(SlabUI.HARD)
			page.route = Slab.new(4, 3, 1)
			page.route.kinds[4] = Slab.EDGE
			page.route.kinds[5] = Slab.EDGE
			page.route.kinds[8] = Slab.SLOPER
			page.pick(4)
			page.pick(5)
			page._process(1.0)
			if page.state != Slab.START or not page.note.contains("No holds"):
				errors.append("Stranded on an edge.")
		var interrupt := Control.new()
		match stop:
			"walk": hub.walker.position = PhobosHub.ARRIVE_AT
			"storm": hub._leaving = true
			"menu", "talk":
				interrupt.name = stop
				hub.add_child(interrupt)
				interrupt.add_to_group(QuestsUI.MODAL_GROUP)
			"lost":
				if not CoopSession.lost.is_connected(page.queue_free):
					errors.append("Missing disconnect guard.")
				page.queue_free()
			"day": GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 6.0)
			"trip": GameState.shuttle_trips.erase(who)
		page._process(0)
		if not page.is_queued_for_deletion():
			errors.append(stop)
		page.free()
		interrupt.free()
		hub._leaving = false
		if stop == "day":
			GameClock.elapsed_days = time
	GameState.shuttle_trips = trips
	hub.free()
	return ", ".join(errors)

func test_refusal_retry_and_long_wander() -> String:
	var errors: Array[String] = []
	var hub := (load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate() as PhobosHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	var page := SlabUI.new(hub)
	hub.get_node("UI").add_child(page)
	var sent: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, args: Array) -> Variant:
		sent.append(args)
		return "Too far." if sent.size() == 1 else null
	_play(page, page.route.shortest)
	if page.paid[0] or not page.note.contains("wasn't saved"):
		errors.append("A refusal showed as finished.")
	_play(page, "EA".repeat(200) + page.route.shortest)
	if not page.retry or page.paid[0] or page.route.replay(sent.back()[2]) != 0 or page.moves <= Slab.LIMIT:
		errors.append("Lost or upgraded a long route.")
	var saved := _host(func(f: State, commands: Node, _day: int, _path: String) -> String:
		f.set_world_seed(GameState.world_seed)
		FarmCommands.remote = func(action: StringName, args: Array) -> String:
			sent.append(args)
			FarmCommands.guest = false
			var reply: String = commands.execute(ME, action, args)
			FarmCommands.guest = true
			return reply
		page.pick(SlabUI.RESET)
		FarmCommands.guest = false
		if sent.size() != 3 or sent[1] != sent[2] or page.paid[0] != 1:
			return "Did not resend the same climb."
		if commands.execute(ME, &"climb_slab", sent[1]) == "" or f.skill_xp("climbing", ME) != 1 or f.slab_total != 1:
			return "Late first request paid again."
		return "")
	if saved != "":
		errors.append(saved)
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	hub.free()
	return ", ".join(errors)
