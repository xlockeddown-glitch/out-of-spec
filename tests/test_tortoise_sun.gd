extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Mode := MinigameSettings.Mode
const Stand := TortoiseSpotsView.Stand
const Buttons := preload("res://tests/test_mug_trays.gd")
const FarmSpots := preload("res://scripts/world/farm_spots.gd")
const FarmTest := preload("res://tests/test_look_closer.gd")

func test_every_deal() -> String:
	var tiers := {}
	for world: int in 40:
		for day: int in 20:
			for slot: int in 3:
				for level: int in [1, 10, 25]:
					var row := TortoiseSun.deal(world, day, slot, level)
					if row != TortoiseSun.deal(world, day, slot, level) or row.targets.size() != 3:
						return "Unstable deal."
					tiers[row.rarity] = true
					for mode: int in Mode.values():
						var picks := 1
						var last := 6
						for target: int in row.targets:
							if target not in range(13) or target == last:
								return "Bad notch."
							for pick: int in 13:
								if TortoiseSun.warm(target, pick, mode) != (absi(target - pick) <= (2 if mode == Mode.RELAXED else 1)):
									return "Wrong reach."
							picks = (picks << 4) | target
							last = target
						if TortoiseSun.accepts(row, mode, picks) == (mode == Mode.OFF) or TortoiseSun.accepts(row, mode, 0) != (mode == Mode.OFF):
							return "No solution or a shortcut."
						for bad: int in [picks | 15, picks >> 4, picks + 4096, -picks]:
							if TortoiseSun.accepts(row, mode, bad):
								return "Bad answer paid."
	return "" if tiers.size() == 4 else "Missing a rarity."

func _older(day: int) -> Array:
	var sites := []
	for game: Variant in [KnockStones, LinsDisplay, PollenPuffs, PuffBoat, WashLine, FrostZippers, CoreHalves,
			AsteriskSays, DewTrays, GritSieve, RabbitCrossing, SayAgainChet, MugTrays, EggRuns]:
		for slot: int in game.COUNT:
			sites.append(game.place(GameState, slot, day))
	return sites

func test_00_clearance() -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	var scatter := SurfaceScatter.new()
	var radii := {}
	for kind: StringName in SurfaceScatter.SMALL:
		var radius := 0.0
		for v: Vector3 in scatter._mesh_of(kind).get_faces():
			radius = maxf(radius, Vector2(v.x, v.z).length())
		radii[kind] = radius
	scatter.free()
	for world: int in 40:
		GameState.world_seed = world
		var day := world % 20
		var before := _older(day)
		var prior := FarmSpots.before(&"radio", world, day)
		prior.append_array(SayAgainChet.spots(world, day))
		var small := SurfaceScatter.props(world)
		var big := BigScatter.props(world)
		for slot: int in 3:
			var at := TortoiseSpots.place(GameState, slot, day)
			if not at.is_finite() or at.distance_to(Vector2(-20, 88)) < 25 or FarmSpots.near(prior, at, 4):
				return "Seed %d has no clear site for %d." % [world, slot]
			# Bound the drawing by the nearest edge, including pieces across a cell line.
			var room := 1.0
			for prop: Dictionary in small:
				room = minf(room, at.distance_to(prop.at) - float(radii[prop.kind]) * float(prop.scale))
			for prop: Dictionary in big:
				room = minf(room, at.distance_to(prop.at) - Vector2(prop.size.x, prop.size.z).length() * 0.5)
			for box: Vector4 in BiomeData.spots(world):
				room = minf(room, ((at - Vector2(box.x, box.y)).abs() - Vector2(box.z, box.w)).max(Vector2.ZERO).length())
			var ground := FarmBorders.open_ground(world)
			for box: Rect2 in ground.boxes:
				room = minf(room, at.distance_to(at.clamp(box.position, box.end)))
			for obstacle: Vector3 in ground.occupied.get(Vector2i((at / 8.0).floor()), []):
				room = minf(room, at.distance_to(Vector2(obstacle.x, obstacle.y)) - obstacle.z)
			for piece: Dictionary in ground.pieces:
				room = minf(room, at.distance_to(piece.at) - float(piece.radius))
			var stand := Stand.new()
			GameState.get_tree().root.add_child(stand)
			stand.position = ForageView._ground(at)
			stand.build(true, false)
			var problem := _vertices(stand, at, room)
			stand.free()
			if problem != "":
				return "Seed %d at %s. %s" % [world, at, problem]
		if before != _older(day):
			return "An older spot moved."
	return ""

func _vertices(stand: Stand, at: Vector2, room: float) -> String:
	var fixed := LayoutSweep.fixed_cells()
	for pick: int in [0, 6, 12]:
		stand.aim(pick)
		stand.pose(pick, pick / 4.0, pick / 12.0)
		for part: MeshInstance3D in stand.find_children("*", "MeshInstance3D", true, false):
			var low := INF
			for surface: int in part.mesh.get_surface_count():
				var verts: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for v: Vector3 in part.global_transform * verts:
					var point := Vector2(v.x, v.z)
					var h := v.y - Terrain.height(point, GameState.dug)
					low = minf(low, h)
					if at.distance_to(point) >= room or h >= 1 or Terrain.cell_at(point) in fixed:
						return "Blocked vertex on %s at %s." % [part.name, v]
					if part == stand.patch and (h < 0 or h > 0.016):
						return "Light left the ground."
			if (part in stand.feet or part == stand.lid.get_parent()) and (low > 0.002 or low < -0.06):
				return "Bad seating on %s." % part.name
	return ""

func test_save() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 2]}}
	GameState.tortoise_days = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.tortoise_days != book:
		return "Lost today's visits."
	var seen := []
	GameState.guest_ids["key"] = "player_2"
	GameState.tortoise_days.done.player_2 = [1]
	GameState.tortoise_days_changed.connect(func() -> void: seen.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if seen != [true] or GameState.tortoise_days != book:
		return "Forgetting a guest reopened a host visit or kept a guest."
	data.erase("tortoise_days")
	if GameState.farm_from_dict(data) != "" or GameState.tortoise_days != {}:
		return "Old save needs an empty book."
	for bad: Variant in [null, [], 1, {"day": day, "done": {ME: [3]}}, {"day": day, "done": {ME: [2, 2]}}]:
		data.tortoise_days = bad
		if GameState.farm_from_dict(data) != "" or GameState.tortoise_days != {}:
			return "Damaged book did not load empty."
	GameState.tortoise_days = book
	GameState.new_farm()
	return "" if GameState.tortoise_days.is_empty() else "Book carried over."

func test_page() -> String:
	var root := GameState.get_tree().root
	var old := [root.content_scale_size, root.content_scale_factor, GameClock.elapsed_days, GameClock.paused,
		FarmCommands.remote, FarmCommands.guest, MinigameSettings._config(), GameSettings._config(), RoverController.input_blocked,
		GameClock._host_days, GameClock._host_limit]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.set_world_seed(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 22)
	GameClock._host_days = GameClock.elapsed_days
	GameClock._host_limit = GameClock.elapsed_days
	MinigameSettings._file = ConfigFile.new()
	GameSettings._file = ConfigFile.new()
	GameSettings._file.set_value("screen", "text_size", 1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	CoopWalkers.stand(ME, ForageView._ground(TortoiseSpots.place(GameState, 0, 5)))
	var problem := await _pages(root)
	CoopWalkers.out.assign(out)
	root.content_scale_size = old[0]
	root.content_scale_factor = old[1]
	GameClock.elapsed_days = old[2]
	GameClock.paused = old[3]
	FarmCommands.remote = old[4]
	FarmCommands.guest = old[5]
	MinigameSettings._file = old[6]
	GameSettings._file = old[7]
	GameClock._host_days = old[9]
	GameClock._host_limit = old[10]
	return "Kept movement blocked." if RoverController.input_blocked != old[8] else problem

func _pages(root: Window) -> String:
	var input := Buttons.new()
	var host := {"hold": false, "sent": [], "lost": true}
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args.duplicate()])
		while host.hold and action != &"tortoise_cancel":
			await root.get_tree().process_frame
		if action == &"tortoise_start":
			if host.mute:
				return null
			return {"ok": true, "ticket": 77, "mode": args[2], "level": 1}
		if action == &"tortoise_cancel":
			return ""
		if host.lost:
			host.lost = false
			return null
		return {"ok": true, "xp": 5}
	for how: String in ["play", "off", "dig", "shed", "esc", "pad", "close", "wander", "still"]:
		host.sent.clear()
		host.mute = how == "wander"
		host.hold = how in ["esc", "pad", "close"]
		MinigameSettings._file.set_value(MinigameSettings.SECTION, "mode", Mode.OFF if how == "off" else Mode.SHARP)
		GameSettings._file.set_value(GameSettings.SECTION, GameSettings.KEY_REDUCED_EFFECTS, how in ["off", "still"])
		var page := TortoiseSunUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, 5)
		for frame: int in 4:
			await root.get_tree().process_frame
		var problem := ""
		page._process(0.1)
		if not page.get_rect().encloses(page._panel.get_global_rect()) or not page._stand.lamp.visible:
			problem = "Page too big or no night light."
		elif host.hold:
			if how == "close":
				input._press(page._back, "mouse")
			elif how == "pad":
				var pad := InputEventJoypadButton.new()
				pad.button_index = JOY_BUTTON_B
				input._key(root, pad)
			else:
				var esc := InputEventAction.new()
				esc.action = &"ui_cancel"
				input._key(root, esc)
			if not page._closed or [&"tortoise_cancel", [page._page]] not in host.sent:
				problem = "Could not close during the wait."
		elif how == "off":
			if not page._go.has_focus() or page._turn.visible or not page._targets.is_empty():
				problem = "Off has a puzzle."
			for i: int in 2:
				input._press(page._go, "mouse")
			if page._closed or host.sent.count([&"tortoise_finish", [77, 0]]) != 1:
				problem = "Off double press closed or paid twice."
		elif how in ["dig", "shed"]:
			var cell := Terrain.cell_at(page._at)
			if how == "dig":
				GameState.dug[cell] = 1
				GameState.terrain_changed.emit()
				GameState.dug.erase(cell)
			else:
				GameState.structures[cell] = {"kind": "shed", "rot": 0}
				GameState.structures_changed.emit()
				GameState.structures.erase(cell)
			if page._closed or page._hint.text != TortoiseSun.MOVED or not page._go.has_focus():
				problem = "No way back after " + how
			page._mouse = true
			page._finger = 1
			input._press(page._go, "key")
			if not page._turn.visible:
				problem = "Retry lost the controls."
			elif page._mouse or page._finger != -1:
				problem = "An old press still aims."
		elif how == "wander":
			page._back.grab_focus()
			page._process(1.6)
			if not page._lost or not page._back.has_focus():
				problem = "Asking again pulled focus off Close."
			host.mute = false
			page._process(1.6)
			if page._lost or not page._turn.visible or not page._back.has_focus():
				problem = "The late answer pulled focus off Close."
		elif how == "still":
			host.lost = false
			page._rest = false
			for i: int in TortoiseSun.RUNS:
				page._aim(page._targets[i])
				page._process(TortoiseSun.HOLD)
				if page._shuffle != 0:
					problem = "The tortoise shuffled with reduced effects."
			page._process(0.01)
			if problem == "" and (page._pending or page._walk != 1.0 or not page._back.has_focus()):
				problem = "No still finish, or Close is not ready."
		else:
			problem = _aim(page, root, host)
		host.hold = false
		page.close()
		await root.get_tree().process_frame
		if problem != "":
			return problem
	return ""

func _aim(page: TortoiseSunUI, root: Window, host: Dictionary) -> String:
	var input := Buttons.new()
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -0.9
	page._rest = true
	page._input(stick)
	page._process(0.1)
	page._input(stick)
	if page._pick != 6 or not (page._turn.get_child(0) as Button).has_focus():
		return "Held stick acted on opening."
	var key := InputEventKey.new()
	key.keycode = KEY_RIGHT
	input._key(root, key)
	if page._pick != 7:
		return "No key step."
	for value: float in [0.0, -0.9, -0.8]:
		stick.axis_value = value
		page._input(stick)
	if page._pick != 6:
		return "Bad stick step."
	input._press(page._turn.get_child(0) as Button, "pad")
	if page._pick != 5:
		return "No pad button step."
	for i: int in 3:
		var center := page._track.get_global_rect().get_center()
		var down: InputEvent = InputEventMouseButton.new() if i == 0 else InputEventScreenTouch.new()
		if down is InputEventMouseButton:
			down.button_index = MOUSE_BUTTON_LEFT
		down.pressed = true
		down.position = center
		root.push_input(down, true)
		var drag: InputEvent = InputEventMouseMotion.new() if i == 0 else InputEventScreenDrag.new()
		drag.position = center + Vector2.RIGHT * (page._targets[i] - 6) * page._spacing()
		root.push_input(drag, true)
		down.pressed = false
		down.position = drag.position
		root.push_input(down, true)
		if page._pick != page._targets[i]:
			return "Drag missed."
		page._process(1.0)
		page._aim(6 if i == 0 else (page._pick + 6) % 13)
		page._process(4.0)
		if page._run != i or page._heat != 1.0:
			return "Warmth leaked or grew away from the shell."
		page._aim(page._targets[i])
		page._process(1.0)
		if i < 2:
			page._process(1.5)
	if not page._lost or not page._go.has_focus():
		return "Lost finish looked like a refusal."
	page._process(1.6)
	if page._pending or host.sent.size() != 3 or host.sent[1] != host.sent[2]:
		return "Retry did not repeat the finish."
	if not page._back.has_focus():
		return "Close is not ready after the finish."
	return ""

func test_prompt_at_a_stand_beside_a_prop() -> String:
	var f: RefCounted = FarmTest.new()
	return await f._on_farm(func(farm: Node) -> String:
		var held: ConfigFile = GameSettings._file
		GameSettings._file = ConfigFile.new()
		var out := await _beside(f, farm)
		CoopWalkers.gathering.erase("player_2")
		GameSettings._file = held
		return out)

func _beside(f: RefCounted, farm: Node) -> String:
	var view: TortoiseSpotsView = farm._tortoises
	var at: Vector2 = FarmBoulders.position_of(&"RockA") + Vector2(3, 0)
	f._stand(at)
	await f._frames(4)
	view.left.clear()
	if not farm.verb_target().has("scenery"):
		return "No Look beside the rock."
	view.left[0] = at + Vector2.RIGHT * 9
	if not farm.verb_target().has("scenery"):
		return "A tortoise out of reach took the Look away."
	view.left[0] = at
	if farm.verb_target().get("tortoise") != 0:
		return "The Look hid the tortoise: %s" % farm.verb_target()
	await f._press(&"interact")
	var page: TortoiseSunUI = null
	for child: Node in farm._hover_hint.get_parent().get_children():
		if child is TortoiseSunUI:
			page = child
	if page == null:
		return "E did not open the screen."
	page.close()
	await f._frames()
	# Reduced effects: the lid stays put for a friend and the walk is over at once.
	GameSettings._file.set_value(GameSettings.SECTION, GameSettings.KEY_REDUCED_EFFECTS, true)
	GameState.tortoise_days = {}
	view.refresh()
	var stand: TortoiseSpotsView.Stand = view._shown[0]
	CoopWalkers.gathering["player_2"] = {"find": {"tortoise": true, "at": Vector2(stand.position.x, stand.position.z)},
		"phase": "aim", "start": Time.get_ticks_msec() - 800}
	view._process(0.01)
	if stand.notch != 6:
		return "The lid swung with reduced effects."
	CoopWalkers.gathering.erase("player_2")
	GameState.tortoise_days = {"day": GameClock.get_day_index(), "done": {ME: [0]}}
	view.refresh()
	var still := stand.stroll
	GameState.tortoise_days = {}
	return "" if still == 1.0 and stand.awake else "The walk still played with reduced effects."
