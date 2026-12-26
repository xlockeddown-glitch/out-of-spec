extends RefCounted

const W = preload("res://scripts/systems/false_weight.gd")
const Belt = preload("res://tests/test_belt_calibration.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SOLVE: StringName = &"solve_false_weight"

func test_plans_truth_marks_and_grades() -> String:
	for kind: int in 2:
		for secret: int in range(-9 + kind, 1 + 8 * kind):
			if secret == 0:
				continue
			var plan: String = W.plan(secret, kind)
			var game := W.new(kind, secret)
			if not game.proves(absi(secret), plan) or game.grade() != "neat":
				return "Plan failed for %d in set %d" % [secret, kind]
			for extra: int in 4:
				var padded: String = plan.left(3).repeat(2 + kind + extra - plan.length()/3) + plan
				game = W.new(kind, secret)
				if not game.proves(absi(secret), padded) or game.grade() != ["neat", "sound", "sound", "found"][extra]:
					return "Grade edge %d" % extra
			game = W.new(kind, secret)
			var live: Array[int] = game.possible.duplicate()
			for index: int in range(1, 9 - kind):
				var left: int = 1 << (index-1)
				var right: int = left * 2
				var real: int = _difference(secret, index)
				if W.tip(secret, left, right) != real or not game.weigh(left, right):
					return "Bad tip"
				for candidate: int in live.duplicate():
					if _difference(candidate, index) != real:
						live.erase(candidate)
				for i: int in game.marks.size():
					if game.marks[i] != int(-i-1 in live) + 2 * int(i+1 in live):
						return "Bad mark at %d after %d" % [i, index]
			game = W.new(kind, secret)
			for i: int in 200:
				game.weigh(1, 2)
			if not game.proves(absi(secret), plan) or not W.new(kind, secret).proves(absi(secret), game.proof) or game.grade() != "found":
				return "Wasted weighings blocked a finish."
	return ""

func _difference(secret: int, index: int) -> int:
	var masses: Array[int] = [10,10,10,10,10,10,10,10,10]
	masses[absi(secret)-1] += signi(secret)
	return masses[index-1] - masses[index]

func test_day_and_twelve_lines() -> String:
	for kind: int in 2:
		for day: int in 40:
			if W.answer(23, day, kind) == W.answer(23, day+1, kind):
				return "Same set tomorrow."
	var seen: Array[String] = []
	for i: int in 12:
		var line: String = W.story(23, i)
		if line in seen or line.length() > 90 or line != W.story(23, i+12):
			return line
		seen.append(line)
	return ""

func _args(farm: Node, kind: int = 0) -> Array:
	var day: int = GameClock.get_day_index()
	var answer: int = W.answer(farm.world_seed, day, kind)
	return [day, kind, absi(answer), W.plan(answer, kind)]

func _at(farm: Node, distance: float) -> void:
	var at: Vector3 = W.TABLE + Vector3.RIGHT * distance
	farm.walkers_node.on_moon[HOST] = {"moon": Shuttle.BELT, "pose": [at.x,at.y,at.z,0.0,0.0]}

func _run(check: Callable) -> String:
	var fixture := Belt.new()
	return fixture._with_farm(func(farm: Node, commands: Node) -> String:
		fixture._arrive(farm, HOST)
		farm.walkers_node = CoopWalkers.get_script().new()
		_at(farm, W.REACH - 0.01)
		var result: Variant = check.call(farm, commands)
		farm.walkers_node.free()
		return result if result is String else "Test stopped.")

func test_host_proves_named_weight() -> String:
	return _run(func(farm: Node, commands: Node) -> String:
		var args: Array = _args(farm)
		var before: Dictionary = farm.farm_to_dict()
		var wrong: Array = args.duplicate()
		wrong[2] = args[2] % 9 + 1
		for bad: Array in [wrong, [7,0,args[2],args[3].left(3)], [7,2,1,""], [7,0,NAN,""], [7,0,1,{}], [], [6,0,args[2],args[3]]]:
			if commands.execute(HOST, SOLVE, bad) == "" or farm.farm_to_dict() != before:
				return "Accepted %s" % [bad]
		for text: String in [W.encode(0,0),W.encode(1,1),W.encode(1,6),"!#?","a",W.encode(1,2).repeat(19)]:
			if commands.execute(HOST, SOLVE, [7,0,args[2],text + args[3]]) == "" or farm.farm_to_dict() != before:
				return "Bad pans passed."
		_at(farm, W.REACH + 0.01)
		if commands.execute(HOST, SOLVE, args) == "" or farm.farm_to_dict() != before:
			return "Too far."
		return "")

func test_two_sets_per_day() -> String:
	return _run(func(farm: Node, commands: Node) -> String:
		for kind: int in 2:
			if commands.execute(HOST, SOLVE, _args(farm, kind)) != "":
				return "Could not solve set %d" % kind
		var paid: Dictionary = farm.farm_to_dict()
		var xp: int = farm.skill_xp("metrology_theory", HOST)
		if xp != 6 or xp > Forage.KINDS.pebble.xp or farm.false_weights.total != 2:
			return "A day should pay one striped pebble."
		var pebble: Dictionary = ZoneDepth.find_in(Forage.current(farm.world_seed), "pebble_0")
		if pebble.is_empty() or Vector2(pebble.at).length() > Walker.SPEED_MPS * 600 or xp > DataManager.get_record(&"skills","forage_pebble","xp_sources").xp:
			return "More than a reachable forage pick in ten minutes."
		if commands.execute(HOST, SOLVE, _args(farm)) != W.SAVED or paid != farm.farm_to_dict():
			return "Third set paid or lost its receipt."
		GameClock.elapsed_days -= 1
		if commands.execute(HOST, SOLVE, _args(farm)) == "" or not W.valid(farm.false_weights):
			return "Rewind reopened a day."
		GameClock.elapsed_days += 2
		return commands.execute(HOST, SOLVE, _args(farm)))

func test_host_refuses_bed_ride_depth_and_ended_trip() -> String:
	return _run(func(farm: Node, commands: Node) -> String:
		var before: Dictionary = farm.false_weights.duplicate(true)
		var trip: Dictionary = farm.shuttle_trips[HOST]
		var beds: Array[String] = CoopBeds.in_bed.duplicate()
		for case: String in ["bed", "ride", "depth", "trip"]:
			match case:
				"bed": CoopBeds.in_bed.append(HOST)
				"ride": farm.walkers_node.riding[HOST] = GameState.ROVER
				"depth": farm._set_place(HOST, Shuttle.BELT, 1)
				"trip": farm.shuttle_trips.erase(HOST)
			var answer: String = commands.execute(HOST, SOLVE, _args(farm))
			CoopBeds.in_bed.assign(beds)
			farm.walkers_node.riding.erase(HOST)
			farm._set_place(HOST, Shuttle.BELT, 0)
			farm.shuttle_trips[HOST] = trip
			if answer == "" or farm.false_weights != before:
				return "Solved during: %s" % case
		return commands.execute(HOST, SOLVE, _args(farm)))

func test_a_week_of_mixed_grades() -> String:
	return _run(func(farm: Node, commands: Node) -> String:
		farm.shuttle_trips[HOST].ends_at += 10
		var neat: int = 0
		for day: int in 7:
			for kind: int in 2:
				var args: Array = _args(farm, kind)
				var extra: int = (day + kind) % 4
				args[3] = args[3].left(3).repeat(2 + kind + extra - args[3].length()/3) + args[3]
				neat += int(extra == 0)
				var answer: String = commands.execute(HOST, SOLVE, args)
				if answer != "":
					return "Day %d: %s" % [day, answer]
				var words: String = _section("BELT OUTPOST", farm, HOST).rows.back().text
				if words.begins_with("1 set put right") != (day + kind == 0) or words.contains(" sets ") != (day + kind > 0):
					return words
			var problem: String = farm.farm_dict_problem(farm.farm_to_dict())
			if problem != "":
				return "Day %d: %s" % [day, problem]
			GameClock.elapsed_days += 1
		var row: Dictionary = W.row(farm.false_weights, HOST)
		return "" if farm.false_weights.total == 14 and row.count == 14 and row.neat == neat else "Got %s" % row)

func test_save_keeps_shared_count() -> String:
	return _run(func(farm: Node, commands: Node) -> String:
		if commands.execute(HOST, SOLVE, _args(farm)) != "":
			return "No solve."
		var saved: Dictionary = farm.farm_to_dict()
		if not saved.has("false_weights") or saved.false_weights.get("total") != 1:
			return "Missing shared count."
		var issue: String = farm.farm_dict_problem(saved)
		if issue != "":
			return issue
		farm.false_weights = {}
		farm.put_farm(saved)
		if farm.false_weights != saved.false_weights:
			return "Lost a solve."
		for key: String in ["day","count","neat","today"]:
			for value: Variant in [null, false, -1, 1000000001, {}, NAN, ["0neat","0neat"], ["1found","0sound","1neat"]]:
				var corrupt: Dictionary = saved.false_weights.duplicate(true)
				corrupt.rows[HOST][key] = value
				if W.valid(corrupt):
					return "Invalid %s passed" % key
		var row: Dictionary = {"day": 6, "count": 1, "neat": 1, "today": ["0neat"]}
		var crowd: Dictionary = {}
		for i: int in GameState.MAX_KNOWN_GUESTS + 1:
			crowd["player_%d" % (i+1)] = row
		if not W.valid({"total": 65, "rows": crowd}) or W.valid({"total": 64, "rows": crowd}):
			return "A full farm's rows must add up to no more than the total."
		crowd["player_66"] = row
		if W.valid({"total": 66, "rows": crowd}):
			return "66 rows passed."
		for change: Dictionary in [{"count": 6}, {"neat": 2}, {"day": 0, "count": 3}]:
			if W.valid({"total": 5, "rows": {HOST: row.merged(change, true)}}):
				return "Bad counts passed: %s" % change
		for id: Variant in ["player_0", "player_01", "player_-1", "player_x", "player_", "guest_1", "", 1, "player_" + "9".repeat(18)]:
			if W.valid({"total": 5, "rows": {id: row}}):
				return "Bad player passed: %s" % id
		var player: String = "player_2"
		farm.guest_ids["guest"] = player
		farm.false_weights = W.record(farm.false_weights, player, 0, 1, "sound")
		farm._forget_a_guest([HOST] as Array[String])
		if farm.false_weights.total != 2 or farm.false_weights.rows.has(player) or not W.valid(farm.false_weights):
			return "Forgetting a guest changed the stand."
		saved.erase("false_weights")
		farm.put_farm(saved)
		if not farm.false_weights.is_empty():
			return "Old save inherited progress."
		for bad: Variant in [0, null, NAN, "a", [], {"total": 1}, {"total": 1000000001, "rows": {}}, {"total": 1, "rows": {HOST: false}}]:
			saved.false_weights = bad
			if farm.farm_dict_problem(saved) == "":
				return "Bad save passed."
		return "")

func test_round_table_stand_and_clearance() -> String:
	var tree: SceneTree = Engine.get_main_loop()
	var moon := MoonHub.new()
	tree.root.add_child(moon)
	var bad: Array[String] = []
	if moon.table_click != null or moon._near_table() or moon.has_node("WeightTable"):
		bad.append("Table on moon.")
	moon.free()
	var hub := BeltHub.new()
	tree.root.add_child(hub)
	var table: WeightTable = hub.get_node("WeightTable")
	var held: Dictionary = GameState.false_weights
	var old: Dictionary = GameState.player_loadouts.duplicate(true)
	var rows: Dictionary = {}
	for who: String in ["player_1","player_2","player_3"]:
		GameState.player_loadouts[who] = {"name":"WWWWWWWWWWWWWWWW"}
		rows[who] = {"count": 12}
	var previous: int = 0
	for total: int in [0,1,4,5,11,12,23,24,39,40]:
		GameState.false_weights = {"total": total, "rows": rows}
		table.refresh()
		var triangles: int = MoonKit.triangles(table.mesh)
		if triangles > 3700 or table.mesh.get_surface_count() != 1 or (triangles > previous) != (total in WeightTable.STEPS or total == 0):
			bad.append("Stand at %d has %d triangles." % [total, triangles])
		if total == 40:
			print("Full brass display: %d mesh triangles, %d surface, plus %d text characters." % [triangles, table.mesh.get_surface_count(), table.board.text.length()+table.leaders.text.length()])
		previous = triangles
		if table.leaders.visible != (total == 40):
			bad.append("Sign at %d" % total)
	hub.walker.position = W.TABLE + Vector3.RIGHT*(W.REACH-0.01)
	hub.camera.follow_smoothing = 0
	hub.camera._process(0)
	hub._process(0)
	if not hub.table_click.enabled or not hub._can_prompt(hub.table_click) or not hub._pad_pointer.is_pickable(hub.table_click):
		bad.append("Unreachable.")
	var cam: Camera3D = hub.camera
	if table.leaders.text.split("\n").size() != 3 or table.leaders.pixel_size*60*cam.get_viewport().get_visible_rect().size.y/cam.size < 12:
		bad.append("Small names.")
	hub.walker.position.x += 0.02
	if hub._near_table():
		bad.append("Far prompt.")
	for at: Vector3 in BeltHub.BELT_SPOTS.values() + [BeltHub.DOCK_ARRIVE_AT,Camp.position(Shuttle.BELT)]:
		var reach: float = Camp.MOON_REACH_M if at == Camp.position(Shuttle.BELT) else PhobosHub.REACH_M
		if at.distance_to(W.TABLE) <= W.REACH + reach or cam.unproject_position(at).distance_to(cam.unproject_position(W.TABLE)) < 160:
			bad.append("Prompt conflict at %s" % at)
	for world: int in [0,2,4]:
		var pits: Array[Vector3] = MoonPlans.craters(Shuttle.BELT, world)
		for step: int in range(-6,2):
			var at: Vector3 = table.to_global(Vector3(step,0,0))
			for pit: Vector3 in pits:
				if at.distance_to(Vector3(pit.x,0,pit.y)) < pit.z + MoonPlans.RIM_REACH_M + 1.3:
					bad.append("Crater")
			for rock: Dictionary in BeltHub.deck_rocks(pits):
				if at.distance_to(rock.at) < rock.wide*0.6+1.3:
					bad.append("Rock")
			for item: Array in BeltHub.DRESS_PROPS:
				if at.distance_to(Vector3(item[1],0,item[2])) < 2.5:
					bad.append("Dressing")
	for i: int in 4:
		GameState.player_loadouts["player_%d" % (i+1)] = {"name": ["Ann","Bo","Cy","Di"][i]}
	rows = {"player_1": {"count": 5}, "player_2": {"count": 19}, "player_3": {"count": 2}, "player_4": {"count": 7}}
	for expected: String in ["Bo\nDi\nAnn", "Di\nAnn\nCy"]:
		GameState.false_weights = {"total": 40, "rows": rows}
		table.refresh()
		if table.leaders.text != expected:
			bad.append("Leaders: %s" % table.leaders.text.replace("\n", " "))
		rows.erase("player_2")
	GameState.false_weights = {"total": 40, "rows": {}}
	table.refresh()
	if table.leaders.visible:
		bad.append("Empty leader board.")
	GameState.false_weights = held
	GameState.player_loadouts = old
	hub.free()
	return ", ".join(bad)

func test_controls_rollover_and_retry() -> String:
	var tree: SceneTree = Engine.get_main_loop()
	var hub := BeltHub.new()
	tree.root.add_child(hub)
	var day: float = GameClock.elapsed_days
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var places: Dictionary = GameState.player_places.duplicate(true)
	var who: String = GameState.local_player_id
	GameState.player_places[who] = [Shuttle.BELT,0]
	GameState.shuttle_trips[who] = {"moon": Shuttle.BELT, "ends_at": day+2}
	hub.walker.position = W.TABLE + Vector3.RIGHT*2
	var errors: Array[String] = []
	hub._process(0)
	var stick := InputEventJoypadMotion.new()
	stick.axis_value = 0.9
	hub._pad_pointer.stick_direction(stick)
	hub.table_click.activate()
	var ui: FalseWeightUI = hub.get_node("UI/FalseWeight")
	ui._input(stick)
	if ui.cursor != 0:
		errors.append("Held stick.")
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	ui._input(key)
	stick.axis_value = 0
	ui._input(stick)
	stick.axis_value = 0.9
	ui._input(stick)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	pad.pressed = true
	ui._input(pad)
	var scale: float = tree.root.content_scale_factor
	tree.root.content_scale_factor = GameSettings.TEXT_SIZES.back()
	await tree.process_frame
	await tree.process_frame
	if ui.origin().x < 0 or ui.origin().y < 0:
		errors.append("Text outside window.")
	tree.root.content_scale_factor = scale
	if ui.left != 1 or ui.right != 2:
		errors.append("Keys or pad.")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = ui.origin() + ui.slot(9).get_center()
	ui._input(click)
	if ui.history.size() != 1 or ui.left + ui.right != 0 or ui.cursor != 0:
		errors.append("Mouse or focus.")
	ui.free()
	hub._open_table()
	ui = hub.get_node("UI/FalseWeight")
	if ui.game.proof != "" or ui.CARD.x > GameSettings.drawn_size().x/1.25 or ui.CARD.y > GameSettings.drawn_size().y/1.25:
		errors.append("Draft or fit.")
	var game: FalseWeight = ui.game
	game.proves(absi(game.hidden),W.plan(game.hidden,0))
	ui.reply("Too far.")
	if ui.saved or not ui.message.contains("wasn't saved"):
		errors.append("Refusal.")
	for lost: String in [FarmCommands.WAITING_TEXT, FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER]:
		ui.retry = false
		ui.reply(lost)
		if not ui.retry or ui.saved or ui.message.contains("wasn't saved"):
			errors.append("Read no answer as a refusal.")
	ui.retry = false
	# A note typed over the table keeps its own keys; the hub behind gets no other key.
	var typed := InputEventKey.new()
	typed.keycode = KEY_RIGHT
	typed.physical_keycode = KEY_RIGHT
	typed.pressed = true
	var at: int = ui.cursor
	PlaytestNotes._closing = true
	ui._input(typed)
	PlaytestNotes._closing = false
	if ui.cursor != at:
		errors.append("Typing a note moved the choice.")
	typed.keycode = KEY_Z
	typed.physical_keycode = KEY_Z
	typed.pressed = false
	tree.root.push_input(typed)
	typed.pressed = true
	typed.keycode = KEY_F11
	typed.physical_keycode = KEY_F11
	ui._input(typed)
	if tree.root.is_input_handled():
		errors.append("The table kept the note key.")
	typed.keycode = KEY_Z
	typed.physical_keycode = KEY_Z
	ui._input(typed)
	if not tree.root.is_input_handled():
		errors.append("A key went through the table.")
	# The host saved the first press, but its reply and patch have not arrived.
	var remote: Callable = FarmCommands.remote
	var host: Node = GameState.get_script().new()
	host.build_registry()
	host.set_world_seed(GameState.world_seed)
	host.walkers_node = CoopWalkers.get_script().new()
	Belt.new()._arrive(host, who)
	_at(host,2)
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		FarmCommands.guest = false
		var result: String = host.callv(action,args + [who])
		FarmCommands.guest = true
		return null if result == "" else result
	ui.cursor = 10
	ui.press()
	if ui.saved or ui.game != game or not ui.retry:
		errors.append("Lost proof.")
	ui.press()
	if not ui.saved or host.false_weights.get("total") != 1 or host.skill_xp("metrology_theory",who) != 3:
		errors.append("Retry.")
	FarmCommands.remote = remote
	FarmCommands.guest = false
	host.walkers_node.free()
	host.free()
	for leave: String in ["walk","recovery","menu","trip"]:
		var blocker := Control.new()
		match leave:
			"walk": hub.walker.position.x += 4
			"recovery": GameState.shuttle_trips[who].ends_at -= 0.1
			"menu":
				tree.root.add_child(blocker)
				blocker.add_to_group(QuestsUI.MODAL_GROUP)
			"trip": GameState.shuttle_trips.erase(who)
		ui._process(0)
		if not ui.is_queued_for_deletion():
			errors.append(leave)
		ui.free()
		blocker.free()
		GameState.shuttle_trips[who] = {"moon": Shuttle.BELT, "ends_at": day+2}
		hub.walker.position = W.TABLE + Vector3.RIGHT*2
		hub._open_table()
		ui = hub.get_node("UI/FalseWeight")
	GameClock.elapsed_days = floorf(day)+1
	ui._process(0)
	if not ui.is_queued_for_deletion():
		errors.append("06:00")
	hub.free()
	GameState.shuttle_trips = trips
	GameState.player_places = places
	GameClock.elapsed_days = day
	return ", ".join(errors)

# A belt hub with its player beside the table. The check may await.
func _beside_table(check: Callable) -> String:
	var hub := BeltHub.new()
	Engine.get_main_loop().root.add_child(hub)
	var day: float = GameClock.elapsed_days
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var places: Dictionary = GameState.player_places.duplicate(true)
	var remote: Callable = FarmCommands.remote
	var who: String = GameState.local_player_id
	GameState.player_places[who] = [Shuttle.BELT,0]
	GameState.shuttle_trips[who] = {"moon": Shuttle.BELT, "ends_at": day+2}
	hub.walker.position = W.TABLE + Vector3.RIGHT*2
	var result: Variant = check.call(hub)
	FarmCommands.guest = false
	FarmCommands.remote = remote
	hub.free()
	GameState.shuttle_trips = trips
	GameState.player_places = places
	GameClock.elapsed_days = day
	return result if result is String else "Test stopped."

func _sit(hub: BeltHub) -> FalseWeightUI:
	hub._open_table()
	var ui: FalseWeightUI = hub.get_node("UI/FalseWeight")
	ui.game.proves(absi(ui.game.hidden), W.plan(ui.game.hidden,0))
	return ui

func test_already_saved_is_never_a_failure() -> String:
	return _beside_table(func(hub: BeltHub) -> String:
		for leave: String in ["start again", "other set and back", "reopen"]:
			var ui: FalseWeightUI = _sit(hub)
			ui.reply(FarmCommands.MAYBE_DONE_TEXT)
			match leave:
				"start again": ui._start(0)
				"other set and back":
					ui._start(1)
					ui._start(0)
				"reopen":
					ui.free()
					ui = _sit(hub)
			ui.reply(W.SAVED)
			if not ui.saved or ui.message.contains("wasn't"):
				return "%s: %s" % [leave, ui.message]
			ui.free()
		return "")

func test_refusal_after_a_lost_reply_keeps_the_set() -> String:
	return _beside_table(func(hub: BeltHub) -> String:
		var ui: FalseWeightUI = _sit(hub)
		var game: FalseWeight = ui.game
		var proof: String = game.proof
		ui.reply("Too far.")
		if ui.retry or ui.message != "This try wasn't saved. Too far.":
			return "First refusal: " + ui.message
		for lost: String in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
			ui.retry = false
			ui.reply(lost)
			for refused: String in ["Not connected to the host.", "Too far."]:
				ui.reply(refused)
				if not ui.retry or ui.saved or ui.game != game or game.proof != proof or ui.message != "It may have been saved. " + refused:
					return "After no reply: " + ui.message
		# A fresh start forgets the lost send, so the refusal may only speak of this try.
		ui._start(ui.game.kind)
		ui.reply("Too far.")
		if ui.message != "This try wasn't saved. Too far.":
			return "After Start again: " + ui.message
		ui.reply("")
		return "" if ui.saved else "The resend didn't count.")

func test_tab_mouse_halves_and_pages() -> String:
	return _beside_table(func(hub: BeltHub) -> String:
		hub._open_table()
		var ui: FalseWeightUI = hub.get_node("UI/FalseWeight")
		var tab := InputEventKey.new()
		tab.keycode = KEY_TAB
		tab.pressed = true
		ui._input(tab)
		if ui.cursor != 1:
			return "Tab."
		tab.shift_pressed = true
		ui._input(tab)
		ui._input(tab)
		if ui.cursor != 14:
			return "Shift+Tab went to %d." % ui.cursor
		var click := InputEventMouseButton.new()
		click.pressed = true
		for half: Array in [[-30, MOUSE_BUTTON_LEFT, 1, 0], [30, MOUSE_BUTTON_LEFT, 0, 1], [-30, MOUSE_BUTTON_RIGHT, 0, 1]]:
			click.button_index = half[1]
			click.position = ui.origin() + ui.slot(0).get_center() + Vector2(half[0],0)
			ui._input(click)
			if ui.left != half[2] or ui.right != half[3]:
				return "Click %s" % [half]
			ui._input(click)
			if ui.left | ui.right:
				return "The weight stayed on the pan."
		# Two true weights balance for ever.
		var pair: Array = range(9).filter(func(i: int) -> bool: return i != absi(ui.game.hidden) - 1)
		for i: int in 9:
			ui.cursor = pair[0]
			ui.press()
			ui.cursor = pair[1]
			ui.press(true)
			ui.cursor = 9
			ui.press()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = ui.origin() + ui.slot(13).get_center()
		for page: int in [1, 0]:
			ui._input(click)
			if ui.history.size() != 9 or ui.page != page:
				return "Page %d of %d results." % [ui.page, ui.history.size()]
		return "")

func test_day_or_trip_ends_before_the_reply() -> String:
	return _beside_table(func(hub: BeltHub) -> String:
		hub.add_user_signal("host_answered")
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
			return await Signal(hub, "host_answered")
		var who: String = GameState.local_player_id
		for ending: String in ["day", "trip"]:
			var ui: FalseWeightUI = _sit(hub)
			FarmCommands.guest = true
			ui.cursor = 10
			ui.press()
			ui.press()
			if not ui.sending or not FarmCommands._waiting:
				return "Nothing was sent."
			var trip: Dictionary = GameState.shuttle_trips[who]
			if ending == "day":
				GameClock.elapsed_days += 1
			else:
				GameState.shuttle_trips.erase(who)
			ui._process(0)
			var words: String = ui.message
			var closed: bool = ui.is_queued_for_deletion()
			# The day's reply finds the table closing, the trip's finds it gone.
			if ending == "trip":
				ui.free()
			hub.emit_signal("host_answered", "Too far.")
			FarmCommands.guest = false
			GameState.shuttle_trips[who] = trip
			if not closed or FarmCommands._waiting:
				return "Still waiting: " + ending
			if ending == "day":
				if ui.message != words:
					return "A closed table took the reply."
				ui.free()
		return "")


func _section(title: String, farm: Node, who: String) -> Dictionary:
	for section: Dictionary in Notebook.sections(Notebook.COLONY, farm, who):
		if section.title == title:
			return section
	return {"title": title, "rows": []}
