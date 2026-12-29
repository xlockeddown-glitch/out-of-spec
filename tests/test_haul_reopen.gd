extends RefCounted
## Saving down in a belt claim or an Outer Moons cave and going on later: the host is back at that
## depth with their cold and dose going on, or else at the hub with neither wiped. A guest who
## drops and comes back is at the hub with the dose they left with. Below on Phobos and Deimos it is
## the same: back in that deck or store, or at the hub if the farm has not opened it.

const PhobosTests := preload("res://tests/test_phobos_deep.gd")

const HOST: String = "player_1"
const GUEST: String = "player_2"
const DAY: int = 9


## Runs `body` on the live farm with the host as its player, and puts everything back.
func _live(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var before: Array = [SaveGame.open_scene, GameState.local_player_id, FarmCommands.guest, BeltClaim.local_depth, MoonCave.local_depth]
	var players: Array[String] = CoopSession.players.duplicate()
	FarmCommands.guest = false
	GameState.local_player_id = HOST
	var out: Variant = await body.call()
	CoopSession.players.assign(players)
	GameState.local_player_id = before[1]
	var back: String = SaveGame.restore(held)
	SaveGame.open_scene = before[0]
	FarmCommands.guest = before[2]
	BeltClaim.local_depth = before[3]
	MoonCave.local_depth = before[4]
	if not out is String:
		return "The test stopped early."
	return out if out != "" else back


## Puts the host down at `depth` of `haul` at 10:00, and lets `minutes` pass there.
func _down(haul: String, depth: int, minutes: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 10.0)
	GameState.player_places.clear()
	GameState.cold_since.clear()
	GameState.dose_state.clear()
	GameState._cold_kept.clear()
	GameState.shuttle_trips = { HOST: { "moon": haul, "ends_at": float(DAY + 2), "expedition": true } }
	GameState._set_place(HOST, haul, 0)
	GameState._set_place(HOST, haul, depth)
	GameClock.elapsed_days += minutes / 1440.0


## Saves, forgets where everyone is, and loads: the file's own bytes, as the title screen reads them.
func _reopen(change: Callable = Callable()) -> String:
	var data: Dictionary = bytes_to_var(var_to_bytes(SaveGame.snapshot()))
	if change.is_valid():
		change.call(data)
	BeltClaim.local_depth = 1
	MoonCave.local_depth = 1
	return SaveGame.restore(data)


func test_dawn_during_an_open_haul_does_not_refill_the_suit() -> String:
	return await _live(func() -> String:
		_down(BeltDepth.ZONE, 1, 0.0)
		GameClock.elapsed_days = float(DAY + 1)
		GameState.cold_since[HOST] = GameClock.elapsed_days - 12.0 / 1440.0
		var used := GameState.cold_of(HOST)
		var problem := _reopen()
		if problem != "":
			return problem
		return "" if used > 0.0 and GameState.depth_of(HOST) == 1 and is_equal_approx(GameState.cold_of(HOST), used) else "Dawn refilled the suit on Continue.")


func test_the_host_is_back_at_the_depth_they_saved_at() -> String:
	return await _live(func() -> String:
		for case: Array in [[BeltDepth.ZONE, BeltClaim.SCENE_PATH], [MoonDepth.ZONE, MoonCave.SCENE_PATH]]:
			var haul: String = case[0]
			_down(haul, 2, 12.0)
			var since: float = GameState.cold_since[HOST]
			var dose: float = GameState.dose_of(HOST)
			var why: String = _reopen()
			if why != "":
				return why
			if haul == MoonDepth.ZONE and dose <= 0.0:
				return "The set-up took no dose."
			if GameState.place_of(HOST) != haul or GameState.depth_of(HOST) != 2 or SaveGame.open_scene != case[1]:
				return "%s: back at %s depth %d in %s." % [haul, GameState.place_of(HOST), GameState.depth_of(HOST), SaveGame.open_scene]
			if (BeltClaim.local_depth if haul == BeltDepth.ZONE else MoonCave.local_depth) != 2:
				return "%s: the scene would build another depth." % haul
			# The scene's own arrival, then a little more time: both go on as if the game had not closed.
			GameState._set_place(HOST, haul, 2)
			if not is_equal_approx(float(GameState.cold_since.get(HOST, -1.0)), since) or not is_equal_approx(GameState.dose_of(HOST), dose):
				return "%s: cold since %s (was %s), dose %s (was %s)." % [haul, GameState.cold_since.get(HOST), since, GameState.dose_of(HOST), dose]
			GameClock.elapsed_days += 6.0 / 1440.0
			if haul == MoonDepth.ZONE and GameState.dose_of(HOST) <= dose:
				return "The dose stopped going up."
		return "")


func test_a_save_with_no_depth_or_a_wrong_one_opens_at_the_hub_with_the_dose_kept() -> String:
	return await _live(func() -> String:
		for haul: String in [BeltDepth.ZONE, MoonDepth.ZONE]:
			for bad: Variant in [null, "2", 2.5, -1, 0, 99, [2]]:
				_down(haul, 2, 0.0)
				GameState.dose_state[HOST] = [37.0, GameClock.elapsed_days]
				var why: String = _reopen(func(data: Dictionary) -> void:
					if bad == null:
						data.erase("haul_depth")
					else:
						data["haul_depth"] = bad)
				if why != "":
					return "%s with %s must load: %s" % [haul, str(bad), why]
				if GameState.depth_of(HOST) != 0 or SaveGame.open_scene != ZoneData.hub_scene(StringName(haul)):
					return "%s with %s: depth %d in %s." % [haul, str(bad), GameState.depth_of(HOST), SaveGame.open_scene]
				# The hub reports its own arrival once its scene is up: that is no climb out.
				GameState._set_place(HOST, haul, 0)
				if not is_equal_approx(GameState.dose_of(HOST), 37.0):
					return "%s with %s: the load took the dose to %s." % [haul, str(bad), GameState.dose_of(HOST)]
		# The shelter still clears it (MoonHub asks with the same report).
		GameState._set_place(HOST, MoonDepth.ZONE, 0)
		return "" if GameState.dose_of(HOST) == 0.0 else "The shelter no longer clears the dose.")


func test_a_deep_the_farm_has_not_opened_is_refused() -> String:
	return await _live(func() -> String:
		for case: Array in [[BeltDepth.ZONE, BeltDepth.FIRST_DEEP], [MoonDepth.ZONE, MoonDepth.FIRST_DEEP]]:
			_down(case[0], 1, 1.0)
			GameState.lab_xp = 0
			var why: String = _reopen(func(data: Dictionary) -> void: data["haul_depth"] = case[1])
			if why != "" or GameState.depth_of(HOST) != 0:
				return "%s: '%s', at depth %d." % [case[0], why, GameState.depth_of(HOST)]
		return "")


func test_away_from_a_haul_nothing_is_noted_and_nothing_moves() -> String:
	return await _live(func() -> String:
		GameState.shuttle_trips = {}
		GameState._set_place(HOST, ZonePresence.FARM, 0)
		if SaveGame.snapshot()["haul_depth"] != 0:
			return "The farm has no haul depth."
		var why: String = _reopen(func(data: Dictionary) -> void: data["haul_depth"] = 2)
		return why if why != "" else ("" if GameState.place_of(HOST) == ZonePresence.FARM and SaveGame.open_scene == SceneSwitcher.FARM_SCENE else "A depth with no trip moved the host."))


func test_stopping_sharing_and_saving_fold_guest_dose_and_wear_once() -> String:
	return await _live(func() -> String:
		GameState.owned_standards[GameState.get_sensor("soil_probe").calibrated_by] = 0
		for save_first: bool in [false, true]:
			_down(MoonDepth.ZONE, 1, 0.0)
			GameState.shuttle_trips[GUEST] = GameState.shuttle_trips[HOST].duplicate()
			GameState._set_place(GUEST, MoonDepth.ZONE, 1)
			GameClock.elapsed_days += 0.01
			var dose: float = GameState.dose_of(GUEST)
			var before: Dictionary = GameState.sensors_to_dict()
			var saved: Dictionary = SaveGame.snapshot().farm if save_first else {}
			var session: Node = preload("res://scripts/autoload/CoopSession.gd").new()
			session.players.assign([HOST, GUEST])
			session.leave()
			session.free()
			var after: Dictionary = GameState.sensors_to_dict()
			if dose <= 0.0 or not is_equal_approx(GameState.dose_of(GUEST), dose) or before == after:
				return "Stopping the host lost the last dose or instrument wear."
			if save_first and (not is_equal_approx(saved.dose_state[GUEST][0], dose) or saved.sensors != after):
				return "Saving before closing must include exactly the same dose and wear."
			GameState._restore_trip_on_return(GUEST)
			if not is_equal_approx(GameState.dose_of(GUEST), dose) or GameState.sensors_to_dict() != after:
				return "Returning to the hub changed the dose or wore the pack twice."
		return "")


func test_a_guest_who_drops_and_comes_back_has_the_dose_they_left_with() -> String:
	return await _live(func() -> String:
		_down(MoonDepth.ZONE, 1, 0.0)
		CoopSession.players.assign([HOST, GUEST])
		GameState.shuttle_trips[GUEST] = { "moon": MoonDepth.ZONE, "ends_at": float(DAY + 2), "expedition": true }
		GameState._set_place(GUEST, MoonDepth.ZONE, 0)
		GameState._set_place(GUEST, MoonDepth.ZONE, 1)
		GameClock.elapsed_days += 0.01
		GameState.forget_place(GUEST)
		var dose: float = GameState.dose_of(GUEST)
		GameState._restore_trip_on_return(GUEST)
		if GameState.report_place(MoonDepth.ZONE, 0, GUEST) != "":
			return "The hub's own report was refused."
		if dose <= 0.0 or not is_equal_approx(GameState.dose_of(GUEST), dose):
			return "Dropping took the dose from %s to %s." % [dose, GameState.dose_of(GUEST)]
		GameState.report_place(MoonDepth.ZONE, 0, GUEST)
		return "" if GameState.dose_of(GUEST) == 0.0 else "The shelter must still clear a guest's dose.")


# --- The decks under Phobos and the stores under Deimos ----------------------------------

## [moon, how far down, its scene, its gate, who the host counts as down there].
func _decks() -> Array:
	return [[Shuttle.PHOBOS, 1, PhobosDeep.SCENE_PATH, PhobosDepth.DEEP_GATE, "_on_phobos_deck"],
		[Shuttle.PHOBOS, 2, PhobosDeep2.SCENE_PATH, PhobosDepth.DEEP_GATE, "_on_phobos_deck"],
		[Shuttle.DEIMOS, 1, DeimosDeep.SCENE_PATH, DeimosDepth.DEEP_GATE, "_on_deimos_deck"]]


## A day trip to `moon` at 10:00, home by 12:00, with the lab's gates open (or just short of `gate`).
func _away(moon: String, short_of: String = "") -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 10.0)
	GameState.lab_gates_kept.clear()
	GameState.lab_xp = GameState.xp_for_level(60 if short_of == "" else GameState.lab_gate_level(short_of) - 1)
	GameState.shuttle_trips = { HOST: { "moon": moon, "ends_at": GameClock.elapsed_at_hour(DAY, 12.0) } }
	GameState.player_places.clear()
	GameState.leave_phobos_deep()
	GameState.leave_deimos_deep()
	GameState._set_place(HOST, moon, 0)


## What the game writes with the scene `path` on the screen, as the file holds it.
func _saved_in(path: String) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var before: Node = tree.current_scene
	var scene := Node.new()  # only its path is looked at
	scene.scene_file_path = path
	tree.root.add_child(scene)
	tree.current_scene = scene
	var data: Dictionary = bytes_to_var(var_to_bytes(SaveGame.snapshot()))
	scene.free()
	tree.current_scene = before
	return data


func test_below_on_phobos_and_deimos_the_host_is_back_in_the_same_place() -> String:
	return await _live(func() -> String:
		for case: Array in _decks():
			_away(case[0])
			var data: Dictionary = _saved_in(case[2])
			if data["haul_depth"] != case[1]:
				return "%s: saved as %s down." % [case[2], data["haul_depth"]]
			var why: String = SaveGame.restore(data)
			if why != "" or SaveGame.open_scene != case[2] or GameState.place_of(HOST) != case[0]:
				return "%s: '%s', opened %s at %s." % [case[2], why, SaveGame.open_scene, GameState.place_of(HOST)]
			# The host counts them as down there, or no find could be taken: deck 2 never says so itself.
			if not bool((GameState.get(case[4]) as Dictionary).get(HOST, false)):
				return "%s: the host is not counted as down." % case[2]
			# The trip still ends when it would have, below or not.
			GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 12.0)
			GameState._end_due_trips()
			if GameState.shuttle_trips.has(HOST) or GameState.place_of(HOST) != ZonePresence.FARM:
				return "%s: the trip's end must bring them home." % case[2]
		return "")


func test_at_the_hub_of_phobos_or_deimos_a_save_opens_the_hub() -> String:
	return await _live(func() -> String:
		for case: Array in [[Shuttle.PHOBOS, SceneSwitcher.PHOBOS_SCENE], [Shuttle.DEIMOS, SceneSwitcher.DEIMOS_SCENE]]:
			_away(case[0])
			var data: Dictionary = _saved_in(case[1])
			var why: String = SaveGame.restore(data)
			if why != "" or data["haul_depth"] != 0 or SaveGame.open_scene != case[1]:
				return "%s: '%s', %s down, opened %s." % [case[0], why, data["haul_depth"], SaveGame.open_scene]
		# A deck's scene still up once the player is home is no depth.
		GameState._set_place(HOST, ZonePresence.FARM, 0)
		return "" if _saved_in(PhobosDeep.SCENE_PATH)["haul_depth"] == 0 else "On the farm there is no depth.")


func test_a_deck_the_farm_has_not_opened_or_does_not_have_opens_the_hub() -> String:
	return await _live(func() -> String:
		for case: Array in _decks():
			var hub: String = ZoneData.hub_scene(StringName(case[0]))
			_away(case[0], case[3])
			var why: String = SaveGame.restore(_saved_in(case[2]))
			if why != "" or SaveGame.open_scene != hub or not (GameState.get(case[4]) as Dictionary).is_empty():
				return "%s, not opened yet: '%s', opened %s." % [case[2], why, SaveGame.open_scene]
			_away(case[0])
			# The first is a save from an older build: it has the scene's name but no depth.
			for bad: Variant in [null, "1", 1.0, -1, 0, 3, [1]]:
				var data: Dictionary = _saved_in(case[2])
				data["haul_depth"] = bad
				if bad == null:
					data.erase("haul_depth")
				why = SaveGame.restore(data)
				if why != "" or SaveGame.open_scene != hub or GameState.place_of(HOST) != case[0]:
					return "%s with %s: '%s', opened %s." % [case[2], str(bad), why, SaveGame.open_scene]
		return "")


func test_a_day_trip_that_is_over_opens_the_farm_from_below_too() -> String:
	return await _live(func() -> String:
		for case: Array in _decks():
			_away(case[0])
			var data: Dictionary = _saved_in(case[2])
			data["farm"]["shuttle_trips"][HOST]["ends_at"] = float(data["clock"]["elapsed_days"]) - 0.01
			var why: String = SaveGame.restore(data)
			if why != "" or SaveGame.open_scene != SceneSwitcher.FARM_SCENE or not (GameState.get(case[4]) as Dictionary).is_empty():
				return "%s: '%s', opened %s." % [case[2], why, SaveGame.open_scene]
		return "")


# --- The service tunnel, and the dust ------------------------------------------------------

func test_saved_in_the_phobos_service_tunnel_the_host_is_back_at_its_hub_end() -> String:
	return await _live(func() -> String:
		_away(Shuttle.PHOBOS)
		var data: Dictionary = _saved_in(PhobosServiceTunnel.SCENE_PATH)
		GameState.strays_caught = {}
		var spot: int = PhobosServiceTunnel.stray_indices_for_day(GameClock.get_day_index())[0]
		data["farm"]["strays_caught"] = { "day": GameClock.get_day_index(), "ids": [spot] }
		PhobosServiceTunnel.arrive_at_deep_hatch = true  # Left over from another farm.
		var why: String = SaveGame.restore(data)
		if why != "" or data["haul_depth"] != 0 or SaveGame.open_scene != PhobosServiceTunnel.SCENE_PATH or GameState.place_of(HOST) != Shuttle.PHOBOS:
			return "'%s', saved %s down, opened %s." % [why, data["haul_depth"], SaveGame.open_scene]
		if not GameState._on_phobos_deck.is_empty():
			return "The tunnel is not a station deck."
		var tunnel: PhobosServiceTunnel = await _opened()
		var at: Vector3 = tunnel.walker.position
		var gone: bool = not tunnel.stray_nodes[tunnel.stray_indices.find(spot)].visible
		tunnel.free()
		if at.distance_to(PhobosServiceTunnel.ARRIVE_AT) > 0.5:
			return "They stand at %s, not at the hub's end." % at
		if not gone:
			return "A stray caught today is back."
		# On Deimos, on the farm, or with the trip over, the tunnel's name opens nothing there.
		_away(Shuttle.DEIMOS)
		SaveGame.restore(_saved_in(PhobosServiceTunnel.SCENE_PATH))
		if SaveGame.open_scene != SceneSwitcher.DEIMOS_SCENE:
			return "On Deimos it opened %s." % SaveGame.open_scene
		data["farm"]["shuttle_trips"][HOST]["ends_at"] = float(data["clock"]["elapsed_days"]) - 0.01
		why = SaveGame.restore(data)
		return "" if why == "" and SaveGame.open_scene == SceneSwitcher.FARM_SCENE else "A trip that is over opened %s." % SaveGame.open_scene)


## The scene the save opens, up and running.
func _opened() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = (load(SaveGame.open_scene) as PackedScene).instantiate()
	tree.root.add_child(scene)
	for i: int in 3:
		await tree.process_frame
	return scene


func _wipe(moon: String, who: String = HOST) -> String:
	return GameState.wipe_phobos_dust(who) if moon == Shuttle.PHOBOS else GameState.wipe_deimos_dust(who)


func _dusty(moon: String, who: String = HOST) -> bool:
	return GameState.is_phobos_dusty(who) if moon == Shuttle.PHOBOS else GameState.is_deimos_dusty(who)


## What the first find there would pay now, taken for real.
func _paid(moon: String, depth: int) -> Array[int]:
	var day: int = GameClock.get_day_index()
	var before: int = GameState.credits
	if moon == Shuttle.DEIMOS:
		for crate: Dictionary in DeimosDepth.layout(GameState.world_seed, day)["crates"]:
			if not crate["locked"] and not crate["mislabeled"]:
				GameState.open_deimos_crate(crate["id"], day)
				return [GameState.credits - before, DeimosDepth.reward_credits(crate["kind"])]
		return []
	var layout: Dictionary = PhobosDepth.layout(GameState.world_seed, day) if depth == 1 else PhobosDepth2.layout(GameState.world_seed, day)
	var find: Dictionary = layout["finds"][0]
	PhobosTests.take_at_case(GameState, find["id"], day, GameState.local_player_id)
	return [GameState.credits - before, PhobosDepth.reward_credits(find["kind"]) if depth == 1 else PhobosDepth2.reward_credits(find["kind"])]


func test_wiped_lenses_are_still_wiped_after_a_save_below() -> String:
	return await _live(func() -> String:
		for case: Array in _decks():
			for wiped: bool in [true, false]:
				_away(case[0])
				GameState.enter_phobos_deep() if case[0] == Shuttle.PHOBOS else GameState.enter_deimos_deep()
				if wiped and _wipe(case[0]) != "":
					return "%s: the set-up could not wipe." % case[2]
				var data: Dictionary = _saved_in(case[2])
				var why: String = SaveGame.restore(data)
				if why != "" or SaveGame.open_scene != case[2]:
					return "%s: '%s', opened %s." % [case[2], why, SaveGame.open_scene]
				# The scene asks the host to let them in once more as it opens.
				var scene: Node = await _opened()
				var shown: bool = scene.get(&"dusty")
				var says: String = (scene.get(&"_hint") as Label).text
				scene.free()
				if _dusty(case[0]) == wiped or shown == wiped:
					return "%s, wiped %s: dusty is %s, and the screen says %s." % [case[2], wiped, _dusty(case[0]), shown]
				if says.begins_with("Dusty") == wiped and case[1] == 1:
					return "%s, wiped %s, and it says: %s" % [case[2], wiped, says]
				var paid: Array[int] = _paid(case[0], case[1])
				if paid.is_empty() or (paid[0] == paid[1]) != wiped:
					return "%s, wiped %s: a find paid %s." % [case[2], wiped, paid]
		return "")


func test_a_save_without_the_wipe_or_with_a_wrong_one_is_dusty_and_only_the_host_is_kept() -> String:
	return await _live(func() -> String:
		for case: Array in _decks():
			for bad: Variant in [null, "yes", 1, [true]]:
				_away(case[0])
				GameState.enter_phobos_deep() if case[0] == Shuttle.PHOBOS else GameState.enter_deimos_deep()
				_wipe(case[0])
				var data: Dictionary = _saved_in(case[2])
				if data["lens_wiped"] != true:
					return "%s: the save says %s." % [case[2], data["lens_wiped"]]
				data["lens_wiped"] = bad
				if bad == null:
					data.erase("lens_wiped")
				if SaveGame.restore(data) != "" or SaveGame.open_scene != case[2] or not _dusty(case[0]):
					return "%s with %s: opened %s, dusty %s." % [case[2], bad, SaveGame.open_scene, _dusty(case[0])]
			# A friend's wipe is not the host's.
			_away(case[0])
			GameState.shuttle_trips[GUEST] = GameState.shuttle_trips[HOST].duplicate()
			GameState._set_place(GUEST, case[0], 0)
			for who: String in [HOST, GUEST]:
				GameState.enter_phobos_deep(who) if case[0] == Shuttle.PHOBOS else GameState.enter_deimos_deep(who)
			_wipe(case[0], GUEST)
			if _dusty(case[0], GUEST) or _saved_in(case[2])["lens_wiped"]:
				return "%s: a friend's wipe was saved as the host's." % case[2]
		# At the hub there is nothing to keep.
		_away(Shuttle.PHOBOS)
		return "" if _saved_in(SceneSwitcher.PHOBOS_SCENE)["lens_wiped"] == false else "Nobody wiped at the hub.")
