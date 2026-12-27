extends "res://tests/coop_farm.gd"

const ME: String = GameState.HOST_PLAYER_ID
const MASS: String = "reference_mass_set"
const Fresh := preload("res://tests/test_fresh_fishing.gd")


func _own(score: int) -> Dictionary:
	return {"kind": "own", "parts": {"rod": score, "drag": score, "rings": score}, "color": "fern"}


func test_saved_poles() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(785)
	var why: String = ""
	var book: Dictionary = farm.farm_to_dict()
	for pole: Dictionary in [{"kind": "spare"}, {"kind": "spare", "parts": {"drag": 0}},
			{"kind": "spare", "parts": {"rod": 100, "rings": 71}}, _own(95)]:
		book.fishing_poles = {ME: pole}
		if farm.farm_from_dict(book) != "" or farm.fishing_poles != book.fishing_poles:
			why = "Could not load %s." % pole
	book.erase("fishing_poles")
	if farm.farm_from_dict(book) != "" or not farm.fishing_poles.is_empty():
		why = "An old book gave a new player a pole."
	farm.free()
	for bad: Variant in [null, [], {}, {"kind": "spare", "parts": {}}, {"kind": "own"}, {"kind": 1},
			{"kind": "spare", "parts": {"tip": 10}}, {"kind": "spare", "color": "fern"},
			{"kind": "own", "parts": {"rod": 90}, "color": "fern"}, {"kind": "spare", "parts": _own(0).parts},
			{"kind": "own", "parts": _own(0).parts}, {"kind": "own", "parts": _own(0).parts, "color": "sand"},
			_own(0).merged({"extra": true})]:
		if Fishing.poles_problem({ME: bad}, []) == "":
			return "Accepted %s." % [bad]
	var many: Dictionary = {}
	var guests: Array = []
	for i: int in GameState.MAX_KNOWN_GUESTS + 1:
		many["p%d" % i] = {"kind": "spare"}
		guests.append("p%d" % i)
	if Fishing.poles_problem(many, guests) != "":
		return "Refused a full list."
	many[ME] = {"kind": "spare"}
	if Fishing.poles_problem(many, guests) == "":
		return "Accepted too many poles."
	for score: Variant in [-1, 101, 4.5, NAN, INF, "1", true, [], {}]:
		var pole: Dictionary = _own(0)
		pole.parts.drag = score
		if Fishing.poles_problem({ME: pole}, []) == "":
			return "Bad score %s." % [score]
	return why


func _prepare(farm: GameStateScript) -> void:
	farm.stone = 40
	farm.crystal_ore = 5
	_walk(ME, Fishing.BENCH)
	for id: String in [MASS, "rotary_table"]:
		farm.owned_standards[id] = 0
		farm.get_sensor(id).cal_due_day = GameClock.get_day_index() + 20


func _fit(farm: GameStateScript, part: String, score: int) -> int:
	if farm.pole_start(part, ME) != "":
		return -1
	farm._pole_steps[ME].t -= 12000
	return farm.pole_finish(score, ME).get("kept", -1)


func test_each_part_keeps_its_best_score() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_prepare(farm)
		for part: String in ["rings", "drag", "rod"]:
			if _fit(farm, part, 85) != 85 or _fit(farm, part, 88) != 88 or _fit(farm, part, 0) != 88:
				return "Lost the best " + part
			if part != "rod" and (farm.fishing_poles[ME].kind != "spare" or Fishing.bonuses(farm.fishing_poles[ME]) != Vector3i.ZERO):
				return "An unfinished pole helped."
		if farm.stone != 30 or farm.crystal_ore != 4 or farm.pole_color("sand", ME) == "":
			return "Wrong price or unknown paint."
		if farm.pole_color("fern", ME) != "" or farm.fishing_poles[ME] != _own(88):
			return "No finished pole."
		return "")


func test_standard_caps() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_prepare(farm)
		farm.get_sensor(MASS).cal_due_day = 0
		if _fit(farm, "drag", 100) != 79:
			return "Overdue mass set gave more than Good."
		farm.get_sensor(MASS).cal_due_day = GameClock.get_day_index() + 5
		farm.suspect_units[MASS] = true
		if _fit(farm, "drag", 100) != 79:
			return "Suspect mass set."
		farm.suspect_units.clear()
		farm.at_oirm[MASS] = {}
		if _fit(farm, "drag", 100) != 79:
			return "Mass set at the lab."
		farm.at_oirm.clear()
		farm.owned_standards.erase(MASS)
		if _fit(farm, "drag", 100) != 79:
			return "Missing mass set."
		farm.owned_standards[MASS] = 0
		if _fit(farm, "drag", 100) != 100 or _fit(farm, "rod", 100) != 100 or _fit(farm, "rings", 100) != 94:
			return "The ruler or standards gave the wrong cap."
		farm.set_world_seed(424242)
		farm.found_blocks[Vector2i(-39, -25)] = true
		return "" if _fit(farm, "rings", 100) == 100 else "A found block must allow Reference.")


func test_host_attempt_guards() -> String:
	for bad: Array in [[&"pole_color", [2]], [&"pole_color", [null]], [&"pole_color", []], [&"pole_color", ["fern", "plum"]], [&"pole_finish", [true]], [&"pole_finish", [88.0]], [&"pole_start", [2]], [&"pole_finish", [90, "rod"]]]:
		if FarmCommands.problem(bad[0], bad[1]) == "":
			return "Bad request passed."
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_prepare(farm)
		if farm.pole_start("tip", ME) == "" or farm.pole_finish(70, ME).ok or farm.pole_color("fern", ME) == "":
			return "Unknown part, no start or no pole."
		for pair: Array in [[100, 1], [80, 3900], [101, 12000], [-1, 12000]]:
			if farm.pole_start("rod", ME) != "" or farm.pole_start("drag", ME) == "":
				return "Could replace a live round."
			farm._pole_steps[ME].t -= pair[1]
			if farm.pole_finish(pair[0], ME).ok:
				return "Bad time or score."
		farm.pole_start("rod", ME)
		farm.pole_cancel(ME)
		if farm.pole_finish(0, ME).ok or farm.stone != 40:
			return "Charged for cancel."
		# A fast zero is a skip. A grade needs 4 seconds.
		if _fit_after(farm, 0, 0) != 0 or _fit_after(farm, 80, 4000) != 80 or _fit_after(farm, 81, Fishing.STEP_LIMIT_MS - 5000) != 81:
			return "Refused a fair round."
		farm.fishing_poles.clear()
		farm.stone = 40
		farm.pole_start("rod", ME)
		farm._pole_steps[ME].t -= Fishing.STEP_LIMIT_MS + 1
		farm.walkers_node.tick(Time.get_ticks_msec())
		var late: Dictionary = farm.pole_finish(80, ME)
		if late.ok or late.reason != Fishing.STEP_RAN_OUT or farm.stone != 40 or farm.fishing_poles.has(ME):
			return "A round past the limit must say so and cost nothing."
		farm.pole_start("rod", ME)
		farm._pole_steps[ME].t -= Fishing.STEP_LIMIT_MS + 1
		if farm.pole_start("drag", ME) != "" or farm._pole_steps[ME].part != "drag":
			return "An old round blocks the bench."
		farm.pole_cancel(ME)
		# The host checks the place again, also before the next tick frees the step.
		farm.pole_start("rod", ME)
		_walk(ME, Vector2.ZERO)
		if farm.pole_finish(0, ME).ok or farm.stone != 40:
			return "Fitted from home."
		_walk(ME, Fishing.BENCH)
		farm.pole_start("rod", ME)
		FarmCommands.guest = true
		var as_guest: bool = farm.pole_finish(0, ME).ok
		FarmCommands.guest = false
		if as_guest or farm.stone != 40:
			return "A guest's own farm fitted a part."
		farm.pole_start("rod", ME)
		farm.fishing_poles[ME] = _own(60)
		farm.walkers_node.riding[ME] = "rover_1"
		var rides: bool = farm.pole_finish(0, ME).ok or farm.pole_start("rod", ME) == "" or farm.pole_color("plum", ME) == ""
		farm.walkers_node.riding.erase(ME)
		farm.fishing_poles.clear()
		if rides or farm.stone != 40:
			return "Fitted from a passenger seat."
		farm.pole_cancel(ME)
		for need: Array in [["rod", 0, 5], ["drag", 40, 0]]:
			farm.stone = need[1]
			farm.crystal_ore = need[2]
			var why: String = Fishing.missing(farm, Fishing.cost(need[0], {}))
			if why == "" or farm.pole_start(need[0], ME) != why or farm._pole_steps.has(ME):
				return "Started %s without the materials." % need[0]
		farm.stone = 40
		farm.crystal_ore = 5
		farm.pole_start("rod", ME)
		_walk(ME, Vector2.ZERO)
		farm.walkers_node.tick(Time.get_ticks_msec())
		if farm._pole_steps.has(ME) or farm.pole_start("rod", ME) == "":
			return "Still fitting from home."
		_walk(ME, Fishing.BENCH)
		farm.pole_start("rod", ME)
		farm.walkers_node._go_in(ME)
		if farm._pole_steps.has(ME):
			return "Still fitting from the cab."
		_walk(ME, Fishing.BENCH)
		farm.pole_start("rod", ME)
		farm.new_farm()
		return "" if farm._pole_steps.is_empty() else "Loaded into a round.")


func _fit_after(farm: GameStateScript, score: int, waited: int) -> int:
	farm.fishing_poles.clear()
	farm.pole_start("rod", ME)
	farm._pole_steps[ME].t -= waited
	return farm.pole_finish(score, ME).get("kept", -1)


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return super._ask(end, action, args)


func test_shared_stock_and_lost_reply() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_prepare(farm)
		var who: String = guest.commands.state.local_player_id
		_walk(who, Fishing.BENCH)
		farm.stone = 2
		if _ask(guest, &"pole_start", ["rod"]) != "" or farm.pole_start("rod", ME) != "":
			return "Could not share the bench."
		farm._pole_steps[who].t -= 10000
		var reply: Array = _request(guest, &"pole_finish", [90])
		guest._answer(guest._last_number, null)
		if reply.is_empty() or not guest.commands._no_answer.get(&"pole_finish", false) or not _both(func() -> bool: return farm.stone == 0):
			return "Lost reply did not settle."
		farm._pole_steps[ME].t -= 10000
		var short: Dictionary = farm.pole_finish(85, ME)
		if short.ok or not "stone" in short.reason or short.earned != 85 or farm.fishing_poles.has(ME):
			return "Second player lost the score or spent missing stone."
		farm.stone = 3
		if _ask(guest, &"pole_finish", [90]).ok or farm.stone != 3:
			return "Second charge."
		_host_sync.send_farm()
		if not _both(func() -> bool: return guest.commands.state.fishing_poles == farm.fishing_poles):
			return "No pole on guest."
		if _ask(guest, &"pole_start", ["drag"]) != "":
			return "Refit failed."
		farm.walkers_node._on_player_left(who)
		return "" if farm._pole_steps.is_empty() else "Guest left a step.")


func test_host_bite_overrides_guest() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		_walk(who, WestRiver.bridge_at())
		farm.fishing_poles[who] = _own(95)
		guest.commands.state.fishing_poles[who] = {"kind": "spare"}
		var bite: Dictionary = _ask(guest, &"fish_bite", [Fishing.WEST_RIVER])
		if not bite.ok or bite.steady != 30 or bite.smooth != 12 or bite.has("lift"):
			return "Wrong player's pole in the host reply."
		for bad: Dictionary in [{"steady": 4}, {"steady": 8}, {"steady": 12}, {"smooth": 3}, {"smooth": 6}, {"smooth": 9}, {"smooth": 10}, {"steady": -1}, {"smooth": 3.0}, {"steady": true}]:
			if FishingUI.valid_bonus(bite.merged(bad, true)):
				return "Bad bonus passed."
		return "" if FishingUI.valid_bonus(bite) and not FishingUI.valid_bonus({}) else "Bad bite check.")


func test_bonuses_and_special_loss() -> String:
	for row: Array in [[59, 0], [60, 1], [80, 2], [95, 3]]:
		if Fishing.bonuses(_own(row[0])) != Vector3i(10, 4, 2) * row[1]:
			return "Bad bonus at %d." % row[0]
	var spare := FishingBar.new(1, 0.5)
	if not is_equal_approx(spare.width, 0.15) or spare.speed != 0.9 + 1.4 * 0.5 or Fishing.bonuses({"kind": "spare"}) != Vector3i.ZERO:
		return "Changed the loaner."
	var bar := FishingBar.new(60, 0.4, null, "steady", true, MinigameSettings.Mode.RELAXED, 30, 12)
	bar.step(2.0, false)
	bar.step(0.0, true)
	bar.step(0.01, true)
	bar.step(0.0, false, false, bar.turn)
	# The last zone lands anywhere, so press at the far end.
	bar.marker = 0.0 if bar.center > 0.5 else 1.0
	bar.step(0.0, true)
	return "" if bar.finished and not bar.result().caught else "The best pole saved a missed special."


## Pair each cast, including its fish, reaction delay seed and size roll. One bag a day.
func test_simulated_days() -> String:
	var angler := Fresh.new()
	var rng := RandomNumberGenerator.new()
	for level: int in [1, 20, 60]:
		var memory: Dictionary = {}
		var totals: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
		for i: int in 400:
			rng.seed = 785 + i
			var id: String = Fishing.pick_species(Fishing.WEST_RIVER, level, rng, {"night": false, "lake": false, "storm": false}, i % 40)
			var fish: Dictionary = Fishing.species(id)
			var rare: bool = fish.rarity in ["rare", "legendary"]
			var style: String = "steady" if rare else Fishing.choose_style(fish, level, memory, rng)
			var difficulty: float = Fishing.special_difficulty(fish.difficulty) if rare else fish.difficulty
			for own: int in 2:
				rng.seed = i + 1000
				var boost: Vector3i = Fishing.bonuses(_own(100) if own else {"kind": "spare"})
				var bar := FishingBar.new(level, difficulty, rng, style, rare, MinigameSettings.Mode.STANDARD, boost.x, boost.y)
				var quality: float = angler._play(bar, rng)
				rng.seed = 9000 + i
				var value: int = Fishing.roll_catch(id, quality / 100.0, level, rng, boost.z).value if quality > 0 else 0
				totals[own] += Vector2(quality / 400.0, value / 10.0)
		print("Pole level ", level, " (mean, CR/day) ", totals, " gain ", totals[1].y / totals[0].y - 1.0)
		if totals[1].y >= 1.1 * totals[0].y or totals[1].x <= totals[0].x:
			return "Pole tuning outside budget."
	return ""


func test_bar_uses_host_not_local_pole() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		GameState.new_farm()
		GameState.fishing_poles[ME] = {"kind": "spare"}
		var bank: Vector2 = WestRiver.bridge_at()
		CoopWalkers.stand(ME, Vector3(bank.x, 0, bank.y))
		var ui := FishingUI.open_fishing((Engine.get_main_loop() as SceneTree).root, Fishing.WEST_RIVER)
		ui._begin({"level": 1, "difficulty": 0.5, "style": "steady", "special": false, "steady": 30, "smooth": 12}, MinigameSettings.Mode.STANDARD)
		var matches: bool = is_equal_approx(ui._bar.width, 0.15 * 1.30) and is_equal_approx(ui._bar.speed, 1.6 * 0.88)
		ui.close()
		return "" if matches else "The client replaced the host's fit.")


const Bench := preload("res://scripts/ui/rod_bench_ui.gd")


func _tap(view: Window, event: InputEvent) -> void:
	for down: bool in [true, false]:
		event.set("pressed", down)
		view.push_input(event, true)


func test_bench_with_phone_and_each_device() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		var tree := Engine.get_main_loop() as SceneTree
		var root: Window = tree.root
		var scale_before: float = root.content_scale_factor
		var mode: int = MinigameSettings.mode()
		var blocked: bool = RoverController.input_blocked
		var away: bool = GameSettings.put_away()
		if away:
			GameSettings.toggle_phone()
		var hud: FieldPhoneHUD = preload("res://ui/field_phone_hud.tscn").instantiate()
		GameState.new_farm()
		GameState.stone = 10
		GameState.crystal_ore = 1
		CoopWalkers.stand(ME, Vector3(Fishing.BENCH.x, 0, Fishing.BENCH.y))
		root.content_scale_factor = 1.25
		root.content_scale_factor = 1.25 * root.get_visible_rect().size.x / 1024
		root.add_child(hud)
		var ui := Bench.new()
		root.add_child(ui)
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		ui.open()
		await tree.process_frame
		var why: String = ""
		var room: Rect2 = root.get_visible_rect()
		room.size.x *= FieldPhoneHUD.left_anchor(room.size)
		if not ui._close.has_focus() or not room.encloses(ui._book.get_global_rect()):
			why = "Unsafe focus or page under the phone."
		for i: int in 3:
			var key := ui._keys[i]
			if i == 0:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.position = key.get_global_rect().get_center()
				_tap(root, click)
			elif i == 1:
				key.grab_focus()
				var enter := InputEventKey.new()
				enter.keycode = KEY_ENTER
				_tap(root, enter)
			else:
				var pad := InputEventJoypadButton.new()
				pad.button_index = JOY_BUTTON_DPAD_UP
				_tap(root, pad)
				pad.button_index = JOY_BUTTON_A
				_tap(root, pad)
			await tree.process_frame
			if ui._game == null or not room.encloses(ui._game.get_node("Panel").get_global_rect()):
				why += " Missing or clipped game %d." % i
				break
			ui._game.skip()
			await tree.process_frame
			if not ui._close.has_focus() or GameState.fishing_poles.get(ME, {}).get("parts", {}).get(Fishing.PARTS[i]) != 0:
				why += " Skip did not fit %d safely." % i
		if ui._color.visible:
			var colors: Dictionary = {}
			for i: int in 5:
				ui._color.pressed.emit()
				colors[GameState.fishing_poles[ME].color] = true
			if colors.size() != 5 or GameState.stone != 6 or GameState.crystal_ore != 0:
				why += " Paint was not free."
		else:
			why += " No paint."
		if why == "":
			ui._start(0)
			ui.close()
			if GameState.stone != 6 or GameState._pole_steps.has(ME):
				why = "Canceled round spent stone."
			MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
			ui.open()
			ui._start(0)
			if ui._game != null or GameState.stone != 5 or GameState.fishing_poles[ME].parts.rod != 0:
				why = "Off must give Standard."
		var back := InputEventJoypadButton.new()
		back.button_index = JOY_BUTTON_B
		_tap(root, back)
		if ui.visible or blocked != RoverController.input_blocked:
			why += " Could not leave the bench."
		ui.free()
		hud.free()
		if away:
			GameSettings.toggle_phone()
		MinigameSettings.set_mode(mode)
		root.content_scale_factor = scale_before
		return why)


func test_held_fit_updates_for_both_walkers() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		GameState.new_farm()
		var why: String = ""
		for who: String in [ME, "player_2"]:
			var model := WalkerModel.new(who)
			(Engine.get_main_loop() as SceneTree).root.add_child(model)
			model.place_line(Vector3(0, 0, -4), 0.8, 1, 0)
			var loaner: Mesh = model._shaft.mesh
			GameState.fishing_poles[who] = _own(100)
			GameState.fishing_poles_changed.emit()
			var own: Mesh = model._shaft.mesh
			print("Pole triangles ", own.get_faces().size() / 3.0)
			if own == loaner or not is_equal_approx(own.get_aabb().end.y, 2.06):
				why = "No new shaft for " + who
			model.place_line(Vector3(0, 0, -4), 0.8, 1, 0, true)
			var bent: Mesh = model._shaft.mesh
			GameState.fishing_poles[who].color = "berry"
			GameState.fishing_poles_changed.emit()
			if model._shaft.mesh == bent or model._shaft.mesh == own:
				why = "Old paint on " + who
			var start: Vector3 = model._line.global_transform * (Vector3.UP * 0.5)
			if not start.is_equal_approx(model._pole.to_global(Vector3(0, 2.06, -0.32))) or not model._hands[1].global_position.is_equal_approx(model._pole.to_global(Vector3.UP * 0.23)):
				why = "Loose line or grip."
			model.free()
		GameState.fishing_poles.erase("player_2")
		return why)


func test_bench_site_and_rack_priority() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		GameState.new_farm()
		var scene: Node = preload("res://scripts/main_farm.gd").new()
		var site: Vector2 = Fishing.BENCH
		CoopWalkers.stand(ME, Vector3(site.x, 0, site.y))
		var bench: Dictionary = scene._frost_pool_target()
		var river := WestRiver.new()
		river._build_bench()
		var bounds: AABB = river._bench.get_aabb()
		var seated: bool = Vector2(bounds.size.x, bounds.size.z).is_equal_approx(RiverLook.BENCH_SIZE)
		GameState.dug[Terrain.cell_at(site) + Vector2i.RIGHT] = 1
		GameState.terrain_changed.emit()
		for foot: MeshInstance3D in river._feet:
			var at: Vector3 = river._bench.position + foot.position
			seated = seated and is_equal_approx(at.y + 0.08, Terrain.height(Vector2(at.x, at.z), GameState.dug))
		print("Bench triangles ", river._bench.mesh.get_faces().size() / 3.0)
		river.free()
		CoopWalkers.stand(ME, Vector3(Fishing.RACK.x + 1.7, 0, Fishing.RACK.y))
		var rack: Dictionary = scene._frost_pool_target()
		scene.free()
		var shore: float = INF
		var path: float = INF
		var plant: float = INF
		for places: Array in RiverLook.plant_places().values():
			for pose: Transform3D in places:
				plant = minf(plant, Vector2(pose.origin.x, pose.origin.z).distance_to(site))
		for x: int in range(-8, 9):
			for z: int in range(-4, 5):
				var at: Vector2 = site + Vector2(x, z) * 0.1
				shore = minf(shore, WestRiver.shore_m(at))
				path = minf(path, -DrawnPaths.inset_at(at))
				if RiverPumpSite.covers(at):
					return "Bench on pump site."
		print("Rod bench ", site, " minimum shore ", shore, " path ", path, " plant from center ", plant, " cell cap ", WestRiver.cap(Terrain.cell_at(site)))
		if not seated or minf(shore, path) <= 0 or plant < 1.4 or site.distance_to(Fishing.RACK) < Fishing.RACK_REACH_M + Fishing.BENCH_REACH_M:
			return "Bench clearance."
		return "" if bench.get("verb") == "Rod bench" and bench.has_all(["at", "action"]) and rack.has("rack") else "Wrong bench or rack prompt.")


func test_pending_start_close_and_load() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		GameState.new_farm()
		GameState.stone = 3
		CoopWalkers.stand(ME, Vector3(Fishing.BENCH.x, 0, Fishing.BENCH.y))
		var tree := Engine.get_main_loop() as SceneTree
		var ui := Bench.new()
		tree.root.add_child(ui)
		var remote: Callable = FarmCommands.remote
		var calls: Array[StringName] = []
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			calls.append(action)
			if action == &"pole_start":
				await tree.process_frame
			return ""
		FarmCommands.guest = true
		ui.open()
		ui._start(0)
		ui._close.pressed.emit()
		ui._reset()
		await tree.process_frame
		FarmCommands.guest = false
		FarmCommands.remote = remote
		var closed: bool = not ui.visible and ui._game == null and ui._note.text.is_empty()
		ui.free()
		return "" if closed and calls == [&"pole_start", &"pole_cancel"] else "Late start survived Close or load.")


func test_real_farm_key_at_the_bench() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var saved: Dictionary = world._saved()
	var farm: Node = await world._open_farm()
	await world._stand(Fishing.BENCH + Vector2.DOWN)
	await world._frames(4)
	var prompt: bool = farm._verb_prompt.visible and farm.verb_target().has("rod_bench")
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames()
	var opened: bool = farm._rod_bench != null and farm._rod_bench.visible
	var held: Array[String] = []
	var space: PhysicsDirectSpaceState3D = farm._rover.get_world_3d().direct_space_state
	for step: Vector2 in [Vector2.ZERO, Vector2.DOWN, Vector2.UP, Vector2.RIGHT * 1.4, Vector2.LEFT * 1.4]:
		var spot: Vector2 = Fishing.BENCH + step
		var query := PhysicsShapeQueryParameters3D.new()
		var body := CapsuleShape3D.new()
		body.radius = 0.35
		body.height = 1.0
		query.shape = body
		query.transform.origin = Vector3(spot.x, Terrain.height(spot, {}) + 0.7, spot.y)
		for hit: Dictionary in space.intersect_shape(query):
			if str(hit.collider.get_parent().name) == "RodBench":
				held.append(str(step))
	var solid: bool = held == [str(Vector2.ZERO)]
	if opened:
		world._tree().root.push_input(world._press(KEY_ESCAPE))
		await world._frames()
	var closed: bool = opened and not farm._rod_bench.visible
	world._end_farm(farm)
	world._put_back(saved)
	if not solid:
		return "The bench must stop a walker and leave room to stand: %s" % [held]
	return "" if prompt and closed else "Bench prompt, E or Escape failed."

## A bench page for one test. The body gets the page and answers why it fails.
func _at_page(body: Callable) -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		var tree := Engine.get_main_loop() as SceneTree
		var mode: int = MinigameSettings.mode()
		var remote: Callable = FarmCommands.remote
		GameState.new_farm()
		GameState.stone = 10
		GameState.crystal_ore = 1
		CoopWalkers.stand(ME, Vector3(Fishing.BENCH.x, 0, Fishing.BENCH.y))
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		var ui := Bench.new()
		tree.root.add_child(ui)
		ui.open()
		await tree.process_frame
		var why: String = await body.call(ui)
		FarmCommands.guest = false
		FarmCommands.remote = remote
		ui.free()
		await tree.process_frame
		MinigameSettings.set_mode(mode)
		return why)


func _send(event: InputEvent) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for down: bool in [true, false]:
		event.set("pressed", down)
		tree.root.push_input(event)
	await tree.process_frame


func test_every_way_out_of_a_round_is_free() -> String:
	return await _at_page(func(ui: Bench) -> String:
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_B
		for i: int in 3:
			for way: String in ["Cancel", "Esc", "B"]:
				ui._start(i)
				if ui._game == null:
					return "No round to leave."
				if not "Esc" in ui._cancel_key.text or "Esc" in ui._game.get_node("%SkipButton").text:
					return "Esc must be shown on Cancel, not on Skip."
				await (Engine.get_main_loop() as SceneTree).process_frame
				if way == "Cancel":
					var click := InputEventMouseButton.new()
					click.button_index = MOUSE_BUTTON_LEFT
					click.position = ui._cancel_key.get_global_rect().get_center()
					_tap(ui.get_window(), click)
				elif way == "Esc":
					# The key is held a moment longer: its repeats must not close the page too.
					esc.pressed = true
					ui.get_window().push_input(esc)
					esc.echo = true
					ui.get_window().push_input(esc)
					esc.echo = false
					esc.pressed = false
					ui.get_window().push_input(esc)
				else:
					await _send(pad)
				await (Engine.get_main_loop() as SceneTree).process_frame
				if GameState.stone != 10 or GameState.crystal_ore != 1 or GameState.fishing_poles.has(ME) or GameState._pole_steps.has(ME):
					return "%s in round %d cost something." % [way, i]
				if not ui.visible or not ui._book.visible or ui._game != null or not ui._close.has_focus() or ui._note.text != "Canceled. No materials used.":
					return "%s in round %d must go back to the page." % [way, i]
		await _send(esc)
		return "" if not ui.visible else "The next Esc must close the page.")


## Once the score is on show, Esc and the Cancel button keep it: the part is paid for and fitted.
func test_leaving_a_result_keeps_the_part() -> String:
	return await _at_page(func(ui: Bench) -> String:
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		for i: int in 2:
			ui._start(i)
			var game: Control = ui._game
			if game == null:
				return "No round to finish."
			var scores: Array[int] = []
			game.finished.connect(func(score: int) -> void: scores.append(score))
			game._score = 70
			game._stage = game.Stage.RESULT
			if i == 0:
				await _send(esc)
			else:
				ui._cancel_key.pressed.emit()
			for _frame: int in 3:
				await (Engine.get_main_loop() as SceneTree).process_frame
			if scores != [70] or ui._note.text == "Canceled. No materials used.":
				return "Round %d threw away its result: %s, %s" % [i, scores, ui._note.text]
			if not ui.visible or ui._game != null:
				return "Round %d must end on the bench page." % i
		return "")


## Every text the page can show keeps clear of the buttons, at both text sizes with the phone out.
func test_no_words_reach_a_button() -> String:
	return await _at_page(func(ui: Bench) -> String:
		var tree := Engine.get_main_loop() as SceneTree
		var before: float = tree.root.content_scale_factor
		var hud: FieldPhoneHUD = preload("res://ui/field_phone_hud.tscn").instantiate()
		tree.root.add_child(hud)
		var why: String = ""
		var hints: Array[String] = ["The rotary table shows how far to bend the rod.", "The mass set shows when the reel should slip.",
			"Use a gauge block to space the rings.", "A ruler reaches Fine. Find a gauge block for Reference."]
		for tool: String in ["rotary table", "mass set"]:
			for state: String in ["at the lab", "missing", "marked suspect", "due for calibration"]:
				hints.append("The %s is %s. The best fit is Good." % [tool, state])
		var notes: Array[String] = ["No reply. The host may have used the materials. Check your parts.",
			"No reply. The color may have changed. Check your pole.", "Line rings scored 100. " + Fishing.STEP_RAN_OUT,
			"Your pole is ready! Line rings scored 100. Kept Reference (100)."]
		GameState.fishing_poles[ME] = _own(100)
		for size: float in [1.0, 1.25]:
			tree.root.content_scale_factor = size
			tree.root.content_scale_factor = size * tree.root.get_visible_rect().size.x / 1024
			await tree.process_frame
			ui._refresh()
			for k: int in hints.size():
				for tip: Label in ui._tips:
					tip.text = hints[k]
				ui._note.text = notes[k % notes.size()]
				await tree.process_frame
				for label: Node in ui._book.find_children("*", "Label", true, false):
					if label.get_parent() != ui._book:
						continue
					var words := Rect2(label.position, Vector2(label.size.x, label.get_minimum_size().y))
					for key: Button in ui._keys:
						if words.intersects(Rect2(key.position, key.size)):
							why = "At %s \"%s\" reaches \"%s\"." % [size, label.text, key.text]
			for key: Button in ui._keys:
				if key.get_minimum_size().x > key.size.x + 0.5:
					why = "\"%s\" does not fit its button." % key.text
		tree.root.content_scale_factor = before
		hud.free()
		# The list above is what the farm can say.
		for part: String in Fishing.PARTS:
			if Fishing.standard(GameState, part).hint not in hints:
				why = "A hint is not checked: " + Fishing.standard(GameState, part).hint
		return why)


func _waits(ui: Bench) -> bool:
	var keys: Array[Button] = [ui._keys[0], ui._keys[1], ui._keys[2], ui._color]
	return keys.all(func(key: Button) -> bool: return key.disabled and key.text == Bench.WAITING)


func _ready_again(ui: Bench) -> bool:
	var keys: Array[Button] = [ui._keys[0], ui._keys[1], ui._keys[2], ui._color]
	return keys.all(func(key: Button) -> bool: return not key.disabled and key.text != Bench.WAITING)


signal _reply(answer: Variant)


func test_buttons_wait_for_every_answer() -> String:
	return await _at_page(func(ui: Bench) -> String:
		var tree := Engine.get_main_loop() as SceneTree
		GameState.fishing_poles[ME] = _own(60)
		ui._refresh()
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			return "" if action == &"pole_cancel" else await _reply
		FarmCommands.guest = true
		if not _ready_again(ui):
			return "The buttons start disabled."
		var fitted: Dictionary = {"ok": true, "earned": 0, "kept": 60, "completed": false, "improved": false}
		var asks: Dictionary = {"start": ui._start.bind(0), "finish": ui._finish.bind(0, 0), "color": ui._paint}
		# [what is asked, the answer, whether the page is closed and opened while it is out, words in the note]
		for row: Array in [["start", "Need 1 stone.", false, "Need 1 stone."], ["start", null, false, "The host gave no answer."],
				["finish", fitted, false, "scored"], ["finish", fitted, true, "scored"], ["finish", null, false, "No reply"], ["finish", null, true, "No reply"],
				["finish", {"ok": false, "reason": Fishing.STEP_RAN_OUT}, false, Fishing.STEP_RAN_OUT],
				["color", "", false, "Painted"], ["color", "", true, "Painted"], ["color", "No paint.", false, "No paint."],
				["color", null, false, "No reply"], ["color", null, true, "No reply"]]:
			ui._note.text = ""
			if row[0] == "finish":
				ui._finish(0, 0)
			else:
				(asks[row[0]] as Callable).call()
			if not _waits(ui):
				return "Buttons do not wait for %s." % [row]
			GameState.stone_changed.emit()
			if row[2]:
				ui.close()
				ui.open()
			if not _waits(ui) or not ui._close.has_focus():
				return "Buttons came back too soon for %s." % [row]
			_reply.emit(row[1])
			await tree.process_frame
			if not _ready_again(ui) or not row[3] in ui._note.text or ui._note.text == "Checking the bench...":
				return "After %s: %s" % [row, ui._note.text]
		# Closing gives up a start, so its late answer opens nothing.
		ui._start(0)
		ui.close()
		ui.open()
		if not _ready_again(ui):
			return "A given up start still holds the buttons."
		_reply.emit("")
		await tree.process_frame
		if ui._game != null:
			return "A given up start opened a round."
		# A reply that comes while the page is closed is told on the next visit.
		ui._finish(0, 0)
		ui.close()
		_reply.emit(null)
		await tree.process_frame
		ui.open()
		return "" if _ready_again(ui) and "No reply" in ui._note.text else "Lost the news of a closed page.")


func test_a_bought_tool_shows_at_once() -> String:
	return await _at_page(func(ui: Bench) -> String:
		GameState.owned_standards.erase("rotary_table")
		ui._refresh()
		var before: String = ui._tips[0].text
		GameState.owned_standards["rotary_table"] = 0
		GameState.get_sensor("rotary_table").cal_due_day = GameClock.get_day_index() + 20
		GameState.upgrades_changed.emit()
		return "" if "missing" in before and not "missing" in ui._tips[0].text else "The hint is old: " + ui._tips[0].text)


func test_the_bench_keeps_its_ground() -> String:
	var cell: Vector2i = Terrain.cell_at(Fishing.BENCH)
	var none: Dictionary[Vector2i, int] = {}
	if Fishing.BENCH_FOOT.get_center() != Fishing.BENCH or not Fishing.on_bench(cell) or Fishing.on_bench(cell + Vector2i.RIGHT) or Fishing.on_bench(cell + Vector2i.DOWN):
		return "Wrong ground."
	for world_seed: int in [0, 7, 99, 424242]:
		if Terrain.dig_problem(cell, none, world_seed, none) != Fishing.BENCH_REFUSAL:
			return "Could dig under the bench."
		if cell in OrePocket.cells(world_seed):
			return "An ore pocket under the bench."
		if StonePieces.problem(cell, 0, none, [], none, world_seed) != Fishing.BENCH_REFUSAL or Structures.bare_ground_problem(cell, world_seed) != Fishing.BENCH_REFUSAL:
			return "Could build on the bench."
		# The bench and a meter around it.
		var ground: Dictionary[Vector2i, bool] = {}
		SurfaceScatter._mark_footprints(ground, Fishing.landmark_footprints())
		for clear: Dictionary in [SurfaceScatter.keep_clear(world_seed, true), BigScatter.keep_clear(world_seed, true)]:
			if not clear.has_all(ground.keys()):
				return "Scatter may take the bench's ground."
		for prop: Dictionary in SurfaceScatter.props(world_seed) + BigScatter.props(world_seed):
			if cell in prop.cells:
				return "%s stands on the bench." % prop.kind
		for piece: Dictionary in MapFillNear.layout(world_seed):
			if Fishing.covers_bench(piece.at, piece.radius):
				return "%s stands on the bench." % piece.kind
	# Seed 99 rolled a survey tripod here. It is left out, and its site keeps the rest.
	var rolled: Array = MapFillNear.rolled_layout(99).filter(func(piece: Dictionary) -> bool: return Fishing.covers_bench(piece.at, piece.radius))
	if rolled.size() != 2:
		return "%d near props were rolled on the bench, not 2." % rolled.size()
	for world_seed: int in 30:
		for plant: HillDressing.Placed in HillDressing._plants_for(world_seed):
			if Vector2(plant.at.x, plant.at.z).distance_to(Fishing.BENCH) < 1.0 + plant.half_m():
				return "A plant on the bench in seed %d." % world_seed
	return "" if LayoutSweep.fixed_cells().has(cell) else "The layout sweep does not know the bench."


func test_host_size_lift_and_deadlines() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(785)
	var why: String = ""
	var rng := RandomNumberGenerator.new()
	for grade: int in [0, 60, 80, 95]:
		var pole: Dictionary = _own(grade) if grade else {"kind": "spare"}
		farm.fishing_poles[ME] = pole
		var level: int = farm.skill_level(Fishing.SKILL, ME)
		rng.seed = 785
		var size: float = Fishing.roll_size(level, rng)
		rng.seed = 785
		var bite: Dictionary = {"ok": true, "species": "tilapia", "spot": "farm_tank", "style": "steady"}
		var got: Dictionary = Fishing.reel(farm, ME, bite, 800, rng)
		var fit: Vector3i = Fishing.bonuses(pole)
		if not is_equal_approx(got.size_pos, minf(1.0, size * (1.0 + fit.z / 100.0))):
			why = "Wrong lift from the saved rings."
		for kind: String in FishingBar.STYLES:
			var bar := FishingBar.new(level, 0.5, rng, kind, false, MinigameSettings.Mode.STANDARD, fit.x, fit.y)
			bite.style = kind
			if FishingBar.deadline(bite) != (8550 if kind in ["easy", "junk", "double"] else 20550) or bar.window_time() <= 0:
				why = "Wrong limit for " + kind
	farm.free()
	return why
