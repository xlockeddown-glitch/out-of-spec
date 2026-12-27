extends "res://tests/coop_farm.gd"

const Rules := preload("res://scripts/world/sand_castles.gd")
const ME := GameState.HOST_PLAYER_ID


func test_site() -> String:
	var open: Dictionary = LayoutSweep._reachable(LayoutSweep.fixed_cells())
	for at: Vector2 in Rules.SITES:
		if not open.has(Terrain.cell_at(at)):
			return "No walk to %s." % at
		var low := INF
		var high := -INF
		for x: int in range(-3, 4):
			for z: int in range(-3, 4):
				var p := at + Vector2(x, z)
				low = minf(low, Terrain.natural(Vector2i(p)))
				high = maxf(high, Terrain.natural(Vector2i(p)))
				if WestRiver.shore_m(p) <= 0 or DrawnPaths.on_drawn_path(p, 2.0):
					return "Wet or on a path at %s." % p
				for other: Vector2 in GameState.Bottles.COURSE + [GameState.Bottles.BANK, Vector2(-40,20), Vector2(-64,57)]:
					if p.distance_to(other) < 2:
						return "Crowded bank."
		if high - low > (0.14 if at == Rules.SITES[0] else 0.9):
			return "Too steep for a bucket."
		for places: Array in RiverLook.plant_places().values():
			for pose: Transform3D in places:
				var offset := Vector2(pose.origin.x, pose.origin.z) - at
				if offset.distance_to(offset.clampf(-Rules.HALF, Rules.HALF)) < 2:
					return "Too close to a river plant."
		for id: String in NpcRounds.ids():
			var route := NpcRounds.route_points(id)
			for i: int in route.size():
				if at.distance_to(Geometry2D.get_closest_point_to_segment(at, route[i].at, route[i-1].at)) < 6.25:
					return "In the way of " + id
	return ""


func test_old_ground() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.set_world_seed(818)
	var at: Vector2 = Rules.site(farm)
	farm.dug[Terrain.cell_at(at)] = 1
	var next: Vector2 = Rules.site(farm)
	var good: bool = at.is_finite() and next.is_finite() and at.distance_to(next) > 3 and farm.dug.size() == 1
	farm.dug.clear()
	farm.structures[Terrain.cell_at(at) - Vector2i(3, 0)] = {"kind": "tool_barn", "rot": 0}
	good = good and Rules.site(farm) == next and farm.structures.size() == 1
	farm.free()
	return "" if good else "The bucket covered old digging or a barn."


func test_bad_book() -> String:
	var book := {"plots": {0: {"maker": ME, "born": 0, "through": 0, "age": 0, "shape": 1,
		"parts": "012", "flag": 5, "friends": {}}}, "players": {ME: PackedInt32Array([0, 1, 2])}, "turns": PackedInt32Array([1, 0, 0, 0])}
	if not Rules.valid(book, [], 0) or not Rules.valid({}, [], 0):
		return "Day zero or old book refused."
	for field: String in ["maker", "born", "through", "age", "parts", "shape", "flag", "friends", "extra"]:
		for bad: Variant in [NAN, INF, true, "mud", 99, [], null]:
			var copy := book.duplicate(true)
			copy.plots[0][field] = bad
			if Rules.valid(copy, [], 0):
				return "Accepted a broken " + field
	return ""


const World := preload("res://tests/test_claim_world.gd")
const Game := preload("res://scripts/ui/sand_game.gd")


func test_star_layers() -> String:
	var kit := RoundKit.new()
	kit.frame = RoundKit.pose(Vector3(0.1, 0.86, 0))
	Game.Art._star(kit, 0.48, 0.4, Game.Art.LIGHT)
	var box := kit.mesh().get_aabb()
	if not is_equal_approx(box.position.y, 0.86) or not is_equal_approx(box.end.y, 1.26):
		return "The next star layer floated above its seat."
	return ""


func test_buttons_and_rover() -> String:
	var world := World.new()
	var saved := world._saved()
	var paused := GameClock.paused
	var scale := world._tree().root.content_scale_factor
	world._tree().root.content_scale_factor = 1.25
	var mode := MinigameSettings.mode()
	GameClock.paused = true
	GameState.sand_castles = {}
	var farm: Node = await world._open_farm()
	var result: String = await _buttons(world, farm)
	farm._bucket.dismiss()
	world._end_farm(farm)
	world._put_back(saved)
	MinigameSettings.set_mode(mode)
	GameClock.paused = paused
	world._tree().root.content_scale_factor = scale
	return result


func _buttons(world: World, farm: Node) -> String:
	var ui: Game = farm._bucket
	await world._stand(farm._castles.center + Vector2.DOWN)
	if world._verb(farm) != "Build a sand castle":
		return "Missing prompt: %s." % farm.verb_target()
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames()
	if not ui.page.visible or not ui.page.get_global_rect().encloses(ui.shell.panel.get_global_rect()):
		return "Castle page missing or too big."
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	ui.buttons[0].pressed.emit()
	ui.buttons[0].pressed.emit()
	ui.buttons[0].button_down.emit()
	ui._process(1)
	world._tree().root.push_input(world._press(KEY_ESCAPE))
	if ui.packing or RoverController.input_blocked or not GameState.sand_castles.is_empty():
		return "Leaving mid-pack kept a plot or the controls."
	ui.open()
	for i: int in 3:
		MinigameSettings.set_mode([MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.OFF][i])
		ui.buttons[i].pressed.emit()
		ui.buttons[i].pressed.emit()
		if i < 2:
			if i == 1 and ui.width <= 0.11:
				return "Easy band did not grow."
			for seconds: float in [0.2, 2.4, 4.9]:
				ui.buttons[0].button_down.emit()
				ui._process(seconds)
				ui.buttons[0].button_up.emit()
		if ui.parts != ["012", "002", "111"][i]:
			return "Wrong stamps " + ui.parts
		ui.buttons[0].pressed.emit()
		ui.buttons[2].pressed.emit()
		var row: Dictionary = GameState.sand_castles.get("plots", {}).get(i, {})
		if row.get("shape") != i or row.flag != 1:
			return "Lost the shape or flag. " + ui.message.text
	ui.buttons[3].pressed.emit()
	ui.buttons[1].pressed.emit()
	var remote := FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return null
	ui.buttons[2].pressed.emit()
	var lost := ui.message.text.begins_with("No reply")
	ui.buttons[0].pressed.emit()
	ui.buttons[3].pressed.emit()
	ui.buttons[1].pressed.emit()
	FarmCommands.remote = func(_action: StringName, _args: Array) -> String:
		await world._frames()
		return "Late refusal"
	ui.buttons[2].pressed.emit()
	var waiting := ui.waiting
	world._tree().root.push_input(world._press(KEY_ESCAPE))
	FarmCommands.remote = remote
	FarmCommands.guest = false
	await world._frames(3)
	if not lost or not waiting or FarmCommands._waiting or ui.message.text == "Late refusal" or ui.page.visible:
		return "A lost or late reply kept the page or wait."
	farm._rover.global_position = GameState.standing_at(ME) + Vector3.RIGHT * 0.1
	return "" if farm.verb_target().get("action") == &"get_out_in" else "The sand took E from a nearer rover."


func _farm(check: Callable) -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(818)
	farm.walkers_node = WalkersScript.new()
	var at: Vector2 = Rules.site(farm)
	farm.walkers_node.stand(ME, Vector3(at.x, 0, at.y))
	var before := GameClock.elapsed_days
	GameClock.elapsed_days = 0
	var answer: Variant = check.call(farm)
	GameClock.elapsed_days = before
	farm.walkers_node.free()
	farm.free()
	return answer if answer is String else "Stopped early."


func test_age_and_storm() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		for slot: int in 4:
			if farm.stamp_castle(slot, 1, 0, "00000", ME) != "":
				return "Could not fill the plots."
		var book := farm.sand_castles
		if farm.skill_xp("earthworks", ME) != 3 or not Rules.next_free(book).contains("3 days"):
			return "Wrong XP cap or next day."
		if farm.stamp_castle(0, 1, 1, "smooth", ME) != "" or book.plots.has(0) or farm.stamp_castle(0, 1, 0, "00000", ME) == "":
			return "An old press rebuilt a smoothed heap."
		var saved := farm.farm_to_dict()
		if farm.farm_from_dict(saved) != "" or farm.sand_castles != book:
			return "Lost the sand on load."
		Rules.dawn(farm, 2, false)
		if farm.sand_castles.plots[1].age != 1:
			return "A castle did not soften after one dawn."
		GameClock.elapsed_days = 1
		if farm.stamp_castle(0, 2, 2, "01110", ME) != "" or farm.skill_xp("earthworks", ME) != 4:
			return "The XP cap did not reset."
		farm.stamp_castle(0, 2, 3, "smooth", ME)
		Rules.dawn(farm, 3, false)
		if farm.sand_castles.plots[1].age != 2:
			return "A castle did not last three days."
		Rules.dawn(farm, 4, false)
		if not farm.sand_castles.plots.is_empty():
			return "Old castles stayed."
		farm.sand_castles = saved.sand_castles
		Rules.dawn(farm, 2, true)
		if farm.sand_castles.plots[1].age != 2:
			return "The storm missed the bank."
		saved.erase("sand_castles")
		return "" if farm.farm_from_dict(saved) == "" and farm.sand_castles.is_empty() else "An old save kept sand.")


func test_helpers_and_repeats() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var at: Vector3 = farm.walkers_node.spot(farm.walkers_node.out[ME])
		if farm.stamp_castle(0, 1, 0, "11112", ME) != "":
			return "No castle."
		for i: int in 4:
			var who := farm.let_in_guest("pail%d" % i, {}, [])
			farm.walkers_node.stand(who, at)
			if farm.stamp_castle(0, 1, 1, "smooth", who) == "":
				return "A guest smoothed my castle."
			var answer := farm.stamp_castle(0, 1, 1, "14", who)
			if i == 3:
				if answer == "" or farm.sand_castles.plots[0].friends.size() != 3:
					return "A fourth helper squeezed in."
				break
			if answer != "" or farm.skill_xp("earthworks", who) != 1:
				return "No helper XP. " + answer
			var before := farm.sand_castles.duplicate(true)
			if farm.stamp_castle(0, 1, 1, "14", who) == "" or farm.stamp_castle(0, 1, 1, "01", who) == "" \
					or farm.sand_castles != before or farm.skill_xp("earthworks", who) != 1:
				return "A repeat added a second part or XP."
		var copy := farm.farm_to_dict()
		if farm.farm_from_dict(copy) != "" or farm.sand_castles != copy.sand_castles:
			return "Lost the helpers."
		farm._forget_a_guest([])
		return "" if farm.sand_castles.plots[0].friends.size() == 2 else "The farm kept a forgotten helper.")


func test_guest_race_and_join() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var at: Vector2 = Rules.site(farm)
		_walk(who, Vector2.ZERO)
		if _ask(guest, &"stamp_castle", [0, 7, 0, "11110"]) == "":
			return "Built from across the river."
		_walk(who, at)
		_walk(ME, at)
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(_host_end.BURST)
		var race := _request(guest, &"stamp_castle", [0, 7, 0, "11110"])
		if farm.stamp_castle(0, 7, 0, "01110", ME) != "" or not _both(func() -> bool: return not race.is_empty()) or race[0] == "":
			return "Two makers took the same plot."
		if _ask(guest, &"stamp_castle", [0, 7, 1, "04"]) != "" or _ask(guest, &"stamp_castle", [0, 7, 1, "04"]) == "":
			return "A lost reply changed the wall."
		_host_sync.tick(1000000)
		if not _both(func() -> bool: return guest.commands.state.sand_castles == farm.sand_castles):
			return "The wall did not reach the guest."
		var late := _join()
		return "" if late != null and late.commands.state.sand_castles == farm.sand_castles else "A late guest missed the castle.")


func test_stickers_and_surprises() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var seen: Dictionary = {}
		var hits := 0
		for day: int in 1000:
			var find: int = Rules.surprise(farm.world_seed, day, 0)
			if find >= 0:
				hits += 1
				seen[find] = day
		if hits < 65 or hits > 135 or seen.size() != 3:
			return "Unexpected surprises: %d." % hits
		var guest := farm.let_in_guest("shell", {}, [])
		farm.walkers_node.stand(guest, farm.walkers_node.spot(farm.walkers_node.out[ME]))
		for i: int in 3:
			var day: int = seen[i]
			GameClock.elapsed_days = day - 1
			if farm.stamp_castle(0, day, i * 2, ["01110", "10001", "20122"][i], ME) != "":
				return "No find."
			if i == 0 and farm.stamp_castle(0, day, 1, "12", guest) != "":
				return "No friend."
			farm.stamp_castle(0, day, i * 2 + 1, "smooth", ME)
		var section: Dictionary = Notebook.sections(Notebook.COLONY, farm, ME).back()
		var other := Notebook._castles(farm, guest)
		if section.title != "SAND CASTLES" or section.rows.size() != 9 or other.size() != 9:
			return "Missing sticker rows."
		for i: int in 9:
			if not section.rows[i].found or other[i].found != (i == 3) or other[i].text == "":
				return "Missing sticker or hint %d." % i
		return "")


func test_host_refusals() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var w: Node = farm.walkers_node
		for design: String in ["", "bogus", "10009", "10x12", "25", "smooth"]:
			if farm.stamp_castle(0, 1, 0, design, ME) == "":
				return "Bad design stamped."
		farm.player_places[ME] = [ZonePresence.DOME, 0]
		if farm.stamp_castle(0, 1, 0, "00000", ME) == "":
			return "The dome reached the river."
		farm.player_places.clear()
		w.riding[ME] = "rover_1"
		if farm.stamp_castle(0, 1, 0, "00000", ME) == "":
			return "Built while riding."
		w.riding.clear()
		w.stand(ME, Vector3(NAN, 0, 0))
		if farm.stamp_castle(0, 1, 0, "00000", ME) == "" or not farm.sand_castles.is_empty():
			return "A refusal marked the sand."
		return "")
