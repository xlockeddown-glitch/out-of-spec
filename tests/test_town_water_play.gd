extends "res://tests/coop_farm.gd"

const Play := preload("res://scripts/world/town_water_play.gd")
const NET := preload("res://tests/test_claim_coop.gd")
const HOST := GameState.HOST_PLAYER_ID


func _with(check: Callable) -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(381)
	farm.walkers_node = NET.WalkersScript.new()
	farm.reset_credibility()
	var before := GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 12.0)
	var problem: String = check.call(farm)
	GameClock.elapsed_days = before
	farm.walkers_node.free()
	farm.free()
	return problem


func _stand(farm: Node, spot: Vector2, who := HOST) -> void:
	farm._walkers().stand(who, Vector3(spot.x, 0.0, spot.y))


func _age(farm: Node, who: String, id: String, seconds: float) -> void:
	farm._pastime_turns[who][id].started = Time.get_ticks_msec() - roundi(seconds * 1000.0)


func _begin(farm: Node, who: String, id: String, day: int) -> bool:
	if id == Play.SKINK:
		return farm.meet_animal(Play.WATCH, day, who) == ""
	return farm.read_dial(id, day, Play.READ_START, who).ok


func _complete(farm: Node, who: String, id: String, day: int) -> String:
	if id == Play.SKINK:
		_age(farm, who, id, Play.spec(id).seconds)
		return farm.meet_animal(id, day, who)
	var visit: int = farm._pastime_turns[who][id].visit
	if id == Play.PARCEL:
		return farm.read_dial(id, day, _solve(Play.parcel_order(farm.world_seed, day, visit)), who).line
	_age(farm, who, id, Play.gauge_seconds())
	return farm.read_dial(id, day, Play.gauge(farm.world_seed, day, visit).max(), who).line


## A full packing of these pieces as the number a player sends, or -1.
func _solve(order: Array[Array], index: int = 0, tray: Dictionary[Vector2i, int] = {}, answer: int = 0) -> int:
	if index == order.size():
		return answer
	for turns: int in 4:
		var shape := Play.piece(order[index][0], turns)
		for y: int in Play.parcel_size().y:
			for x: int in Play.parcel_size().x:
				var at := Vector2i(x, y)
				if not Play.fits(tray, shape, at):
					continue
				var next := tray.duplicate()
				for cell: Vector2i in shape:
					next[at + cell] = index
				var full := _solve(order, index + 1, next, answer | Play.placed(index, at, turns))
				if full >= 0:
					return full
	return -1


func test_every_parcel_can_be_packed_and_bad_answers_are_refused() -> String:
	for letters: String in Play.spec(Play.PARCEL).sets:
		var order: Array[Array] = []
		for letter: String in letters:
			order.append([letter, 0])
		var answer := _solve(order)
		if answer < 0 or not Play.packed(order, answer):
			return "No packing fills the box with " + letters
		if Play.packed(order, 0) or Play.packed(order, -1) or Play.packed(order, answer | 1 << 20):
			return "The host took a bad packing of " + letters
	var seen: Dictionary[String, bool] = {}
	for day: int in range(1, 20):
		var order := Play.parcel_order(381, day, 1)
		if order != Play.parcel_order(381, day, 1) or order.size() != 3 or _solve(order) < 0:
			return "The parcel deal is not steady or can't be packed."
		seen[str(order)] = true
	return "" if seen.size() > 8 else "The parcels hardly change from day to day."


func test_gauge_has_one_clear_peak_and_shows_it_long_enough() -> String:
	var row := Play.spec(Play.RIVER)
	for day: int in range(1, 40):
		var waves := Play.gauge(381, day)
		var top: int = waves.max()
		if waves != Play.gauge(381, day) or waves.size() != int(row.samples) or waves.count(top) != 1:
			return "The gauge did not show one reproducible highest wave."
		for wave: int in waves:
			if wave <= float(row.low) * 10.0 or wave > float(row.scale) * 10.0:
				return "A wave is off the scale."
			if wave != top and top - wave <= roundi(float(row.close_enough) * 10.0):
				return "A mark on another wave would count as the highest."
		var shown := 0.0
		for frame: int in int(Play.gauge_seconds() * 60.0):
			if absf(Play.water(waves, frame / 60.0) * 10.0 - top) <= float(row.close_enough) * 10.0:
				shown += 1.0 / 60.0
		if shown < 0.4:
			return "The highest wave stays up for only %.2f seconds." % shown
	if Play.gauge_seconds() < 10.0 or Play.gauge_seconds() >= float(row.seconds):
		return "The gauge does not leave time to answer."
	var wait := float(Play.spec(Play.SKINK).seconds)
	return "" if wait >= 10.0 and wait <= 40.0 else "The wait is outside the requested time."


func test_every_world_has_all_three() -> String:
	return _with(func(farm: GameStateScript) -> String:
		for world: int in [1, 42, 97, 357, 777, 2910]:
			farm.set_world_seed(world)
			for id: String in Play.IDS:
				if not PastimeSites.place(farm, id, 6).is_finite():
					return "World %d has no place for %s." % [world, id]
		return "")


func test_layout_yields_to_existing_work_without_changing_the_deal() -> String:
	return _with(func(farm: GameStateScript) -> String:
		var day := GameClock.get_day_index()
		var deal := hash(MapFillNear.dealt_layout(farm.world_seed))
		var finds := MugTrays._sites(farm.world_seed, day).duplicate()
		var stands := TownFronts.places_today(farm, day)
		for id: String in Play.IDS:
			var at := PastimeSites.place(farm, id, day)
			if not at.is_finite():
				return "There is no test site for " + id
			var foot := Rect2(at, Vector2.ZERO).grow(Play.setting("footprint_m"))
			for cell: Vector2i in StreetKit.cells(foot):
				if TownFronts.plot_at(cell) >= 0 or BiomeData.is_road_cell(cell) or CoffeeTruck.on_lane(cell):
					return "An activity stood in a plot or lane."
			for stand: Rect2 in stands:
				if stand.intersects(foot):
					return "An activity stood on an existing stand."
			var cell := Terrain.cell_at(at)
			farm.structures[cell] = {"kind": "wide_path", "rot": 0}
			var moved := PastimeSites.place(farm, id, day)
			if moved == at or not farm.structures.has(cell):
				return "An activity stood on a player's existing path."
			farm.structures.erase(cell)
		if deal != hash(MapFillNear.dealt_layout(farm.world_seed)) or finds != MugTrays._sites(farm.world_seed, day):
			return "The activities changed an existing seeded layout."
		return "")


func test_props_fit_and_have_no_collision() -> String:
	var world := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	var view := TownWaterPlayView.new()
	world.add_child(view)
	var problem := ""
	for prop: MeshInstance3D in view._props.values():
		if prop.mesh == null or prop.mesh.get_surface_count() == 0:
			problem = "An activity is missing its prop."
			break
		var box := prop.mesh.get_aabb()
		var radius := Play.setting("footprint_m")
		if maxf(absf(box.position.x), absf(box.end.x)) > radius or maxf(absf(box.position.z), absf(box.end.z)) > radius:
			problem = "A prop reached over its checked footprint."
			break
	if not view.find_children("*", "CollisionObject3D", true, false).is_empty():
		problem = "An activity added collision."
	world.free()
	return problem


func test_refusals_and_daily_reward_survive_a_save_round_trip() -> String:
	return _with(func(farm: GameStateScript) -> String:
		var day := GameClock.get_day_index()
		var river_at := PastimeSites.place(farm, Play.RIVER, day)
		var skink_at := PastimeSites.place(farm, Play.SKINK, day)
		if not river_at.is_finite() or not skink_at.is_finite():
			return "A water site could not be placed."
		_stand(farm, PastimeSites.place(farm, Play.PARCEL, day))
		if farm.read_dial(Play.PARCEL, day, 0).ok or not _begin(farm, HOST, Play.PARCEL, day):
			return "A parcel was packed before it was started, or didn't start."
		if farm.read_dial(Play.PARCEL, day, 0).ok or farm.skill_xp("trading", HOST) != 0:
			return "A badly packed parcel paid."
		if _complete(farm, HOST, Play.PARCEL, day) != Play.spec(Play.PARCEL).success or farm.skill_xp("trading", HOST) <= 0:
			return "A packed parcel did not pay."
		if farm.read_dial(Play.PARCEL, day, _solve(Play.parcel_order(farm.world_seed, day, 0))).ok:
			return "One parcel was handed in twice."
		_stand(farm, river_at + Vector2.RIGHT * 10.0)
		if _begin(farm, HOST, Play.RIVER, day):
			return "The gauge started from far away."
		_stand(farm, river_at)
		if _begin(farm, HOST, Play.RIVER, day - 1) or not _begin(farm, HOST, Play.RIVER, day):
			return "The gauge admitted yesterday or refused today."
		var peak: int = Play.gauge(farm.world_seed, day).max()
		if farm.read_dial(Play.RIVER, day, peak).ok:
			return "The gauge paid before the test run ended."
		_age(farm, HOST, Play.RIVER, Play.gauge_seconds())
		if farm.read_dial(Play.RIVER, day, peak - 6).ok:
			return "A low mark paid XP."
		if not _begin(farm, HOST, Play.RIVER, day) or _complete(farm, HOST, Play.RIVER, day) != Play.spec(Play.RIVER).success:
			return "A correct reading did not pay."
		_stand(farm, skink_at)
		if not _begin(farm, HOST, Play.SKINK, day):
			return "The skink did not start."
		_stand(farm, skink_at + Vector2.RIGHT * (Play.setting("still_m") + 0.2))
		if _complete(farm, HOST, Play.SKINK, day) != Play.spec(Play.SKINK).miss:
			return "The skink paid after the player moved."
		_stand(farm, skink_at)
		if not _begin(farm, HOST, Play.SKINK, day) or _complete(farm, HOST, Play.SKINK, day) != Play.spec(Play.SKINK).success:
			return "A quiet watch did not pay."
		var saved := {"clock": {"elapsed_days": GameClock.elapsed_days}, "farm": farm.farm_to_dict()}
		var loaded := SaveGame.from_file_bytes(SaveGame.to_file_bytes(saved), "activity test")
		if not loaded.has("data"):
			return str(loaded.get("problem", "No saved activity data."))
		farm.put_farm(loaded.data.farm)
		if not farm._pastime_turns.is_empty() or farm.gem_state[Play.KEY][HOST] != {Play.PARCEL: day, Play.RIVER: day, Play.SKINK: day}:
			return "A reload lost a paid day or kept an open turn."
		var before := farm.player_skill_xp.duplicate(true)
		for id: String in Play.PAID:
			_stand(farm, PastimeSites.place(farm, id, day))
			if not _begin(farm, HOST, id, day) or _complete(farm, HOST, id, day) != Play.spec(id).again:
				return "Practice stopped working after a reload."
		return "" if before == farm.player_skill_xp else "A replay paid a second time.")


func test_guest_can_play_alone_and_earn_again_after_the_clock_changes() -> String:
	var net := NET.new()
	return net._play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who := copy.local_player_id
		var day := GameClock.get_day_index()
		var river_at := PastimeSites.place(farm, Play.RIVER, day)
		var skink_at := PastimeSites.place(farm, Play.SKINK, day)
		if not river_at.is_finite() or not skink_at.is_finite():
			return "The guest farm has no water site."
		net._walk(who, river_at)
		var begin: Variant = net._ask(guest, &"read_dial", [Play.RIVER, day, Play.READ_START])
		if not begin is Dictionary or not begin.get("ok", false):
			return "The host refused the guest's gauge."
		_age(farm, who, Play.RIVER, Play.gauge_seconds())
		var mark: int = begin.marks.max()
		var river: Variant = net._ask(guest, &"read_dial", [Play.RIVER, day, mark])
		if not river is Dictionary or river.get("line") != Play.spec(Play.RIVER).success:
			return "The guest's reading did not pay."
		net._walk(who, skink_at)
		if net._ask(guest, &"meet_animal", [Play.WATCH, day]) != "":
			return "The guest couldn't begin the watch."
		_age(farm, who, Play.SKINK, Play.spec(Play.SKINK).seconds)
		if net._ask(guest, &"meet_animal", [Play.SKINK, day]) != Play.spec(Play.SKINK).success:
			return "The guest's watch did not pay."
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return copy.gem_state.get(Play.KEY) == farm.gem_state.get(Play.KEY)):
			return "The guest did not get the paid days."
		if farm.skill_xp("uncertainty", HOST) != 0 or farm.skill_xp("taming", HOST) != 0:
			return "The guest paid the host."
		net._walk(who, skink_at)
		if net._ask(guest, &"meet_animal", [Play.WATCH, day]) != "":
			return "The guest could not begin a replay."
		var seen: Array[bool] = []
		var signal_check := func(_day: int) -> void: seen.append(FarmCommands.guest)
		GameClock.day_started.connect(signal_check)
		GameClock.skip_to_next_morning()
		net._host_sync.send_farm()
		var today := GameClock.get_day_index()
		var followed := net._both(func() -> bool: return floori(net._days.get(guest, -1.0)) + 1 == today)
		GameClock.day_started.disconnect(signal_check)
		if today != day + 1 or not followed or true in seen:
			return "The guest did not follow the real morning without a day signal."
		if net._ask(guest, &"meet_animal", [Play.SKINK, day]) != Play.word("fresh"):
			return "The host accepted yesterday's watch."
		var spot := PastimeSites.place(farm, Play.SKINK, today)
		if not spot.is_finite():
			return "The skink had no site the next day."
		net._walk(who, spot)
		if net._ask(guest, &"meet_animal", [Play.WATCH, today]) != "":
			return "The guest couldn't begin again tomorrow."
		_age(farm, who, Play.SKINK, Play.spec(Play.SKINK).seconds)
		return "" if net._ask(guest, &"meet_animal", [Play.SKINK, today]) == Play.spec(Play.SKINK).success \
			else "Tomorrow's watch did not pay.")
