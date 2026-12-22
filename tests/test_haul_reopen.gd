extends RefCounted
## Saving down in a belt claim or an Outer Moons cave and going on later: the host is back at that
## depth with their cold and dose going on, or else at the hub with neither wiped. A guest who
## drops and comes back is at the hub with the dose they left with.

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
	var out: Variant = body.call()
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


func test_the_host_is_back_at_the_depth_they_saved_at() -> String:
	return _live(func() -> String:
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
	return _live(func() -> String:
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
	return _live(func() -> String:
		for case: Array in [[BeltDepth.ZONE, BeltDepth.FIRST_DEEP], [MoonDepth.ZONE, MoonDepth.FIRST_DEEP]]:
			_down(case[0], 1, 1.0)
			GameState.lab_xp = 0
			var why: String = _reopen(func(data: Dictionary) -> void: data["haul_depth"] = case[1])
			if why != "" or GameState.depth_of(HOST) != 0:
				return "%s: '%s', at depth %d." % [case[0], why, GameState.depth_of(HOST)]
		return "")


func test_away_from_a_haul_nothing_is_noted_and_nothing_moves() -> String:
	return _live(func() -> String:
		GameState.shuttle_trips = {}
		GameState._set_place(HOST, ZonePresence.FARM, 0)
		if SaveGame.snapshot()["haul_depth"] != 0:
			return "The farm has no haul depth."
		var why: String = _reopen(func(data: Dictionary) -> void: data["haul_depth"] = 2)
		return why if why != "" else ("" if GameState.place_of(HOST) == ZonePresence.FARM and SaveGame.open_scene == SceneSwitcher.FARM_SCENE else "A depth with no trip moved the host."))


func test_a_guest_who_drops_and_comes_back_has_the_dose_they_left_with() -> String:
	return _live(func() -> String:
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
