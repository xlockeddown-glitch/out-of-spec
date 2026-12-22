extends RefCounted
## Silk Fades When She Sulks: the relay's silk loses its hold while the spider that spun it is
## really too warm, cold, damp or dry, whatever the display says, and only a fresh spool brings
## the lag back down.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
const HOST: String = "player_1"
const CURLYHAIR: StringName = &"curlyhair"
const SENTINEL: StringName = &"cobalt_sentinel"
const SPINNER: StringName = &"orbital_silk_spinner"


## Runs `body` on a farm of its own whose climate is true, with the farm's phone and clock kept apart.
func _run(body: Callable) -> String:
	var saved_day: float = GameClock.elapsed_days
	var saved_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = 1.0
	FarmCommands.guest = false
	var gs: GameStateScript = _farm()
	var out: Variant = body.call(gs)
	gs.free()
	FarmCommands.guest = saved_guest
	GameClock.elapsed_days = saved_day
	return out if out is String else "The test stopped early or did not return a String."


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(5)
	gs.reset_credibility()
	_content(gs)
	return gs


func _content(gs: GameStateScript) -> void:
	for id: String in [gs.HYGROMETER_ID, gs.THERMOMETER_ID]:
		gs.owned_standards[gs.get_sensor(id).calibrated_by] = 0
		gs.get_sensor(id).error = 0.0
		gs.get_sensor(id).reference_offset = 0.0


## Really too damp for every tank, and a bad standard hides it.
func _sulk(gs: GameStateScript) -> void:
	gs.hygrometer.error = 30.0
	gs.hygrometer.reference_offset = 30.0


func _seat(gs: GameStateScript, species: StringName, damaged: bool = false) -> void:
	gs.relay_slotted = true
	gs.slotted_spool_species = species
	gs.slotted_spool_damaged = damaged
	gs.slotted_spool_fade_pct = 0.0


func _mornings(gs: GameStateScript, count: int) -> void:
	for i: int in count:
		gs._fade_relay_silk()


func _lag_is(gs: GameStateScript, want: float) -> bool:
	return is_equal_approx(gs.get_relay_lag_multiplier(), want)


func _finish_gossamer(gs: GameStateScript) -> void:
	gs.quest_state[gs.GOSSAMER_QUEST_ID] = { "steps_done": ["seat_silk", "calibrate_dish"], "done": 1 }


# --- The fade --------------------------------------------------------------------

func test_ten_mornings_of_sulking_and_content() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_seat(gs, CURLYHAIR)
		# true: she sulks that morning. The lag is 1 - 0.62 x what is left of the effect.
		var want: Array = [[false, 0.38], [true, 0.442], [true, 0.504], [false, 0.504], [false, 0.504],
			[true, 0.566], [true, 0.628], [true, 0.69], [true, 0.69], [false, 0.69]]
		for i: int in want.size():
			_content(gs)
			if want[i][0]:
				_sulk(gs)
			_mornings(gs, 1)
			if not _lag_is(gs, want[i][1]):
				return "Morning %d: expected a lag of %s, got %s." % [i + 1, want[i][1], gs.get_relay_lag_multiplier()]
		return "")


func test_silk_always_beats_no_silk_and_never_loses_more_than_half() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_sulk(gs)
		for linked: bool in [false, true]:
			if linked:
				_finish_gossamer(gs)
			for species: Dictionary in DataManager.get_records(gs.SPECIES_TABLE, ""):
				for damaged: bool in [false, true]:
					var id := StringName(str(species["id"]))
					_seat(gs, id, damaged)
					var silk: float = 1.0 - gs.get_relay_lag_multiplier()
					if linked and id == SPINNER and not damaged:
						silk = 1.0 - gs.get_relay_lag_multiplier() / 0.8  # without the link's own cut
					if id != CURLYHAIR and not gs.is_caught(String(id)):
						gs.enclosures[String(id)] = { "molt_progress": 0.0, "molt_stage": 0, "exuvia_until_day": 0 }
					for i: int in 12:
						var before: float = gs.get_relay_lag_multiplier()
						_mornings(gs, 1)
						if gs.get_relay_lag_multiplier() < before:
							return "%s: a sulk made the lag better." % id
						if gs.get_relay_lag_multiplier() >= 1.0 or 1.0 - gs.get_relay_lag_multiplier() < silk * 0.5 - 1.0e-6:
							return "%s: it lost more than half: %s of %s." % [id, 1.0 - gs.get_relay_lag_multiplier(), silk]
		_seat(gs, CURLYHAIR)
		gs.relay_slotted = false
		_mornings(gs, 3)
		return "" if gs.get_relay_lag_multiplier() == 1.0 and gs.slotted_spool_fade_pct == 0.0 and gs.relay_silk_word() == "" \
			else "An empty relay has nothing to fade.")


func test_it_goes_by_the_climate_and_not_by_the_display() -> String:
	return _run(func(gs: GameStateScript) -> String:
		for id: String in [gs.HYGROMETER_ID, gs.THERMOMETER_ID]:
			for side: float in [1.0, -1.0]:
				var sensor: DriftingSensor = gs.get_sensor(id)
				# The display right and the climate wrong.
				_content(gs)
				_seat(gs, CURLYHAIR)
				sensor.error = sensor.mpe * 1.5 * side
				sensor.reference_offset = sensor.error
				_mornings(gs, 1)
				if not is_zero_approx(sensor.observed_error) or gs.slotted_spool_fade_pct != 10.0:
					return "%s: a hidden error must fade the silk: %s." % [id, gs.slotted_spool_fade_pct]
				# The other way round: a false alarm.
				_content(gs)
				_seat(gs, CURLYHAIR)
				sensor.reference_offset = sensor.mpe * 1.5 * side
				_mornings(gs, 1)
				if sensor.get_observed_band() != DriftingSensor.Band.OUT_OF_TOLERANCE or gs.slotted_spool_fade_pct != 0.0:
					return "%s: a false alarm must not fade the silk." % id
				# At the limit she is still content.
				_content(gs)
				sensor.error = sensor.mpe * side
				_mornings(gs, 1)
				if gs.slotted_spool_fade_pct != 0.0:
					return "%s: right at the limit nothing fades." % id
		# A thermometer the farm doesn't have yet says nothing.
		_content(gs)
		gs.get_sensor(gs.THERMOMETER_ID).error = 100.0
		gs.owned_standards.erase(gs.get_sensor(gs.THERMOMETER_ID).calibrated_by)
		_mornings(gs, 1)
		return "" if gs.slotted_spool_fade_pct == 0.0 else "An instrument not in service counted.")


func test_a_tag_stops_the_reading_and_not_the_weather() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_seat(gs, CURLYHAIR)
		gs.tagged_instruments.append(gs.HYGROMETER_ID)
		if not gs.is_tagged(gs.HYGROMETER_ID):
			return "Precondition: the hygrometer is tagged."
		_mornings(gs, 1)
		if gs.slotted_spool_fade_pct != 0.0:
			return "A tag alone must not fade the silk."
		_sulk(gs)
		_mornings(gs, 1)
		return "" if gs.slotted_spool_fade_pct == 10.0 else "Under a tag the weather goes on.")


func test_the_silk_goes_by_its_own_spiders_tank() -> String:
	return _run(func(gs: GameStateScript) -> String:
		# Out for the main tank (5 % RH), and inside what the Sentinel stands (8 %).
		gs.hygrometer.error = 6.0
		for row: Array in [[SENTINEL, false, 0.0], [SENTINEL, true, 0.0], [CURLYHAIR, false, 10.0], [&"", false, 0.0]]:
			gs.enclosures.clear()
			if row[1]:
				gs.catch_species(String(row[0]))
			_seat(gs, row[0])
			_mornings(gs, 1)
			if gs.slotted_spool_fade_pct != row[2]:
				return "%s at 6 %%: expected %s, got %s." % [row, row[2], gs.slotted_spool_fade_pct]
		gs.hygrometer.error = -9.0
		_seat(gs, SENTINEL)
		gs.enclosures.clear()
		_mornings(gs, 1)
		if gs.slotted_spool_fade_pct != 0.0:
			return "A species with no tank on this farm doesn't fade."
		gs.catch_species(String(SENTINEL))
		_mornings(gs, 1)
		if gs.slotted_spool_fade_pct != 10.0:
			return "Out for the Sentinel, her silk must fade."
		# Away in the pairing tank, she isn't in hers.
		gs.pairing_state["parents"] = [String(SENTINEL), String(CURLYHAIR)]
		_mornings(gs, 1)
		_seat(gs, CURLYHAIR)
		_mornings(gs, 1)
		return "" if gs.slotted_spool_fade_pct == 0.0 else "Nobody sulks in a tank she isn't in.")


## The host's rule reads its own farm; the dome's spiders read GameState. They must agree.
func test_the_fade_and_the_sulk_agree() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var problem: String = ""
	_content(GameState)
	GameState.pairing_state["parents"] = []
	for species: StringName in [CURLYHAIR, SENTINEL, SPINNER, &"terracotta_knee", &"crystal_weaver", &"basalt_thermal_vent"]:
		var main: bool = species == GameState.dome_species_id
		if not main:
			GameState.enclosures[String(species)] = { "molt_progress": 0.0, "molt_stage": 0, "exuvia_until_day": 0 }
		_seat(GameState, species)
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			for error: float in [0.0, 0.45, 0.6, 1.0, 1.6, 2.2, 2.8, 4.2, 5.5, 7.0, 9.0]:
				for side: float in [1.0, -1.0]:
					_content(GameState)
					GameState.get_sensor(id).error = error * side
					if GameState._is_relay_spider_unwell() != SpiderMood.climate_out("" if main else String(species)):
						problem = "%s with %s off by %s: the fade and the sulk disagree." % [species, id, error * side]
	var back: String = SaveGame.restore(held)
	FarmCommands.guest = guest
	return problem if problem != "" else back


# --- The morning -------------------------------------------------------------------

func test_the_line_is_said_once_a_morning_and_gives_nothing_away() -> String:
	return _run(func(gs: GameStateScript) -> String:
		for word: String in ["hygrometer", "thermometer", "humid", "temperature", "damp", "dry", "warm", "cold", "°", "%"]:
			if gs.SILK_FADES_LINE.to_lower().contains(word):
				return "The line gives '%s' away." % word
		_seat(gs, CURLYHAIR)
		var shown: Array[int] = [0]
		gs.relay_changed.connect(func(_slotted: bool) -> void: shown[0] += 1)
		var said: Array[int] = [0]
		gs.phone_message.connect(func(line: String) -> void: said[0] += int(line.contains(gs.SILK_FADES_LINE)))
		for day: int in range(2, 11):
			GameClock.elapsed_days = float(day - 1)
			_content(gs)
			if day != 3:  # one good night
				_sulk(gs)
			said[0] = 0
			var lag: float = gs.get_relay_lag_multiplier()
			gs._on_day_started(day)
			var faded: bool = gs.get_relay_lag_multiplier() > lag
			# It fades on days 2, 4, 5, 6 and 7, and then it is at its weakest.
			if faded != (day in [2, 4, 5, 6, 7]):
				return "Day %d: faded %s." % [day, faded]
			if said[0] != int(faded) or faded and not gs.phone_log.any(func(line: Variant) -> bool: return str(line).contains(gs.SILK_FADES_LINE)):
				return "Day %d: the line was said %d times, or an audit pushed it off the phone: %s" % [day, said[0], gs.phone_log]
		return "" if shown[0] == 5 else "The relay should have changed 5 times, not %d." % shown[0])


## The audit's one-time warning calibrates on the spot. The night was bad all the same.
func test_the_night_counts_as_it_was_before_anyone_calibrates() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var day: int = int(gs._schedule("cadence_days", 5.0))
		GameClock.elapsed_days = float(day - 1)
		_seat(gs, CURLYHAIR)
		gs.hygrometer.error = 30.0
		gs._on_day_started(day)
		if not gs.audit_grace_used or gs.is_molt_paused():
			return "Precondition: the audit's warning calibrated the hygrometer."
		return "" if gs.slotted_spool_fade_pct == 10.0 else "The fade must not wait for the audit.")


# --- A fresh spool -----------------------------------------------------------------

func test_the_same_silk_fresh_takes_its_place_and_the_old_one_is_not_whole_again() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs._add_spool(CURLYHAIR)
		gs.slot_spool_into_relay(HOST)
		gs._add_spool(CURLYHAIR)
		if gs.can_slot_spool():
			return "Fresh silk has no use for the same silk."
		_sulk(gs)
		_mornings(gs, 1)
		if not gs.can_slot_spool() or not gs.slot_spool_into_relay(HOST):
			return "The same silk, fresh, must be able to replace a faded one."
		if not _lag_is(gs, 0.38) or gs.relay_silk_word() != "fresh":
			return "A fresh spool must start fresh: %s." % gs.get_relay_lag_multiplier()
		if gs.optical_silk_spools != 1 or gs.damaged_spools() != 1 or gs.whole_spools_of(CURLYHAIR) != 0:
			return "The faded one must come back damaged: %s." % gs.spool_count_text()
		_mornings(gs, 5)
		if gs.can_slot_spool() or gs.slot_spool_into_relay(HOST) or not _lag_is(gs, 0.69):
			return "The damaged one must not take the relay back."
		return "")


func test_a_better_and_a_worse_silk() -> String:
	return _run(func(gs: GameStateScript) -> String:
		# A better one replaces fresh silk, which goes back whole as before.
		_seat(gs, CURLYHAIR)
		gs._add_spool(SENTINEL)
		if not gs.slot_spool_into_relay(HOST) or gs.whole_spools_of(CURLYHAIR) != 1 or gs.damaged_spools() != 0:
			return "Fresh silk goes back into stock whole."
		# The Sentinel's 0.30 fades to 0.37, still better than Curlyhair's 0.38, and then to 0.44.
		_sulk(gs)
		gs.catch_species(String(SENTINEL))
		_mornings(gs, 1)
		if not _lag_is(gs, 0.37) or gs.can_slot_spool():
			return "A worse silk must wait while the faded one still cuts more: %s." % gs.get_relay_lag_multiplier()
		_mornings(gs, 1)
		if not _lag_is(gs, 0.44) or not gs.slot_spool_into_relay(HOST) or not _lag_is(gs, 0.38):
			return "A worse silk may replace one that has faded past it: %s." % gs.get_relay_lag_multiplier()
		return "" if gs.damaged_spools() == 1 and gs.whole_spools_of(SENTINEL) == 0 else "The faded Sentinel silk came back whole.")


func test_damaged_silk_fades_too_and_has_a_way_out() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_seat(gs, CURLYHAIR, true)
		gs._add_spool(CURLYHAIR, true)
		if gs.can_slot_spool() or gs.relay_silk_word() != "":
			return "A damaged spool still doesn't replace a damaged one, and isn't called fresh."
		_sulk(gs)
		_mornings(gs, 1)
		if gs.relay_silk_word() != "tired" or not gs.slot_spool_into_relay(HOST):
			return "A faded damaged spool may make way for a better damaged one."
		if gs.slotted_spool_fade_pct != 0.0 or not gs.slotted_spool_damaged or gs.optical_silk_spools != 0:
			return "The old damaged one is thrown away."
		gs._add_spool(CURLYHAIR)
		return "" if gs.slot_spool_into_relay(HOST) and _lag_is(gs, 0.38) else "A whole one always replaces a damaged one.")


# --- The Gossamer Link ---------------------------------------------------------------

func test_the_gossamer_link_stutters_and_stays_unlocked() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_finish_gossamer(gs)
		gs.catch_species(String(SPINNER))
		_seat(gs, SPINNER)
		_sulk(gs)
		# The silk's own 0.72 fades; the link's 20 % is whole until the link goes.
		var want: Array = [[0.224, true, "fresh"], [0.2816, true, "tired"], [0.3392, true, "tired"], [0.3968, true, "tired"],
			[0.568, false, "nearly spent"], [0.64, false, "nearly spent"], [0.64, false, "nearly spent"]]
		for row: Array in want:
			if not _lag_is(gs, row[0]) or gs.gossamer_link_up() != row[1] or gs.relay_silk_word() != row[2]:
				return "Expected %s, got %s, %s, %s." % [row, gs.get_relay_lag_multiplier(), gs.gossamer_link_up(), gs.relay_silk_word()]
			if gs.gossamer_status_text() != ("Gossamer link: up" if row[1] else "Gossamer link: stuttering"):
				return "The status must follow: %s" % gs.gossamer_status_text()
			_mornings(gs, 1)
		if not gs.gossamer_link_unlocked() or not gs.has_relay_spool(SPINNER):
			return "The link stays unlocked and the silk stays in."
		gs._add_spool(SPINNER)
		return "" if gs.slot_spool_into_relay(HOST) and gs.gossamer_link_up() and _lag_is(gs, 0.224) else "Fresh silk must bring the link back.")


# --- Saves and guests ------------------------------------------------------------------

func test_old_saves_load_fresh_and_a_half_faded_one_stays_so() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_seat(gs, CURLYHAIR)
		_sulk(gs)
		_mornings(gs, 3)
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var loaded: GameStateScript = _farm()
		var problem: String = loaded.farm_from_dict(saved)
		if problem == "" and (loaded.slotted_spool_fade_pct != 30.0 or not _lag_is(loaded, 0.566) or loaded.relay_silk_word() != "tired"):
			problem = "A half-faded spool loaded as %s." % loaded.slotted_spool_fade_pct
		saved.erase("slotted_spool_fade_pct")
		if problem == "":
			problem = loaded.farm_from_dict(saved)  # over a farm whose silk has faded
		if problem == "" and (not _lag_is(loaded, 0.38) or loaded.relay_silk_word() != "fresh"):
			problem = "An old save must load with fresh silk, not %s." % loaded.slotted_spool_fade_pct
		# A number no farm makes changes nothing past the limits.
		for bad: float in [-500.0, 500.0]:
			loaded.slotted_spool_fade_pct = bad
			if problem == "" and not _lag_is(loaded, 0.38 if bad < 0.0 else 0.69):
				problem = "%s gave a lag of %s." % [bad, loaded.get_relay_lag_multiplier()]
		loaded.free()
		return problem)


func test_host_and_guest_have_the_same_lag() -> String:
	var open: bool = SaveGame.farm_open
	var speed: float = GameClock.seconds_per_day
	var paused: bool = GameClock.paused
	var out: String = _run(func(gs: GameStateScript) -> String:
		var guest: GameStateScript = GameStateScript.new()
		var late: GameStateScript = GameStateScript.new()
		guest.build_registry()
		late.build_registry()
		var problem: String = _with_guests(gs, guest, late)
		guest.free()
		late.free()
		return problem)
	GameClock.seconds_per_day = speed
	GameClock.paused = paused
	SaveGame.farm_open = open
	return out


func _as_guest(body: Callable) -> String:
	FarmCommands.guest = true
	var problem: String = body.call()
	FarmCommands.guest = false
	return problem


func _with_guests(host: GameStateScript, guest: GameStateScript, late: GameStateScript) -> String:
	_seat(host, CURLYHAIR)
	var first: PackedByteArray = FarmSync.capture(host)
	var problem: String = _as_guest(func() -> String: return FarmSync.join(first, guest))
	if problem != "":
		return "Join: " + problem
	var shown: Array[int] = [0]
	guest.relay_changed.connect(func(_slotted: bool) -> void: shown[0] += 1)
	for day: int in range(2, 6):
		GameClock.elapsed_days = float(day - 1)
		_sulk(host)
		host._fade_relay_silk()
		var bytes: PackedByteArray = FarmSync.capture(host)
		problem = _as_guest(func() -> String:
			var why: String = FarmSync.update(bytes, guest)
			guest._fade_relay_silk()  # a guest's own morning does nothing
			return why)
		if problem != "" or guest.get_relay_lag_multiplier() != host.get_relay_lag_multiplier() or shown[0] != day - 1:
			return "Day %d: %s guest %s, host %s, shown %d times." % [day, problem,
				guest.get_relay_lag_multiplier(), host.get_relay_lag_multiplier(), shown[0]]
	var fifth: PackedByteArray = FarmSync.capture(host)
	problem = _as_guest(func() -> String: return FarmSync.join(fifth, late))
	if problem != "" or not _lag_is(late, 0.628) or late.relay_silk_word() != "nearly spent":
		return "A guest who joins on day five has %s. %s" % [late.get_relay_lag_multiplier(), problem]
	return ""


# --- What a player reads -----------------------------------------------------------------

func test_the_dome_and_the_loom_name_the_silks_state() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var guest: bool = FarmCommands.guest
	var blocked: bool = RoverController.input_blocked
	FarmCommands.guest = false
	var dome: Node = DOME.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var loom: LoomUI = dome.get_node("UI/LoomUI") as LoomUI
	GameState.quest_state.erase(GameState.GOSSAMER_QUEST_ID)
	var problem: String = ""
	for row: Array in [[true, false, 0.0, "OPTICAL SILK, FRESH", "Silk: fresh"], [true, false, 10.0, "OPTICAL SILK, TIRED", "Silk: tired"],
			[true, false, 30.0, "OPTICAL SILK, TIRED", "Silk: tired"], [true, false, 40.0, "OPTICAL SILK, NEARLY SPENT", "Silk: nearly spent"],
			[true, true, 0.0, "DAMAGED SILK", ""], [true, true, 50.0, "DAMAGED SILK, NEARLY SPENT", "Silk: nearly spent"], [false, false, 0.0, "STOCK", ""]]:
		_seat(GameState, CURLYHAIR, row[1])
		GameState.relay_slotted = row[0]
		GameState.slotted_spool_fade_pct = row[2]
		dome._refresh_status()
		loom.open()
		var status: String = loom._status_labels[GameState.rover_for(GameState.local_player_id)].text
		if not (dome.get_node("%SilkLabel") as Label).text.ends_with("RELAY: " + row[3]):
			problem = "The dome says '%s' for %s." % [(dome.get_node("%SilkLabel") as Label).text, row]
		elif row[4] == "" and status.contains("Silk:") or row[4] != "" and not status.contains(row[4]):
			problem = "The loom says '%s' for %s." % [status, row]
		loom.hide()
		if problem != "":
			break
	dome.free()
	RoverController.input_blocked = blocked
	FarmCommands.guest = guest
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back
