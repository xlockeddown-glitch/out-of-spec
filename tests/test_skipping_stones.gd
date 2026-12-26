extends "res://tests/coop_farm.gd"

const Rules: GDScript = preload("res://scripts/world/skipping_stones.gd")
const World: GDScript = preload("res://tests/test_claim_world.gd")
const ME: String = GameState.HOST_PLAYER_ID
const EDGE := Vector2(92.0, -100.25)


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


## Counts the quest looks FarmCommands asks for, with the offers flag of each.
class CountingFarm extends "res://scripts/autoload/GameState.gd":
	var looks: Array[bool] = []

	func update_quests(present: Array[String] = [], offers: bool = true, played: Dictionary = {}) -> void:
		looks.append(offers)
		super.update_quests(present, offers, played)


func _farm(check: Callable, kind: GDScript = GameStateScript) -> String:
	var farm: GameStateScript = kind.new()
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


func test_throw_through_commands_looks_at_quests_without_offers() -> String:
	return _farm(func(farm: CountingFarm) -> String:
		var commands: Node = preload("res://scripts/autoload/FarmCommands.gd").new()
		commands.state = farm
		var result: String = _commanded(farm, commands)
		commands.free()
		return result, CountingFarm)


func _commanded(farm: CountingFarm, commands: Node) -> String:
	_stand(farm, EDGE)
	if commands.execute(ME, &"skip_stone", [0, 0, 0.6]) == "" or not farm.looks.is_empty():
		return "A refused throw must not touch quests."
	if _pocket(farm) != "" or commands.execute(ME, &"skip_stone", [0, 0, 0.6]) != "":
		return "Commands refused a good throw."
	return "" if farm.looks == [false] else "A thrown stone must look at quests once, with no new offers."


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


func _lanes(farm: Node, bank: Vector2, crossing: bool = false) -> int:
	var paths: int = 0
	for degree: int in range(0, 360, 5):
		_stand(farm, PuckerLook._on_shore(deg_to_rad(degree), 0.25))
		var path: Array[Vector2] = Rules.flight(farm, ME, 9)
		if path.is_empty():
			continue
		paths += 1
		for step: int in 41:
			var p := path[0].lerp(path[1], step / 40.0)
			if PuckerLake.shore_m(p) >= 0 or p.y > -87.9 or PuckerLook.DOCK_CLEAR.grow(0.4).has_point(p):
				return -1
			if BiomeData.segment_gap(p, Vector2(88.35, -90.7), Vector2(93.4, -91.9)) < 1.19:
				return -2
			if crossing and BiomeData.segment_gap(p, bank, bank.move_toward(PuckerLake.CENTER, 6)) < 1.8:
				return -3
			for pad: Vector3 in PuckerLook.lily_pads():
				if p.distance_to(Vector2(pad.x, pad.y)) < pad.z + 1.9:
					return -4
	return paths


func test_paths_miss_the_dock_swimmers_and_lines() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var other: String = farm.let_in_guest("friend", {}, [ME])
		var bank := Vector2(97, -99)
		var line := {"spot": Fishing.PUCKER_LAKE, "bank": bank, "t": Time.get_ticks_msec()}
		_stand(farm, bank, other)
		if not Fishing.at_spot(farm, other, Fishing.PUCKER_LAKE):
			return "The angler is not on the bank."
		var free: int = _lanes(farm, bank)
		farm._fish_bites[other] = line.duplicate()
		var live: int = _lanes(farm, bank, true)
		if free < 10 or live < 10 or live >= free:
			return "Lanes: %d free, %d with another's line (negative means a crossing)." % [free, live]
		farm._fish_bites = {ME: line.duplicate()}
		if _lanes(farm, bank) != free:
			return "Own bite blocked the thrower."
		var stale := line.duplicate()
		stale.t = Time.get_ticks_msec() - Rules.LINE_MSEC - 1000
		farm._fish_bites = {other: stale}
		if _lanes(farm, bank) != free:
			return "A stale line blocked."
		farm._fish_bites = {other: line.duplicate()}
		_stand(farm, Vector2(80, -60), other)
		if _lanes(farm, bank) != free:
			return "A line of someone who walked off blocked."
		farm._fish_bites = {"player_77": line.duplicate()}
		if _lanes(farm, bank) != free:
			return "A line of someone who left blocked."
		_stand(farm, bank, other)
		farm._fish_bites = {other: line.duplicate()}
		return "" if _lanes(farm, bank, true) == live else "A live line stopped counting.")


func test_lily_pads_are_the_drawn_ones() -> String:
	var pads := PuckerLook.lily_pads()
	if pads.size() != 7 * PuckerLook.LILIES_AT.size():
		return "Wrong pad count."
	for pad: Vector3 in pads:
		if pad.z < 0.25 or pad.z > 0.34:
			return "Pad radius %f." % pad.z
	return _farm(func(farm: GameStateScript) -> String:
		var clear: int = 0
		for degree: int in 360:
			_stand(farm, PuckerLook._on_shore(deg_to_rad(degree), 0.25))
			var path: Array[Vector2] = Rules.flight(farm, ME, 9)
			if path.is_empty():
				continue
			clear += 1
			for pad: Vector3 in pads:
				if BiomeData.segment_gap(Vector2(pad.x, pad.y), path[0], path[1]) < pad.z + 1.9:
					return "Passed over a pad at %d degrees." % degree
		return "" if clear > 0 else "Nothing clears the pads.")


func test_wherever_nine_hops_is_offered_one_to_nine_are_accepted() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var walkable: int = 0
		var offered: int = 0
		for degree: int in 360:
			for offset: float in [0.25, 0.5, 0.75]:
				var at := PuckerLook._on_shore(deg_to_rad(degree), offset)
				if at.y > Rules.NORTH_LINE_Y or PuckerLake.gap_m(at) <= 0.0 or Terrain.water_depth_m(at, true) > 0:
					continue
				_stand(farm, at)
				if not Rules.at_edge(farm, ME):
					continue
				walkable += 1
				if Rules.flight(farm, ME, 9).is_empty():
					continue
				offered += 1
				for count: int in range(1, 10):
					farm.skip_day = {"day": 0, "slots": {0: [ME]}}
					farm.skip_records = {}
					var marker: float = Rules.MIDDLE - (9 - count) * Rules.HALF_BAND / 5.0
					if Rules.hops(marker) != count or farm.skip_stone(0, 0, marker, ME) != "":
						return "%d hops refused at %d degrees, %.2f m." % [count, degree, offset]
					if not Rules.valid_day(farm.skip_day) or not Rules.valid_records(farm.skip_records) or farm.skip_records.hops != count:
						return "Bad book after %d hops at %d degrees." % [count, degree]
		print("  North shore: %d of %d walkable edge spots offer a throw." % [offered, walkable])
		return "" if walkable > 100 and offered * 3 >= walkable else "Only %d of %d spots." % [offered, walkable])


func test_every_candidate_spot_clears_fixed_scenery() -> String:
	var context := LayoutSweep.lane_context()
	var rocks := PuckerLook.stone_places()
	var reachable := LayoutSweep._reachable(context.fixed.duplicate())
	var fine: int = 0
	for k: int in 180:
		var at := PuckerLook._on_shore(deg_to_rad(2 * k), 1.1)
		if not Rules.fits(at, rocks):
			continue
		fine += 1
		if not PuckerLook.stone_fits(at, 0.45, rocks) or PuckerLake.shore_m(at) < 0.4 or Terrain.water_depth_m(at, true) > 0:
			return "Wet or occupied at %s." % at
		for person: Vector2 in PuckerLake.Opening.SAND:
			if at.distance_to(person) < 1.0:
				return "A visitor stands at %s." % at
		if not reachable.has(Terrain.cell_at(at)) and not Terrain.neighbors(Terrain.cell_at(at)).any(func(c: Vector2i) -> bool: return reachable.has(c)):
			return "No approach at %s." % at
	return "" if fine >= 12 else "Only %d spots." % fine


func test_names_survive_a_save_round_trip() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var other: String = farm.let_in_guest("friend", {}, [ME])
		var held: Array[String] = CoopSession.players
		CoopSession.players = [ME, other]
		var choice := Loadout.encode(Loadout.default_parts())
		var result: String = ""
		for name: String in ["[b]Ann\n", "ABCDEFGHIJKLMNOP", "Ann", "", "\u202EEvil"]:
			farm.set_loadout(name, choice, ME)
			farm.set_loadout("ann", choice, other)
			farm.skip_day = {"day": 0, "slots": {0: [ME]}}
			farm.skip_records = {}
			_stand(farm, EDGE)
			if farm.skip_stone(0, 0, 0.6, ME) != "":
				result = "No throw for %s." % [name.c_escape()]
				break
			var kept: String = farm.skip_records.name
			var book := farm.farm_to_dict()
			if farm.farm_from_dict(book) != "" or farm.skip_records.name != kept or kept.length() > 24 or "[" in kept or kept.strip_edges().is_empty():
				result = "Round trip lost or bent '%s' for %s." % [kept, name.c_escape()]
				break
		if result == "":
			# The holder leaves for good: the cairn stays, their row goes.
			farm.skip_records = {"name": "Gone", "hops": 5, "best": {other: 5}}
			farm.skip_day = {"day": 0, "slots": {0: [other], 1: [ME], 2: [other, 3, PuckerLake.CENTER, PuckerLake.CENTER]}}
			farm._forget_a_guest([ME])
			var book := farm.farm_to_dict()
			if farm.farm_from_dict(book) != "" or farm.skip_records.name != "Gone" or farm.skip_records.hops != 5 or not farm.skip_records.best.is_empty():
				result = "A forgotten holder broke the book."
			elif farm.skip_day.slots.keys() != [1, 2]:
				result = "Only the forgotten guest's unthrown stone goes back: %s." % [farm.skip_day.slots]
		CoopSession.players = held
		return result)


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
	# Shift held while pressing still starts the hold, and a release without it throws.
	await world._stand(EDGE)
	var shifted: InputEventKey = key.duplicate()
	shifted.shift_pressed = true
	root.push_input(shifted)
	if panel.slot != 0:
		return "Shift stopped the hold."
	panel._process(Rules.SECONDS * Rules.MIDDLE)
	var loose_end: InputEventKey = key.duplicate()
	loose_end.pressed = false
	root.push_input(loose_end)
	if GameState.skip_day.slots[0].size() != 4:
		return "A release without Shift did not throw."
	for old: Node in view._flights.get_children():
		old.free()
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_RIGHT_STICK
	var held_pad := func(slot: int) -> String:
		await world._stand(view.sites[slot])
		root.push_input(key)
		await world._frames()
		await world._stand(EDGE)
		pad.pressed = true
		root.push_input(pad)
		if panel.slot != slot:
			return "Pad could not start."
		panel._process(Rules.SECONDS * Rules.MIDDLE)
		return ""
	var started: String = await held_pad.call(2)
	if started != "":
		return started
	pad.pressed = false
	root.push_input(pad)
	if GameState.skip_day.slots[2].size() != 4:
		return "A pad release did not throw."
	for old: Node in view._flights.get_children():
		old.free()
	# An answer that never comes, or comes wrong, must not lock the beach.
	started = await held_pad.call(3)
	if started != "":
		return started
	var gate := Node.new()
	gate.add_user_signal(&"answer")
	var wait_for_it := Signal(gate, &"answer")
	var was_remote := FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		await wait_for_it
		return null
	pad.pressed = false
	root.push_input(pad)
	var hung: bool = panel._waiting
	gate.emit_signal(&"answer")
	FarmCommands.guest = false
	FarmCommands.remote = was_remote
	gate.free()
	if not hung or panel._waiting or GameState.skip_day.slots[3].size() != 1 or FarmCommands._waiting:
		return "A lost request left the beach waiting (%s, %s)." % [hung, panel._waiting]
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
	# A stone in the pocket at the south shore: one friendly hint, and no key to press.
	var south := Vector2.INF
	for degree: int in 360:
		var at := PuckerLook._on_shore(deg_to_rad(degree), 0.25)
		if at.y > Rules.NORTH_LINE_Y and PuckerLake.gap_m(at) > 0.0 and Terrain.water_depth_m(at, true) <= 0 and absf(PuckerLake.shore_m(at)) <= 1.0 \
				and view.sites.all(func(p: Vector2) -> bool: return at.distance_to(p) > Forage.REACH_M):
			south = at
			break
	if not south.is_finite():
		return "No south shore to stand on."
	await world._stand(view.sites[4])
	root.push_input(key)
	await world._frames()
	await world._stand(south)
	var hint: Dictionary = view.target()
	panel._process(0.0)
	if not hint.has("hint") or panel._caption.text != "Try the north shore" or not panel.visible:
		return "No hint at the south shore: %s." % [hint]
	var before_hint: Dictionary = GameState.skip_day.duplicate(true)
	root.push_input(key)
	if panel.slot >= 0 or before_hint != GameState.skip_day:
		return "The hint started a throw."
	return ""
