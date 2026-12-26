extends RefCounted

signal delivered(reply: String)

const State := preload("res://scripts/autoload/GameState.gd")
const ME := GameState.HOST_PLAYER_ID

func test_entrance_without_a_key() -> String:
	var area := WalkArea.get_area(LavaCrawl.ID)
	var fresh := WalkAreaState.new(area)
	var cell := EchoHoles.CELL
	if not fresh.reachable(area.spawn_cell).has(cell) or not area.is_solid(cell + Vector2i.UP):
		return "No walk to the wall on the unopened crawl."
	var busy: Array = [area.spawn_cell, area.hatch_cell] + Meetings.CAVES.lava_goat.cells
	for target: Array in area.targets():
		busy.append(target[2])
	for thing: Dictionary in area.nodes + area.doors + area.pieces + area.caches + area.fishing_spots + area.scenery + area.ladders + area.refills:
		busy.append(thing.cell)
		busy.append(thing.get("pad", thing.cell))
	for door: Dictionary in SideRooms.doors_of(area.id, true):
		busy.append(SideRooms.end_in(door, area.id).cell)
	for other: Vector2i in busy:
		if area.cell_to_world(other).distance_to(EchoHoles.site()) <= WalkArea.REACH_M:
			return "Shares a stop with %s" % other
	return ""

func test_four_readable_drawings_for_two_hundred_days() -> String:
	for day: int in 200:
		for which: int in 3:
			var hole := EchoHoles.new(84, day, which)
			var again := EchoHoles.new(84, day, which)
			if hole.drawings != again.drawings or hole.right != again.right or hole.strip.size() != which + 2:
				return "Different days for two players."
			if hole.drawings.size() != 4 or hole.drawings[hole.right] != hole.strip:
				return "Missing drawing."
			var seen: Array[Array] = []
			for i: int in 4:
				var steps: Array[int] = []
				for ledge: Vector2i in hole.drawings[i]:
					if ledge.x <= steps.size() or ledge.x > 8 or ledge.y not in [0, 1]:
						return "Echo hidden on strip."
					steps.resize(ledge.x)
					steps[ledge.x - 1] = 1 + ledge.y
				if steps in seen:
					return "Indistinguishable drawings on day %d." % day
				seen.append(steps)
				var expected: String = ""
				for k: int in hole.strip.size():
					var a: Vector2i = hole.drawings[i][k]
					var b: Vector2i = hole.strip[k]
					if a != b:
						expected = "louder" if a.y > b.y else "softer"
						if a.x != b.x:
							expected = "sooner" if a.x < b.x else "later"
						if ["first", "second", "third", "fourth"][k] not in hole.clue(i):
							return "Wrong ledge in clue."
						break
				if (expected == "") != (i == hole.right) or (hole.clue(i) == "") != (i == hole.right) or (expected != "" and expected not in hole.clue(i)):
					return "Wrong clue."
	return ""

func test_answers_without_repeats() -> String:
	var seen: Array[String] = []
	for i: int in 15:
		var line := EchoHoles.answer(72, i)
		if line in seen or line.is_empty() or line.length() > 70 or line != EchoHoles.answer(72, i + 15):
			return "Answer out of order or too long."
		seen.append(line)
	return ""

func _host(check: Callable) -> String:
	var f := State.new()
	f.build_registry()
	f.set_world_seed(84)
	var commands: Node = FarmCommands.get_script().new()
	commands.state = f
	f.walkers_node = CoopWalkers.get_script().new()
	commands.walkers = f.walkers_node
	f.player_places[ME] = [LavaHub.ZONE, 0]
	var at := EchoHoles.site()
	f.walkers_node.in_area[ME] = {"area": LavaCrawl.ID, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}
	var time := GameClock.elapsed_days
	var answer: String = check.call(f, commands, GameClock.get_day_index())
	GameClock.elapsed_days = time
	f.walkers_node.free()
	commands.free()
	f.free()
	return answer

func test_host_place_and_proof_or_no_change() -> String:
	return _host(func(f: State, commands: Node, day: int) -> String:
		var at := EchoHoles.site()
		var right := EchoHoles.new(84, day, 0).right
		var beds: Array[String] = CoopBeds.in_bed.duplicate()
		var failed: String = ""
		for bad: String in ["place", "area", "far", "riding", "nan", "unknown", "args", "bed", "deep"]:
			var pos: Dictionary = f.walkers_node.in_area[ME]
			pos.area = IceCrawl.ID if bad == "area" else LavaCrawl.ID
			pos.pose[0] = NAN if bad == "nan" else at.x + (2.61 if bad == "far" else 0.0)
			f.player_places[ME] = [ZonePresence.FARM if bad == "place" else LavaHub.ZONE, 1 if bad == "deep" else 0]
			f.walkers_node.riding.clear()
			if bad == "riding":
				f.walkers_node.riding[ME] = "rover"
			CoopBeds.in_bed.assign(beds + ([ME] if bad == "bed" else []))
			var before := var_to_bytes(f.farm_to_dict())
			var cases: Array = [[day, 0, right]]
			if bad == "args":
				cases = [[], [day, 0, 4], [day, -1, right], [day - 1, 0, right], [day, 0, right ^ 1],
					[NAN, 0, right], [day, {}, right], [day, 0, "x".repeat(200)], [day, 0, right, 0]]
			for args: Array in cases:
				if commands.execute("player_99" if bad == "unknown" else ME, &"chart_echo", args) == "" or before != var_to_bytes(f.farm_to_dict()):
					failed = "Paid or changed the farm for " + bad
		CoopBeds.in_bed.assign(beds)
		# The same call works from the funnel, so every refusal above was for its own reason.
		f.player_places[ME] = [LavaHub.ZONE, 0]
		f.walkers_node.in_area[ME] = {"area": LavaCrawl.ID, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}
		if failed == "" and commands.execute(ME, &"chart_echo", [day, 0, right]) != "":
			failed = "Refused from the funnel."
		return failed)

func test_three_holes_a_day_and_clock_rollback() -> String:
	return _host(func(f: State, commands: Node, _day: int) -> String:
		for day: int in [0, 1, 4, 2, 3, 4, 5]:
			GameClock.elapsed_days = day - 1
			var before := f.echo_total
			var xp := f.skill_xp("spelunking")
			var due: bool = day > f.echo_charts.get(ME, {}).get("day", -1)
			for attempt: int in 5:
				var index: int = [0, 1, 2, 3, 1][attempt]
				var pick := EchoHoles.new(84, day, mini(index, 2)).right
				var saved := var_to_bytes(f.farm_to_dict())
				var answer: String = commands.execute(ME, &"chart_echo", [day, index, pick])
				if (answer == "") != (due and attempt < 3):
					return "Unexpected daily payment on %d for %d. %s" % [day, index, answer]
				if answer != "" and saved != var_to_bytes(f.farm_to_dict()):
					return "A refusal changed the save."
			var gain := f.skill_xp("spelunking") - xp
			if f.echo_total != before + (3 if due else 0) or gain != (6 if due else 0) or gain > 2 * int(Forage.KINDS.stone.xp) or f.echo_charts[ME].full * 3 != f.echo_total:
				return "Wrong pay or day count."
			var book: Dictionary = bytes_to_var(var_to_bytes(f.farm_to_dict()))
			if f.farm_from_dict(book) != "" or book.echo_charts != f.echo_charts:
				return "A farm refused its own chart."
			f.player_places[ME] = [LavaHub.ZONE, 0]
		return "")

func test_pay_below_two_stones() -> String:
	return _host(func(f: State, commands: Node, day: int) -> String:
		f.player_places[ME] = [ZonePresence.FARM, 0]
		f.walkers_node.in_area.clear()
		var stones: Array = Forage.current(f.world_seed).finds.filter(func(item: Dictionary) -> bool: return item.kind == "stone")
		if stones.size() < 2:
			return "Missing forage comparison."
		for stone: Dictionary in stones.slice(0, 2):
			f.walkers_node.stand(ME, Vector3(stone.at.x, 0, stone.at.y))
			if f.take_forage(stone.id, day, ME) != "":
				return "Could not pick up a stone."
		var seconds: float = stones[0].at.distance_to(stones[1].at) / Walker.SPEED_MPS
		print("Two wind-polished stones, %.1f s apart at walking speed." % seconds)
		var found: int = f.skill_xp("scavenging")
		# Now the three holes of the day, from the funnel.
		var at := EchoHoles.site()
		f.player_places[ME] = [LavaHub.ZONE, 0]
		f.walkers_node.in_area[ME] = {"area": LavaCrawl.ID, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}
		var before: int = f.skill_xp("spelunking")
		var gains: Array[int] = []
		for which: int in 3:
			var last: int = f.skill_xp("spelunking")
			var answer: String = commands.execute(ME, &"chart_echo", [day, which, EchoHoles.new(84, day, which).right])
			if answer != "":
				return "Could not chart hole %d. %s" % [which, answer]
			gains.append(f.skill_xp("spelunking") - last)
		var charted: int = f.skill_xp("spelunking") - before
		if seconds >= 600 or found != 8:
			return "Wrong forage comparison."
		# Three charts together pay less than the two stones found a walk apart.
		return "" if charted < found and gains == [1, 2, 3] and charted == 6 and f.echo_total == 3 else "Wrong echo pay %s against %d." % [gains, found])

func test_optional_and_bad_books() -> String:
	return _host(func(f: State, _commands: Node, day: int) -> String:
		f.echo_total = 1
		f.echo_charts[ME] = {"total": 1, "mask": 2, "day": day, "full": 0}
		var foot: Array = Notebook._sections(Notebook.COLONY, f, ME).filter(func(page: Dictionary) -> bool: return page.title == "ON FOOT")
		if foot.size() != 1 or foot[0].rows[1].text != "1 hole charted, 1 of 15 answers, 0 days with all three":
			return "Missing notebook count."
		var book := f.farm_to_dict()
		for key: String in ["day", "mask", "full", "total", "echo_total", "echo_charts"]:
			for bad: Variant in [-1, NAN, 0.1, null, "1", 1000000001, [], {"oops": 1}]:
				var damaged := book.duplicate(true)
				var where: Dictionary = damaged if key.begins_with("echo") else damaged.echo_charts[ME]
				where[key] = bad
				if f.farm_dict_problem(damaged) == "":
					return "Accepted bad " + key
		book.erase("echo_charts")
		book.erase("echo_total")
		if f.farm_from_dict(book) != "" or f.echo_total or not f.echo_charts.is_empty():
			return "An old farm kept a chart."
		return "")

func test_damaged_records_each_check() -> String:
	var errors: Array[String] = []
	var host: String = GameState.HOST_PLAYER_ID
	var row := func(day: int, mask: int, total: int, full: int) -> Dictionary:
		return {host: {"day": day, "mask": mask, "total": total, "full": full}}
	if not EchoHoles.valid(row.call(5, 7, 3, 1), 3, []) or not EchoHoles.valid(row.call(5, 2, 4, 1), 4, []) or not EchoHoles.valid({}, 0, []):
		errors.append("Refused a good record.")
	var cases: Dictionary = {
		"full without a finished day": [row.call(5, 7, 3, 0), 3],
		"fewer holes than today's mask": [row.call(5, 7, 2, 1), 2],
		"more holes than the days allow": [row.call(1, 1, 10, 0), 10],
		"more holes than the world total": [row.call(5, 7, 3, 1), 2],
		"empty mask": [row.call(5, 0, 0, 0), 0],
		"mask past three holes": [row.call(5, 8, 2, 0), 2],
		"a stranger": [{"player_9": {"day": 5, "mask": 1, "total": 1, "full": 0}}, 1]}
	for name: String in cases:
		if EchoHoles.valid(cases[name][0], cases[name][1], []):
			errors.append("Accepted " + name)
	return ", ".join(errors)

func test_remembered_chart_is_dropped() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var held := world._saved()
	var kept := EchoChartUI.last
	var previous := WalkAreaScene.area_id
	var seed: int = GameState.world_seed
	var errors: Array[String] = []
	WalkAreaScene.area_id = LavaCrawl.ID
	GameState.local_player_id = ME
	GameState.echo_charts = {}
	GameState.echo_total = 0
	EchoChartUI.forget()
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	world._tree().root.add_child(scene)
	var open := func() -> EchoChartUI.Chart:
		var page := EchoChartUI.new(scene)
		scene.get_node("UI").add_child(page)
		var chart := page.chart
		page.free()
		return chart
	var first: EchoChartUI.Chart = open.call()
	if open.call() != first:
		errors.append("Did not remember the chart.")
	GameState.farm_loaded.emit()
	if open.call() == first:
		errors.append("Kept the chart through a loaded farm.")
	first = open.call()
	GameState.world_seed = seed + 1
	if open.call() == first:
		errors.append("Kept the chart in another world.")
	GameState.world_seed = seed
	first = open.call()
	GameState.local_player_id = "player_2"
	if open.call() == first:
		errors.append("Kept the chart for another player.")
	GameState.local_player_id = ME
	scene.free()
	EchoChartUI.last = kept
	WalkAreaScene.area_id = previous
	GameState.world_seed = seed
	world._put_back(held)
	return " ".join(errors)

func test_names_board_follows_the_room() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var held := world._saved()
	var previous := WalkAreaScene.area_id
	var players := CoopSession.players.duplicate()
	var loadouts := GameState.player_loadouts.duplicate(true)
	var errors: Array[String] = []
	WalkAreaScene.area_id = LavaCrawl.ID
	GameState.local_player_id = ME
	CoopSession.players.assign([ME])
	GameState.player_loadouts = {ME: {"name": "Sam"}, "player_2": {"name": "Sam"}}
	GameState.echo_total = 40
	GameState.echo_charts = {ME: {"total": 9}, "player_2": {"total": 8}}
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	world._tree().root.add_child(scene)
	var wall := scene._root.get_node("EchoWall") as EchoWall
	if wall.names.text != "MOST CHARTED\nSam\nSam (2)":
		errors.append("Wrong board to begin with: " + wall.names.text.replace("\n", "/"))
	CoopSession.players.append("player_2")
	CoopSession.player_joined.emit("player_2")
	if wall.names.text != "MOST CHARTED\nSam (1)\nSam (2)":
		errors.append("Board missed a join: " + wall.names.text.replace("\n", "/"))
	CoopSession.players.erase("player_2")
	CoopSession.player_left.emit("player_2")
	if wall.names.text != "MOST CHARTED\nSam\nSam (2)":
		errors.append("Board kept a tag after a leave: " + wall.names.text.replace("\n", "/"))
	GameState.player_loadouts["player_2"] = {"name": "Max"}
	GameState.loadouts_changed.emit()
	if wall.names.text != "MOST CHARTED\nSam\nMax":
		errors.append("Board missed a rename: " + wall.names.text.replace("\n", "/"))
	# Equal totals keep one order, whatever order the rows came in.
	GameState.echo_charts = {"player_10": {"total": 3}, "player_2": {"total": 3}, ME: {"total": 3}}
	GameState.player_loadouts = {}
	GameState.echo_changed.emit()
	var tied: String = wall.names.text
	GameState.echo_charts = {ME: {"total": 3}, "player_2": {"total": 3}, "player_10": {"total": 3}}
	GameState.echo_changed.emit()
	if tied != wall.names.text or tied != "MOST CHARTED\n%s\n%s\n%s" % [CoopUI.player_name(ME), CoopUI.player_name("player_2"), CoopUI.player_name("player_10")]:
		errors.append("Tied players change places: " + tied.replace("\n", "/"))
	scene.free()
	CoopSession.players.assign(players)
	GameState.player_loadouts = loadouts
	WalkAreaScene.area_id = previous
	world._put_back(held)
	return " ".join(errors)

func test_chalk_and_camera() -> String:
	var previous := WalkAreaScene.area_id
	var world := preload("res://tests/test_claim_world.gd").new()
	var held := world._saved()
	WalkAreaScene.area_id = LavaCrawl.ID
	GameState.local_player_id = ME
	FarmCommands.guest = false
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	world._tree().root.add_child(scene)
	var errors: Array[String] = []
	var wall := scene._root.get_node("EchoWall") as EchoWall
	GameState.echo_charts = {ME: {"total": 21}, "player_2": {"total": 4}, "player_3": {"total": 1}, "player_4": {"total": 5}}
	var last: int = 0
	for n: int in [1, 5, 12, 24, 40]:
		for total: int in [n - 1, n]:
			GameState.echo_total = total
			GameState.echo_changed.emit()
			var triangles: int = wall.mesh.get_faces().size() / 3
			if triangles + 4 * (10 + wall.names.text.length()) > 3500 or wall.mesh.get_surface_count() > 2 or wall.names.visible != (total == 40):
				errors.append("Wall over budget or names too soon.")
			if (total == n and triangles <= last) or (total != n and n > 1 and triangles != last):
				errors.append("Wrong chalk at %d." % total)
			last = triangles
	print("Echo wall %d triangles, %d surfaces before signs." % [last, wall.mesh.get_surface_count()])
	if wall.names.text != "MOST CHARTED\n%s\n%s\n%s" % [CoopUI.player_name(ME), CoopUI.player_name("player_4"), CoopUI.player_name("player_2")]:
		errors.append("Wrong names.")
	scene.walker.position = EchoHoles.site()
	scene.camera.follow_smoothing = 0
	scene.camera._process(0)
	await scene.get_tree().physics_frame
	var click: Clickable = scene._interactions.shout[1]
	var point := scene.camera.unproject_position(click.global_position)
	var start := scene.camera.project_ray_origin(point)
	var ray := PhysicsRayQueryParameters3D.create(start, start + scene.camera.project_ray_normal(point) * 80, 9)
	ray.collide_with_areas = true
	if scene.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != click or "Shout into the hole" not in scene.nearest_target().get("hint", ""):
		errors.append("Missed the funnel.")
	scene.free()
	WalkAreaScene.area_id = previous
	world._put_back(held)
	return " ".join(errors)

func test_silent_shout_and_pending_chart() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var held := world._saved()
	var remote := FarmCommands.remote
	var previous := WalkAreaScene.area_id
	var volume := GameSettings.sound_volume()
	var reduced := GameSettings.reduced_effects()
	var places := GameState.player_places.duplicate(true)
	var errors: Array[String] = []
	GameSettings.set_sound_volume(0)
	GameSettings.set_reduced_effects(true)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 5.99)
	var time := GameClock.elapsed_days
	WalkAreaScene.area_id = LavaCrawl.ID
	GameState.local_player_id = ME
	GameState.echo_charts = {}
	GameState.echo_total = 0
	FarmCommands.guest = false
	EchoChartUI.forget()
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	world._tree().root.add_child(scene)
	var lost: Array = ["Too far.", ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]
	var sent: Array[Array] = []
	FarmCommands.remote = func(_action: StringName, args: Array) -> Variant:
		sent.append(args)
		return lost.pop_front()
	for stop: String in ["away", "retry", "fall", "leave", "menu", "rescue", "pending", "day"]:
		GameState.player_places[ME] = [LavaHub.ZONE, 0]
		scene.walker.position = EchoHoles.site()
		CoopWalkers.area_moved(LavaCrawl.ID, EchoHoles.site(), 0.0, 0.0)
		Input.action_press(&"ui_right")
		scene.use_nearest()
		var page := scene.get_node("UI/EchoChart") as EchoChartUI
		Input.action_release(&"ui_right")
		var chart := page.chart
		var menu := Control.new()
		match stop:
			"away":
				var stick := InputEventJoypadMotion.new()
				stick.axis = JOY_AXIS_LEFT_X
				for value: float in [0.9, 0, -0.9, -0.9]:
					stick.axis_value = value
					page._input(stick)
				if page.cursor != 3 or not CoopSession.lost.is_connected(page.queue_free):
					errors.append("A held stick moved twice.")
				var root := scene.get_tree().root
				var scale := root.content_scale_factor
				var canvas := page.size
				root.content_scale_factor = GameSettings.TEXT_SIZES.back()
				await scene.get_tree().process_frame
				if page.size.x < 960 or page.size.y < 690:
					errors.append("Text clipped.")
				# A smaller canvas at the largest text still has to hold the whole panel.
				page.size = Vector2(1280, 720) / GameSettings.TEXT_SIZES.back()
				if page._zoom() < 0.7 or page.HALF.x * 2 * page._zoom() > page.size.x or page.HALF.y * 2 * page._zoom() > page.size.y:
					errors.append("Text clipped on a small canvas.")
				page.size = canvas
				root.content_scale_factor = scale
				var click := InputEventMouseButton.new()
				click.position = page.size / 2 + (page._box(4).get_center() - page.HALF) * page._zoom()
				click.pressed = true
				click.button_index = MOUSE_BUTTON_LEFT
				page._input(click)
				for i: int in 8:
					page._process(page.STEP)
					var n: int = chart.hole.strip.filter(func(p: Vector2i) -> bool: return p.x <= i + 1).size()
					if page.landed != n or (n > 0 and page.voice.volume_db != (-12 if chart.hole.strip[n - 1].y else -22)):
						errors.append("Wrong ring time or volume.")
				page._process(1)
				FarmCommands.guest = true
				page.pick(chart.hole.right ^ 1)
				if page.crossed.size() != 1 or not sent.is_empty() or GameState.echo_total:
					errors.append("Wrong pick cost something.")
				page.pick(chart.hole.right)
				if "wasn't saved" not in chart.note or chart.retry:
					errors.append("Missing refusal.")
				page.pick(chart.hole.right)
				scene.walker.position.x += 1
			"retry":
				page.pick(4)
				page.pick(4)
				if not chart.retry or sent.size() != 4 or sent.count(sent[0]) != 4:
					errors.append("Discarded the finished chart.")
				FarmCommands.guest = false
				var xp := GameState.skill_xp("spelunking")
				GameState.chart_echo(chart.day, 0, chart.hole.right)
				page._input(world._press(KEY_ENTER))
				if not chart.saved or chart.retry or GameState.skill_xp("spelunking") != xp + 1:
					errors.append("Lost answer paid twice or looked like failure.")
				page.pick(4)
				scene._leaving = true
			"fall": scene.walker.position = scene.area.cell_to_world(scene.area.spawn_cell)
			"leave": CoopWalkers.leave_area(ME)
			"menu":
				scene.add_child(menu)
				menu.add_to_group(QuestsUI.MODAL_GROUP)
			"rescue": GameState.player_places[ME] = [ZonePresence.FARM, 0]
			"pending", "day":
				if stop == "pending":
					FarmCommands.guest = true
					FarmCommands.remote = func(_action: StringName, _args: Array) -> String: return await delivered
					page.pick(4)
					for step: int in 5:
						page._process(1)
					page.pick(chart.hole.right)
					if not chart.busy:
						errors.append("No chart in flight.")
				GameClock.elapsed_days = ceilf(time)
		page._process(0)
		if not page.is_queued_for_deletion() or (stop == "pending" and "may have saved" not in scene._hint.text):
			errors.append("Missed " + stop)
		page.free()
		if stop == "pending":
			delivered.emit("New day.")
			FarmCommands.guest = false
			if chart.busy or "wasn't saved" not in chart.note:
				errors.append("Closing discarded the reply.")
		menu.free()
		scene._leaving = false
		GameClock.elapsed_days = time
	scene.free()
	FarmCommands.remote = remote
	EchoChartUI.forget()
	GameSettings.set_sound_volume(volume)
	GameSettings.set_reduced_effects(reduced)
	WalkAreaScene.area_id = previous
	world._put_back(held)
	GameState.player_places = places
	return " ".join(errors)
