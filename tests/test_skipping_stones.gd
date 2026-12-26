extends "res://tests/coop_farm.gd"

const Rules: GDScript = preload("res://scripts/world/skipping_stones.gd")
const World: GDScript = preload("res://tests/test_claim_world.gd")
const ME: String = GameState.HOST_PLAYER_ID
const EDGE := Vector2(98, -98.7)


func test_sixty_open_banks() -> String:
	var context := LayoutSweep.lane_context()
	var rocks := PuckerLook.stone_places()
	for day: int in 60:
		var world_seed: int = day * 743
		var sites: Array[Vector2] = Rules.for_day(world_seed, day)
		if sites.size() != 6 or sites != Rules.for_day(world_seed, day) or sites == Rules.for_day(world_seed, day + 1):
			return "Bad draw on day %d: %s." % [day, sites]
		var obstacles: Dictionary[Vector2i, String] = context.fixed.duplicate()
		for prop: Dictionary in BigScatter.props(world_seed):
			LayoutSweep._box(obstacles, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
		var reachable := LayoutSweep._reachable(obstacles)
		var seen: Array[Vector2] = []
		for at: Vector2 in sites + [Rules.CAIRN]:
			if not PuckerLook.stone_fits(at, 0.45, rocks) or PuckerLake.shore_m(at) < 0.4 or Terrain.water_depth_m(at, true) > 0:
				return "Wet or occupied at %s." % at
			if seen.any(func(p: Vector2) -> bool: return at.distance_to(p) < 1.8):
				return "Crowded at %s." % at
			for person: Vector2 in PuckerLake.Opening.SAND:
				if at.distance_to(person) < 1.0:
					return "A visitor stands at %s." % at
			if not reachable.has(Terrain.cell_at(at)) and not Terrain.neighbors(Terrain.cell_at(at)).any(func(c: Vector2i) -> bool: return reachable.has(c)):
				return "No approach at %s." % at
			seen.append(at)
	return ""


func _farm(check: Callable) -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(742)
	farm.walkers_node = WalkersScript.new()
	farm.pucker_state.mark = "q7"
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(0, 12)
	var result: Variant = check.call(farm)
	GameClock.elapsed_days = held
	farm.walkers_node.free()
	farm.free()
	return result if result is String else "Stopped early."


func _stand(farm: Node, at: Vector2, who: String = ME) -> void:
	farm.walkers_node.stand(who, Vector3(at.x, 0, at.y))


func _pocket(farm: Node, slot: int = 0, who: String = ME) -> String:
	_stand(farm, Rules.for_day(farm.world_seed, 0)[slot], who)
	var answer: String = farm.take_flat_stone(slot, 0, who)
	_stand(farm, EDGE, who)
	return answer


func test_pick_reach_and_healing() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var spot: Vector2 = Rules.for_day(742, 0)[0]
		for stage: String in ["none", "q6", "q7"]:
			farm.pucker_state.mark = stage
			_stand(farm, spot + Vector2.RIGHT * (3.51 if stage == "q7" else 0.0))
			if farm.take_flat_stone(0, 0, ME) == "" or not farm.skip_day.is_empty():
				return "Too early or too far."
		_stand(farm, spot + Vector2.RIGHT * 3.49)
		if farm.take_flat_stone(0, 1, ME) == "" or farm.take_flat_stone(-1, 0, ME) == "" or farm.take_flat_stone(0, 0, ME) != "":
			return "Wrong day, slot or reach."
		return "")


func test_edge() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		if _pocket(farm) != "":
			return "No stone."
		_stand(farm, EDGE + EDGE.direction_to(PuckerLake.CENTER) * -1.6)
		var before := farm.farm_to_dict()
		if farm.skip_stone(0, 0, 0.6, ME) == "" or before != farm.farm_to_dict():
			return "Threw from dry land within fishing reach."
		return "")


func test_one_throw() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		if _pocket(farm) != "" or _pocket(farm, 1) != "" or farm.skip_stone(0, 0, 0.6, ME) != "":
			return "First throw refused."
		var before := farm.farm_to_dict()
		if farm.skip_stone(0, 0, 0.6, ME) == "" or before != farm.farm_to_dict():
			return "Replayed a spent slot."
		return "")


func test_first_name() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var other: String = farm.let_in_guest("friend", {}, [ME])
		if _pocket(farm) != "" or _pocket(farm, 1, other) != "" or farm.skip_stone(0, 0, 0.6, ME) != "" or farm.skip_stone(1, 0, 0.6, other) != "":
			return "Missing throw."
		if farm.skip_records.name != CoopUI.player_name(ME, farm):
			return "A tie took the first name."
		if _pocket(farm, 2) != "" or farm.skip_stone(2, 0, 0.0, ME) != "" or farm.skip_records.best[ME] != 9:
			return "A poor throw erased a best."
		if farm.skill_xp("fishing", ME) != 4 or farm.skill_xp("fishing", other) != 3:
			return "A single hop must pay less than nine."
		return "" if Notebook.sections(Notebook.REGISTER, farm, other)[0].whose.contains("9 hops") else "Lost the guest's best.")


func test_band_and_refusals() -> String:
	for sample: Array in [[-2.0, 1], [0.2, 1], [0.45, 4], [0.6, 9], [0.75, 4], [2.0, 1]]:
		if Rules.hops(sample[0]) != sample[1]:
			return "Wrong hops for %s." % sample[0]
	return _farm(func(farm: GameStateScript) -> String:
		_stand(farm, EDGE)
		var fresh := farm.farm_to_dict()
		if farm.skip_stone(0, 0, 0.6, ME) == "" or fresh != farm.farm_to_dict() or _pocket(farm) != "":
			return "Empty pocket."
		for why: String in ["nan", "inf", "negative", "rover", "sour", "day"]:
			_stand(farm, EDGE)
			if why == "rover":
				farm.walkers_node.out.clear()
			farm.pucker_state.mark = "q6" if why == "sour" else "q7"
			var before := farm.farm_to_dict()
			var timing: float = {"nan": NAN, "inf": INF, "negative": -INF}.get(why, 0.6)
			if farm.skip_stone(0, int(why == "day"), timing, ME) == "" or before != farm.farm_to_dict():
				return "State changed for " + why
		return "")


func test_six_pay_less_than_ten_minutes() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		for slot: int in 6:
			if _pocket(farm, slot) != "" or farm.skip_stone(slot, 0, 0.6, ME) != "":
				return "Missing slot %d." % slot
		var paid := farm.skill_xp("fishing", ME)
		var casts := floori(600.0 / (FishingBar.ROUNDS * FishingBar.ROUND_TIME + Fishing.BITE_COOLDOWN_MSEC / 1000.0))
		var base := int(DataManager.get_record(&"skills", &"fish_pucker_lake", "xp_sources").xp)
		if paid != 18 or paid > casts * base or _pocket(farm) == "" or farm.take_flat_stone(6, 0, ME) == "":
			return "Six paid %d against %d." % [paid, casts * base]
		return "")


func test_day_zero_round_trip_bad_books_and_dawn() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		if _pocket(farm) != "" or _pocket(farm, 1) != "" or farm.skip_stone(0, 0, 0.6, ME) != "":
			return "No record."
		var book := farm.farm_to_dict()
		var old := book.duplicate(true)
		old.erase("skip_day")
		old.erase("skip_records")
		if farm.farm_from_dict(old) != "" or farm.skip_day != {} or farm.skip_records != {}:
			return "Old save inherited a stone."
		if farm.farm_from_dict(book) != "" or farm.skip_day != book.skip_day or farm.skip_records != book.skip_records:
			return "Day zero lost a record or pocket."
		for bad: Variant in [42, {"day": -1, "slots": {}}, {"day": 0, "slots": {6: [ME]}}, {"day": 0, "slots": {0: [""]}}, {"day": 0, "slots": {1: [ME, 1, EDGE, Vector2.INF]}}]:
			old.skip_day = bad
			if farm.farm_from_dict(old) == "":
				return "Bad day accepted."
		old.erase("skip_day")
		var many: Dictionary = {}
		for i: int in 66:
			many["player_%d" % (i + 1)] = 1
		for bad: Variant in [1, {"name": "a", "hops": 10, "best": {}}, {"name": "a".repeat(65), "hops": 2, "best": {}}, {"name": "a", "hops": 9, "best": many}]:
			old.skip_records = bad
			if farm.farm_from_dict(old) == "":
				return "Bad record accepted."
		GameClock.elapsed_days += 1
		if farm.farm_from_dict(book) != "" or not farm.skip_day.is_empty() or farm.skip_records.hops != 9:
			return "Dawn kept a pocket or erased the cairn."
		return "")


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return super._ask(end, action, args)


func test_two_guests_and_a_late_join() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		farm.pucker_state.mark = "q7"
		var other := _join()
		if other == null:
			return "Second guest missing."
		var who: String = guest.commands.state.local_player_id
		var rival: String = other.commands.state.local_player_id
		var sites: Array[Vector2] = Rules.for_day(farm.world_seed, 7)
		for player: String in [who, rival]:
			_walk(player, sites[0])
		var first: Variant = _ask(guest, &"take_flat_stone", [0, 7])
		var second: Variant = _ask(other, &"take_flat_stone", [0, 7])
		if first != "" or second == "":
			return "Contested slot: %s, %s, %s, %s." % [first, second, farm.skip_day, farm.pucker_state]
		_walk(who, EDGE)
		_walk(rival, EDGE)
		if _ask(other, &"skip_stone", [0, 7, 0.6]) == "" or _ask(guest, &"skip_stone", [0, 7, 0.6]) != "" or _ask(guest, &"skip_stone", [0, 7, 0.6]) == "":
			return "Wrong guest or replay."
		_walk(rival, sites[1])
		if _ask(other, &"take_flat_stone", [1, 7]) != "" or not _same(guest):
			return "Second pocket lost."
		var late := _join()
		if late == null:
			return "No late join."
		for end: Node in [guest, other, late]:
			var copy: GameStateScript = end.commands.state
			if not _both(func() -> bool: return copy.skip_day == farm.skip_day and copy.skip_records == farm.skip_records):
				return "Lost path, pocket or cairn."
			if copy.skip_day.slots[1] != [rival] or copy.skip_day.slots[0].size() != 4 or copy.skill_xp("fishing", who) != 3 or copy.skill_xp("fishing", rival) != 0:
				return "Wrong pocket, flight or pay."
		return "")


func test_paths_miss_the_dock_swimmers_and_lines() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var bank := Vector2(97, -99)
		farm._fish_bites[ME] = {"spot": Fishing.PUCKER_LAKE, "bank": bank}
		var paths: int = 0
		for degree: int in range(0, 360, 5):
			var at := PuckerLook._on_shore(deg_to_rad(degree), 0.25)
			_stand(farm, at)
			var path: Array[Vector2] = Rules.flight(farm, ME, 9)
			if path.is_empty():
				continue
			paths += 1
			for step: int in 41:
				var p := path[0].lerp(path[1], step / 40.0)
				if PuckerLake.shore_m(p) >= 0 or p.y > -87.9 or PuckerLook.DOCK_CLEAR.grow(0.4).has_point(p):
					return "Unsafe path at %s." % p
				if BiomeData.segment_gap(p, Vector2(88.35, -90.7), Vector2(93.4, -91.9)) < 1.19:
					return "Crossed the opening swim."
				if BiomeData.segment_gap(p, bank, bank.move_toward(PuckerLake.CENTER, 6)) < 1.8:
					return "Crossed a line."
		return "" if paths >= 10 else "Too few clear lanes.")


func test_beach_controls_interruptions_and_budget() -> String:
	var world: World = World.new()
	var saved := world._saved()
	var paused: bool = GameClock.paused
	var effects := GameSettings.reduced_effects()
	var scale_before := world._tree().root.content_scale_factor
	world._tree().root.content_scale_factor = GameSettings.TEXT_SIZES[-1]
	GameClock.paused = true
	GameState.pucker_state.mark = "q7"
	GameState.skip_records = {}
	GameState.skip_day = {}
	var farm: Node = await world._open_farm()
	var result: Variant = await _beach(world, farm, farm._skipping)
	world._end_farm(farm)
	world._put_back(saved)
	GameSettings.set_reduced_effects(effects)
	world._tree().root.content_scale_factor = scale_before
	GameClock.paused = paused
	return result if result is String else "Beach stopped early."


func _beach(world: World, farm: Node, panel: Control) -> String:
	var view: Node = panel.beach
	if view.cairn.visible or view.loose.visible_instance_count != 6:
		return "Wrong fresh beach."
	await world._stand(view.sites[0])
	var key := world._press(KEY_SPACE)
	var root := world._tree().root
	root.push_input(key)
	await world._frames()
	if view.loose.visible_instance_count != 5:
		return "Space missed the stone."
	await world._stand(EDGE)
	if not farm._frost_pool_chosen() or not panel.visible or not panel._caption.text.contains("Skip a stone"):
		return "Need both fishing and skipping."
	var before: Dictionary = GameState.skip_day.duplicate(true)
	for reason: String in ["load", "disconnect", "day", "rover", "stage", "timeout", "cancel"]:
		await world._stand(EDGE)
		root.push_input(key)
		if panel.slot < 0:
			return "No hold for " + reason
		match reason:
			"load": GameState.farm_loaded.emit()
			"disconnect":
				if not CoopSession.lost.is_connected(panel.cancel):
					return "Missing disconnect."
				CoopWalkers.forgotten.emit()
			"day":
				GameClock.elapsed_days += 1
				panel._process(0.0)
				GameClock.elapsed_days -= 1
			"rover":
				CoopWalkers.out.erase(ME)
				panel._process(0.0)
			"stage":
				GameState.pucker_state.mark = "q6"
				GameState.pucker_changed.emit()
				if view.loose.visible_instance_count or panel.visible:
					return "Stones on sour water."
				GameState.pucker_state.mark = "q7"
				GameState.farm_loaded.emit()
			"timeout": panel._process(5.0)
			"cancel": root.push_input(world._press(KEY_ESCAPE))
		var release: InputEventKey = key.duplicate()
		release.pressed = false
		root.push_input(release)
		if panel.slot >= 0 or before != GameState.skip_day:
			return "Interruption spent the stone: " + reason
	await world._stand(EDGE)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_RIGHT_STICK
	pad.pressed = true
	root.push_input(pad)
	if panel.slot < 0:
		return "Pad could not start."
	panel.cancel()
	await world._frames()
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = panel.get_global_rect().get_center()
	mouse.pressed = true
	root.push_input(mouse, true)
	panel._process(Rules.SECONDS * Rules.MIDDLE)
	if panel.slot < 0 or panel._caption.size.x > panel.size.x or not panel.world.clear_rect().encloses(panel.get_rect()):
		return "Mouse or text layout failed at slot %d, %s in %s." % [panel.slot, panel._caption.size, panel.get_rect()]
	mouse.pressed = false
	root.push_input(mouse, true)
	if not view.cairn.visible or GameState.skip_records.get("hops") != 9 or view._flights.get_child_count() != 1:
		return "Release did not show nine."
	var flight: Node3D = view._flights.get_child(0)
	for reduced: bool in [false, true]:
		GameSettings.set_reduced_effects(reduced)
		var n := flight.get_child_count()
		view._splash(flight, flight.get_child(1), flight.get_child(0).position, 0)
		if flight.get_child_count() - n != (1 if reduced else 2):
			return "Wrong number of rings."
	var triangles: int = 0
	for pair: Array in [[view.loose.mesh, 6], [view.cairn.mesh, 1], [flight.get_child(2).mesh, 24]]:
		var mesh: Mesh = pair[0]
		if mesh.get_surface_count() != 1:
			return "Split surface."
		triangles += mesh.get_faces().size() / 3 * int(pair[1])
	print("  Six stones, nine on the cairn and 24 rings: %d triangles." % triangles)
	if triangles > 4000:
		return "Over budget."
	await world._stand(Vector2(91.25, -82.7))
	if farm.verb_target().get("npc") != PuckerCase.NPC or view.target().get("verb") != "Look at cairn":
		return "Lost Odile."
	var spot: Vector2 = view.sites[1] + view.sites[1].direction_to(PuckerLake.CENTER) * -2
	await world._stand(spot)
	var prop := Inspectable.new()
	prop.prop_id = "crate"
	view.add_child(prop)
	prop.global_position = PuckerLook.on_ground(spot)
	var beside: bool = farm.verb_target().get("prop") == prop and not view.target().is_empty()
	prop.free()
	if not beside:
		return "Lost the prop beside the stone."
	await world._park(farm, spot + PuckerLake.CENTER.direction_to(spot) * 3.5)
	for i: int in 2:
		await world._tree().physics_frame
	if farm.verb_target().get("action") != &"get_out_in" or view.target().is_empty():
		return "Lost the rover beside the stone: %s, %s." % [farm.verb_target(), view.target()]
	return ""
