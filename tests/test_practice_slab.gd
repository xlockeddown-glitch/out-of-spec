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
			if which == 1 and n > 8:
				return "Harder needs more than eight moves on day %d." % day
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
		var section: Dictionary = _section("ON FOOT", f, ME)
		var line: Dictionary = section.rows.front()
		if line.text != "2 routes, 2 smooth" or Notebook.tally([section]) != [1, 1]:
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
	# The click body is not in the physics space on the first frame after the hub is added.
	var hit := false
	var deadline: SceneTreeTimer = hub.get_tree().create_timer(2.0)
	while deadline.time_left > 0.0:
		hub.camera._process(0)
		await hub.get_tree().physics_frame
		var screen: Vector2 = hub.camera.unproject_position(hub.slab_click.global_position)
		var origin: Vector3 = hub.camera.project_ray_origin(screen)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + hub.camera.project_ray_normal(screen) * 80, 9)
		query.collide_with_areas = true
		if hub.get_world_3d().direct_space_state.intersect_ray(query).get("collider") == hub.slab_click:
			hit = true
			break
	if not hit:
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
	var saved: Dictionary = SaveGame.snapshot()
	var paused: bool = GameClock.paused
	var morning_waits: bool = GameClock.morning_waits
	var before_dawn: float = GameClock.elapsed_at_hour(2, 5.99)
	# Layout yields to the running game. Keep dawn from closing the slab before the day case.
	GameClock.paused = true
	GameClock.morning_waits = false
	GameClock.elapsed_days = before_dawn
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
		var page := hub.get_node_or_null("UI/SlabUI") as SlabUI
		if page == null:
			Input.action_release(&"ui_up")
			errors.append("The slab did not open for %s." % stop)
			break
		if stop == "walk":
			var root := hub.get_tree().root
			var scale := root.content_scale_factor
			root.content_scale_factor = GameSettings.TEXT_SIZES.back()
			var fit_by: SceneTreeTimer = hub.get_tree().create_timer(2.0)
			var fitted := false
			while fit_by.time_left > 0.0:
				await hub.get_tree().process_frame
				if not is_instance_valid(page):
					break
				if page.size.x >= 880.0 and page.size.y >= 720.0:
					fitted = true
					break
			if not fitted:
				errors.append("Clipped at large text.")
			root.content_scale_factor = scale
		Input.action_release(&"ui_up")
		if not is_instance_valid(page):
			errors.append("The slab closed while the page was laying out.")
			break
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
			"day": GameClock.skip_to_next_morning()
			"trip": GameState.shuttle_trips.erase(who)
		page._process(0)
		if not page.is_queued_for_deletion():
			errors.append(stop)
		page.free()
		interrupt.free()
		hub._leaving = false
		if stop == "day":
			GameClock.elapsed_days = before_dawn
	hub.free()
	var restored: String = SaveGame.restore(saved)
	GameClock.paused = paused
	GameClock.morning_waits = morning_waits
	if restored != "":
		errors.append(restored)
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

func _page_with(hub: PhobosHub) -> SlabUI:
	var page := SlabUI.new(hub)
	hub.get_node("UI").add_child(page)
	return page

func _paid_row(page: SlabUI, grade: int) -> void:
	GameState.slab_climbs = {GameState.local_player_id: {"day": page.day, "easy": grade + 1, "hard": 0, "total": 1, "smooth": int(grade == 2)}}

func test_late_answer_never_shows_a_paid_climb_as_unsaved() -> String:
	var errors: Array[String] = []
	var hub := (load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate() as PhobosHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	var rows := GameState.slab_climbs
	var sent: Array = []
	var reply: Array = [FarmCommands.MAYBE_DONE_TEXT]
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, args: Array) -> Variant:
		sent.append(args)
		return reply[0]
	for round: int in 5:
		GameState.slab_climbs = {}
		sent.clear()
		var page := _page_with(hub)
		reply[0] = [FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT, PracticeSlab.ALREADY, "Too far.", ZonePresence.NO_ANSWER][round]
		_play(page, page.route.shortest)
		if round in [0, 1, 4]:
			if not page.retry or page.paid[0] or page.path != page.route.shortest or page.note.contains("wasn't saved"):
				errors.append("Round %d lost the path or said too much: %s" % [round, page.note])
			if round == 1 and not page.note.contains("Still saving"):
				errors.append("Waiting text.")
			# The host did hold the climb after all: the row now says so.
			_paid_row(page, 2)
			page.pick(SlabUI.RESET)
			if page.paid[0] != 3 or page.retry or sent.size() != 1 or page.note != "Climb saved.":
				errors.append("Round %d resent a paid climb." % round)
		elif round == 2:
			if page.paid[0] == 0 or page.retry or page.note != PracticeSlab.ALREADY:
				errors.append("Told it was already done, still unsaved.")
		else:
			if page.paid[0] != 0 or not page.note.contains("wasn't saved"):
				errors.append("A plain refusal must stay unsaved.")
			# A late answer: the refusal arrives after the row was written.
			_play(page, page.route.shortest)
			if page.paid[0] != 0:
				errors.append("Paid without a row.")
			reply[0] = "Too far."
			_paid_row(page, 1)
			page.pick(SlabUI.RESET)
			page.pick(SlabUI.RESET)
		page.free()
	GameState.slab_climbs = rows
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	hub.free()
	return ", ".join(errors)

func test_waiting_keeps_the_finished_path_and_resends_it() -> String:
	var errors: Array[String] = []
	var hub := (load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate() as PhobosHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	var rows := GameState.slab_climbs
	GameState.slab_climbs = {}
	var sent: Array = []
	var reply: Array = [FarmCommands.WAITING_TEXT]
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, args: Array) -> Variant:
		sent.append(args)
		return reply[0]
	var page := _page_with(hub)
	_play(page, page.route.shortest)
	if not page.retry or page.path != page.route.shortest or page.cursor != SlabUI.RESET:
		errors.append("Waiting dropped the climb.")
	reply[0] = ""
	page.pick(SlabUI.RESET)
	if sent.size() != 2 or sent[0] != sent[1] or page.paid[0] == 0:
		errors.append("Did not resend the same path.")
	GameState.slab_climbs = rows
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	hub.free()
	return ", ".join(errors)

func test_refusal_after_closing_reaches_the_player_by_toast() -> String:
	var errors: Array[String] = []
	var hub := (load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate() as PhobosHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	var reply: Array = ["Too far."]
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return reply[0]
	var gone := Node.new()
	hub.add_child(gone)
	gone.queue_free()
	for text: String in ["Too far.", PracticeSlab.ALREADY, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT, "", ZonePresence.NO_ANSWER]:
		reply[0] = text
		hub._hint.text = ""
		var got: String = await hub.slab_request(gone, GameClock.get_day_index(), 0, "A")
		var shown: bool = hub._hint.text.contains("wasn't saved")
		if got != text or shown != (text == "Too far.") or (shown and not hub._hint.text.contains(text)):
			errors.append("Toast for '%s': %s" % [text, hub._hint.text])
	var open := _page_with(hub)
	hub._hint.text = ""
	reply[0] = "Too far."
	await hub.slab_request(open, 0, 0, "A")
	if hub._hint.text != "":
		errors.append("Toast while the page is open.")
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	hub.free()
	return ", ".join(errors)

func test_valid_rules_and_wording() -> String:
	var errors: Array[String] = []
	var good := {"day": 0, "easy": 3, "hard": 0, "total": 2, "smooth": 1}
	var cases: Array = [
		["good", {ME: good}, 2, true],
		["two players", {ME: good, "player_2": good}, 4, true],
		["unknown player", {"player_9": good}, 2, false],
		["nothing paid", {ME: {"day": 0, "easy": 0, "hard": 0, "total": 0, "smooth": 0}}, 0, false],
		["smooth below best", {ME: {"day": 0, "easy": 3, "hard": 0, "total": 1, "smooth": 0}}, 1, false],
		["total short of paid", {ME: {"day": 0, "easy": 2, "hard": 1, "total": 1, "smooth": 0}}, 1, false],
		["rows above total", {ME: good, "player_2": good}, 3, false],
		["bad grade", {ME: {"day": 0, "easy": 4, "hard": 0, "total": 2, "smooth": 1}}, 2, false],
	]
	for item: Array in cases:
		if Slab.valid(item[1], item[2], ["player_2"]) != item[3]:
			errors.append(item[0])
	if Slab.count(1, "route") != "1 route" or Slab.count(2, "move") != "2 moves" or Slab.count(0, "route") != "0 routes":
		errors.append("Plurals.")
	return ", ".join(errors)

func test_two_days_then_the_save_is_valid() -> String:
	var time := GameClock.elapsed_days
	var answer := _host(func(f: State, commands: Node, day: int, path: String) -> String:
		if commands.execute(ME, &"climb_slab", [day, 0, path]) != "":
			return "Day one refused."
		GameClock.elapsed_days += 1.0
		f.shuttle_trips[ME].ends_at = GameClock.elapsed_days + 0.3
		var next := GameClock.get_day_index()
		var again := Slab.pack(Slab.route(84, next, 0).shortest)
		if next != day + 1 or commands.execute(ME, &"climb_slab", [next, 0, again]) != "":
			return "Day two refused."
		var row: Dictionary = f.slab_climbs[ME]
		if f.slab_total != 2 or row.total != 2 or row.day != next or row.easy != 3:
			return "Wrong count after two days: %s" % [row]
		if f.farm_dict_problem(f.farm_to_dict()) != "" or not Slab.valid(f.slab_climbs, f.slab_total, []):
			return "Save refused after two days."
		return "")
	GameClock.elapsed_days = time
	return answer

func test_expired_trip_and_depth_refuse() -> String:
	return _host(func(f: State, commands: Node, day: int, path: String) -> String:
		f.shuttle_trips[ME].ends_at = GameClock.elapsed_days - 0.1
		var before := var_to_bytes(f.farm_to_dict())
		if commands.execute(ME, &"climb_slab", [day, 0, path]) == "" or before != var_to_bytes(f.farm_to_dict()):
			return "Paid on an expired trip."
		f.shuttle_trips[ME].ends_at = GameClock.elapsed_days + 0.3
		f.player_places[ME] = [Shuttle.PHOBOS, 1]
		before = var_to_bytes(f.farm_to_dict())
		if commands.execute(ME, &"climb_slab", [day, 0, path]) == "" or before != var_to_bytes(f.farm_to_dict()):
			return "Paid underground."
		f.player_places[ME] = [Shuttle.PHOBOS, 0]
		if commands.execute(ME, &"climb_slab", [day, 0, path]) != "":
			return "Refused with everything in order."
		return "")

func test_typing_notes_and_a_new_farm_over_the_slab() -> String:
	var errors: Array[String] = []
	var hub := (load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate() as PhobosHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	var page := _page_with(hub)
	var key := InputEventKey.new()
	key.keycode = KEY_RIGHT
	key.pressed = true
	PlaytestNotes._box.show()
	page._input(key)
	var typed := page.cursor
	PlaytestNotes._box.hide()
	PlaytestNotes._closing = false
	key.keycode = KEY_ESCAPE
	PlaytestNotes._box.show()
	page._input(key)
	PlaytestNotes._box.hide()
	PlaytestNotes._closing = false
	if page.is_queued_for_deletion() or typed != 0:
		errors.append("Typing a note moved or closed the slab.")
	key.keycode = KEY_RIGHT
	page._input(key)
	if page.cursor == typed:
		errors.append("The slab ignored keys after typing.")
	GameState.farm_loaded.emit()
	if not page.is_queued_for_deletion():
		errors.append("A loaded farm left the slab open.")
	page.free()
	hub.free()
	return ", ".join(errors)

func test_path_never_passes_the_host_limit() -> String:
	var errors: Array[String] = []
	var hub := (load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate() as PhobosHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	var page := _page_with(hub)
	var first: int = -1
	for target: int in page.route.points.size():
		if target != PracticeSlab.BELL and page.route.reason(page.state, 0, target) == "":
			first = target
			break
	# One move short of the limit: the next legal move must send the climber back.
	page.path = "A".repeat(PracticeSlab.LIMIT - 2)
	page.pick(first)
	if page.drift <= 0 or not page.note.contains("long wander"):
		errors.append("A path at the limit was kept: %d" % page.path.length())
	page.pick(PracticeSlab.BELL)
	if page.busy:
		errors.append("Sent a path while drifting.")
	page.free()
	hub.free()
	return ", ".join(errors)


func _section(title: String, farm: Node, who: String) -> Dictionary:
	for section: Dictionary in Notebook.sections(Notebook.COLONY, farm, who):
		if section.title == title:
			return section
	return {"title": title, "rows": []}
