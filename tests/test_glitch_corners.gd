extends "res://tests/coop_farm.gd"
## The last two jokes of the neglected lab (story act 6): Dust Turnips with corners while the
## soil probe is long overdue, and the Curlyhair's hoard of stickers. When each starts and stops,
## what Lin pays, and that neither gives away what a calibration has not found.

const PROBE: String = "soil_probe"
const HYGRO: String = "hygrometer"
const TURNIP: String = "dust_turnip"
const CELL := Vector3i(0, 0, 0)
const DAY: int = 20
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")


## `body` gets a farm of its own on day DAY at WONKY: everything owned and in date on a 4 day interval.
func _farm(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(421)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 9.0)
	_in_date(farm)
	farm.exposure_tier = 2
	var out: Variant = body.call(farm)
	farm.free()
	FarmCommands.guest = guest
	GameClock.elapsed_days = elapsed
	return out if out is String else "The test stopped early."


## The same on the game's own farm, for what draws it. Everything is put back.
func _own_farm(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var elapsed: float = GameClock.elapsed_days
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 9.0)
	_in_date(GameState)
	GameState.exposure_tier = 2
	GameState.plantings.clear()
	GameState.harvest_bin.clear()
	var out: Variant = await body.call()
	GameClock.elapsed_days = elapsed
	FarmCommands.guest = guest
	var back: String = SaveGame.restore(held)
	if back != "":
		return "The farm did not come back: %s" % back
	return out if out is String else "The test stopped early."


func _in_date(farm: Node) -> void:
	for id: String in farm.all_standard_ids():
		farm.owned_standards[id] = 0
	for id: String in farm.unit_ids() + farm.standard_ids():
		farm.get_sensor(id).cal_due_day = 1000
		farm.get_sensor(id).cal_interval_days = 4
	farm.suspect_units.clear()
	farm.at_oirm.clear()
	farm.tagged_instruments.clear()


func _overdue(farm: Node, id: String, by: int) -> void:
	farm.get_sensor(id).cal_due_day = DAY - by


func _ripe(farm: Node, cell: Vector3i = CELL, crop_id: String = TURNIP, days_off: int = 0, advance: int = 0) -> void:
	farm.tilled_cells[cell] = true
	farm.plantings[cell] = { "crop_id": crop_id, "planted_day": 1, "planted_at": 0.0, "days_grown": 99,
		"setpoint": 0.25, "out_of_band_days": days_off, "out_today": false, "advance": advance }


func _harvest(farm: Node, days_off: int = 0, advance: int = 0) -> Dictionary:
	_ripe(farm, CELL, TURNIP, days_off, advance)
	return farm.harvest_crop(CELL)


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


# --- The shape and the price ------------------------------------------------------------------

func test_corners_need_wonky_and_a_whole_interval_overdue() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		# Tier, days overdue on a 4 day interval, square?
		for row: Array in [[0, 40, false], [1, 40, false], [2, 0, false], [2, 3, false], [2, 4, true], [3, 40, true]]:
			farm.exposure_tier = row[0]
			_overdue(farm, PROBE, row[1])
			var entry: Dictionary = _harvest(farm)
			if entry.get("square", false) != row[2] or entry["in_spec"] == row[2]:
				return "Tier %d, %d d overdue: %s." % [row[0], row[1], entry]
			if entry.has("square") != row[2]:
				return "A round one carries the key too: %s." % [entry]
			if farm.crop_sale_price(entry) != (22 if row[2] else 36):
				return "Tier %d, %d d overdue sells for %d CR." % [row[0], row[1], farm.crop_sale_price(entry)]
			if (Glitches.of(farm, DAY)["corners"] == PROBE) != row[2]:
				return "Glitches.of() says %s." % [Glitches.of(farm, DAY)]
		return "")


func test_recall_tag_and_calibration() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.suspect_units[PROBE] = true
		if not _harvest(farm).get("square", false):
			return "A recalled probe leaves the turnips round."
		farm.tagged_instruments.append(PROBE)
		if _harvest(farm).has("square"):
			return "A tag does not stop it."
		farm.tagged_instruments.clear()
		farm.suspect_units.clear()
		_overdue(farm, PROBE, 40)
		_ripe(farm)
		if not Glitches.is_square(farm, CELL, DAY):
			return "The overdue probe leaves the standing one round."
		farm.calibrate(PROBE)
		if Glitches.is_square(farm, CELL, DAY) or farm.harvest_crop(CELL).has("square"):
			return "Calibrated, and the one still standing keeps its corners."
		return "")


func test_only_ready_turnips_have_corners() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_overdue(farm, PROBE, 40)
		_ripe(farm, CELL, "biscuit_reed")
		if Glitches.is_square(farm, CELL, DAY) or farm.harvest_crop(CELL).has("square"):
			return "A reed has corners."
		_ripe(farm)
		farm.plantings[CELL]["days_grown"] = 1
		if Glitches.is_square(farm, CELL, DAY) or Glitches.is_square(farm, Vector3i(5, 0, 5), DAY):
			return "A growing one, or bare soil, has corners."
		return "")


func test_the_price_sums() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.npc_moods.clear()
		var round_one: Dictionary = _harvest(farm)
		var off: Dictionary = _harvest(farm, 2)
		_overdue(farm, PROBE, 40)
		var square: Dictionary = _harvest(farm)
		var square_off: Dictionary = _harvest(farm, 2)
		var fronted: Dictionary = _harvest(farm, 0, 9)
		var prices: Array = [round_one, off, square, square_off, fronted].map(farm.crop_sale_price)
		if prices != [36, 29, 22, 22, 22]:
			return "Full, off spec, square, square with bad soil, square with an advance: %s." % [prices]
		if farm.lin_net_pays(fronted) != farm.lin_pays(fronted) - 9:
			return "The advance comes off %d CR and leaves %d." % [farm.lin_pays(fronted), farm.lin_net_pays(fronted)]
		var plain: int = farm.lin_pays(square)
		farm.player_skill_xp = { farm.local_player_id: { "agronomy": 50000000 } }
		var better: int = farm.lin_pays(square)
		if better <= plain or better != roundi(22 * farm.skill_factor("lin_price", "") / farm.npc_price_scale("lin")) or better >= farm.lin_pays(off):
			return "With Agronomy: square %d (was %d), off spec %d." % [better, plain, farm.lin_pays(off)]
		return "")


## Whatever the numbers become, neglect never pays.
func test_a_square_one_never_beats_an_off_spec_one() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var crop_id: String = str(DataManager.get_value(Glitches.TABLE, "corners/crop", ""))
		var square: int = farm.crop_sale_price({ "crop_id": crop_id, "in_spec": false, "square": true })
		var off: int = farm.crop_sale_price({ "crop_id": crop_id, "in_spec": false })
		return "" if 0 < square and square < off else "Square %d CR, off spec %d CR." % [square, off])


func test_lin_has_a_line_and_the_books_leave_it_out() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_overdue(farm, PROBE, 40)
		var before: int = farm.action_count("harvest_in_spec")
		_harvest(farm)
		if farm.action_count("harvest_in_spec") != before:
			return "A square one gives in-spec XP."
		if not farm.lin_bin_quote().contains("(square)") or farm.lin_bin_quote().contains("off spec"):
			return "The quote: %s" % farm.lin_bin_quote()
		var worth: int = farm.harvest_bin_value()
		if farm.sell_harvest_to_lin() != worth or not farm.crops_sold_in_spec.is_empty():
			return "Sold for other than %d CR, or counted in spec: %s." % [worth, farm.crops_sold_in_spec]
		var said: String = farm.phone_log.filter(func(line: String) -> bool: return line.contains("LIN: Bought"))[-1]
		if not said.contains("This turnip has corners. 1 square, paid at 60 % of the full price.") or said.contains("off spec"):
			return "Lin says: %s" % said
		_harvest(farm)
		_harvest(farm)
		farm.get_sensor(PROBE).cal_due_day = 1000
		_harvest(farm, 1)
		farm.sell_harvest_to_lin()
		said = farm.phone_log.filter(func(line: String) -> bool: return line.contains("LIN: Bought"))[-1]
		return "" if said.contains("1 off spec, paid") and said.contains("These turnips have corners.") and said.contains("2 square, paid") else "Lin says: %s" % said)


## The Thirsty Probe wants an in-spec turnip after a calibration. That calibration rounds them.
func test_the_thirsty_probe_cannot_get_stuck() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.update_quests()
		var quest: Dictionary = farm.quest_state.get("thirsty_probe", {})
		if quest.is_empty():
			return "The quest is not on offer."
		farm.calibrate(PROBE)
		farm.update_quests()
		if not "cal" in quest["steps_done"]:
			return "The calibration did no step: %s." % [quest]
		# The probe runs out again before the turnips are in.
		_overdue(farm, PROBE, 40)
		_ripe(farm, CELL)
		_ripe(farm, Vector3i(1, 0, 0))
		farm.harvest_crop(CELL)
		farm.sell_harvest_to_lin()
		farm.update_quests()
		if int(quest["done"]) >= 0:
			return "A square one finished the quest."
		farm.calibrate(PROBE)
		farm.harvest_crop(Vector3i(1, 0, 0))
		farm.sell_harvest_to_lin()
		farm.update_quests()
		return "" if int(quest["done"]) >= 0 else "Stuck: %s." % [quest])


func test_the_words_name_the_probe_and_how_long() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_ripe(farm)
		if farm.crop_status_text(CELL).contains("corners") or farm.soil_probe_card().to_lower().contains("corners"):
			return "Corners on a round one."
		_overdue(farm, PROBE, 6)
		for text: String in [farm.crop_status_text(CELL), farm.soil_probe_card(), Glitches.corners_note(farm, PROBE, DAY)]:
			if not text.contains("Soil probe: overdue 6 days") or not text.to_lower().contains("corners") or text.contains("OFF SPEC"):
				return "It reads: %s" % text
		# A green sticker over the date hides nothing.
		farm.certainty_state = CertaintyCase.begin(1)
		farm.certainty_state.stickers[PROBE] = DAY
		var under: String = farm.crop_status_text(CELL)
		farm.certainty_state = {}
		return "" if under.contains("Soil probe: overdue 6 days, under a green sticker") else "It reads: %s" % under)


func test_the_pot_takes_the_square_one_first() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.harvest_bin.assign([{ "crop_id": TURNIP, "in_spec": true }, { "crop_id": TURNIP, "in_spec": false },
			{ "crop_id": "biscuit_reed", "in_spec": false }, { "crop_id": TURNIP, "in_spec": false, "square": true }])
		if Cooking.have(farm, farm.local_player_id, TURNIP) != 3:
			return "A square one cannot be cooked."
		var left: Array = []
		for i: int in 3:
			Cooking.consume(farm, farm.local_player_id, { TURNIP: 1 })
			left.append(farm.harvest_bin.map(func(entry: Dictionary) -> String:
				return "square" if entry.get("square", false) else "round" if entry["in_spec"] else "off"))
		return "" if left == [["round", "off", "off"], ["round", "off"], ["off"]] else "Left in the bin: %s." % [left])


# --- Saves, guests and what stays hidden ---------------------------------------------------------

func test_the_bin_keeps_its_shapes_through_a_save() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_harvest(farm)
		_overdue(farm, PROBE, 40)
		_harvest(farm)
		var saved: Dictionary = farm.farm_to_dict().duplicate(true)
		farm.calibrate(PROBE)
		if not farm.harvest_bin[1].get("square", false):
			return "A calibration rounded one in the bin."
		var other: GameStateScript = GameStateScript.new()
		other._set_up_farm(1)
		var problem: String = other.farm_from_dict(saved)
		if problem == "" and other.harvest_bin != farm.harvest_bin:
			problem = "Loaded %s." % [other.harvest_bin]
		if problem == "":
			saved["harvest_bin"][1]["square"] = "yes"
			if other.farm_dict_problem(saved) == "":
				problem = "A square flag that is text loads."
			# A save from before has no such key.
			saved["harvest_bin"][1].erase("square")
			if other.farm_dict_problem(saved) != "":
				problem = "An older save is refused: %s" % other.farm_dict_problem(saved)
		other.free()
		return problem)


func test_true_error_changes_none_of_it() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.exposure_tier = 3
		var seen: Array = []
		for by: int in [-900, 40]:
			for error: float in [0.0, 25.0, -25.0]:
				_overdue(farm, PROBE, by)
				farm.get_sensor(PROBE).error = error
				farm.get_sensor(HYGRO).error = error
				var now: Dictionary = Glitches.of(farm, DAY)
				_ripe(farm)
				seen.append([now["corners"], now["hoard"], Glitches.is_square(farm, CELL, DAY), farm.crop_sale_price(farm.harvest_crop(CELL))])
		if seen[0] != seen[1] or seen[0] != seen[2] or seen[3] != seen[4] or seen[3] != seen[5]:
			return "The error shows: %s." % [seen]
		return "" if seen[0] == ["", [], false, 36] and seen[3] == [PROBE, [PROBE], true, 22] else "%s." % [seen])


func test_host_and_guest_see_the_same_cubes_and_hoard() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var theirs: GameStateScript = guest.commands.state
		var day: int = GameClock.get_day_index()
		for id: String in farm.unit_ids() + farm.standard_ids():
			farm.get_sensor(id).cal_due_day = day - 100
		farm._note_exposure(false, day)
		_ripe(farm, CELL)
		_ripe(farm, Vector3i(1, 0, 0))
		farm.harvest_crop(Vector3i(1, 0, 0))
		farm.crops_changed.emit()
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return theirs.exposure_tier == 3 and theirs.harvest_bin == farm.harvest_bin and theirs.plantings.has(CELL)):
			return "Bin here %s, there %s." % [farm.harvest_bin, theirs.harvest_bin]
		if not farm.harvest_bin[0].get("square", false) or not Glitches.is_square(farm, CELL, day) or not Glitches.is_square(theirs, CELL, day):
			return "Square on the host %s, for the guest %s." % [Glitches.is_square(farm, CELL, day), Glitches.is_square(theirs, CELL, day)]
		var hoard: Array = Glitches.of(farm, day)["hoard"]
		if hoard.size() != 2 or hoard != Glitches.of(theirs, day)["hoard"]:
			return "Hoard here %s, there %s." % [hoard, Glitches.of(theirs, day)["hoard"]]
		farm.get_sensor("gravimetric_kit").cal_due_day = 1000
		farm.calibrate(PROBE)
		if Glitches.is_square(farm, CELL, day):
			return "The host's calibration did not round its own."
		_now += 1000000
		_host_sync.tick(_now)
		return "" if _both(func() -> bool: return not Glitches.is_square(theirs, CELL, day)) else "The host's calibration leaves the guest's square.")


# --- The hoard -----------------------------------------------------------------------------------

func test_the_hoard_takes_the_worst_two_at_rogue() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_overdue(farm, HYGRO, 8)
		_overdue(farm, PROBE, 12)
		_overdue(farm, "pump_meter", 4)
		# No sticker of its can be seen anywhere, so there is none to take.
		_overdue(farm, "gravimetric_kit", 40)
		if not Glitches.of(farm, DAY)["hoard"].is_empty():
			return "WONKY already has a hoard."
		farm.exposure_tier = 3
		if Glitches.of(farm, DAY)["hoard"] != [PROBE, HYGRO]:
			return "ROGUE has %s." % [Glitches.of(farm, DAY)["hoard"]]
		if not HYGRO in Glitches.of(farm, DAY)["stickers"] or TagOut.sticker(farm, HYGRO, DAY) != "Overdue 8 days":
			return "The date stopped counting: %s." % TagOut.sticker(farm, HYGRO, DAY)
		farm.tagged_instruments.append(PROBE)
		if PROBE in Glitches.of(farm, DAY)["hoard"]:
			return "A tag does not bring it back."
		farm.get_sensor("pump_meter").cal_due_day = 1000
		farm.calibrate(HYGRO)
		return "" if Glitches.of(farm, DAY)["hoard"].is_empty() else "Calibrated, and she keeps %s." % [Glitches.of(farm, DAY)["hoard"]])


func test_what_she_says_she_has() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var none: Array[String] = []
		var one: Array[String] = [HYGRO]
		var two: Array[String] = [PROBE, "field_meter_dc"]
		var said: Array = [Glitches.hoard_note(farm, none), Glitches.hoard_note(farm, one), Glitches.hoard_note(farm, two)]
		return "" if said == ["", "She has the hygrometer's sticker. She's keeping it.",
			"She has the soil probe's and the FM-3 field meter's stickers. She's keeping them."] else "%s." % [said])


func test_a_taken_sticker_is_gone_from_its_instrument() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var models := Node3D.new()
		for node: String in ["SoilProbeModel", "HygrometerModel", "WaterCisternModel"]:
			var model := Node3D.new()
			model.name = node
			models.add_child(model)
		_root().add_child(models)
		var stickers := GlitchStickers.attach(models, models)
		_overdue(farm, HYGRO, 8)
		_overdue(farm, PROBE, 12)
		_overdue(farm, "pump_meter", 1)
		var seen: Array = []
		for tier: int in [2, 3, 2]:
			farm.exposure_tier = tier
			stickers.refresh(farm, DAY)
			var ids: Array = stickers.shown_ids()
			ids.sort()
			seen.append(ids)
		models.free()
		var all: Array = [HYGRO, "pump_meter", PROBE]
		return "" if seen == [all, ["pump_meter"], all] else "At WONKY, ROGUE and WONKY again: %s." % [seen])


func test_the_curlyhairs_tank_shows_them_and_a_look_says_whose() -> String:
	return await _own_farm(func() -> String:
		GameState.exposure_tier = 3
		_overdue(GameState, HYGRO, 40)
		var dome: Node = DOME.instantiate()
		_root().add_child(dome)
		var tank: Terrarium = dome.get_node("Terrarium")
		tank.show_hoard(GameState, DAY)
		var problem: String = ""
		var pile: Node = tank.get_node_or_null("StickerHoard")
		if pile == null or pile.get_child_count() != 1:
			problem = "The tank has no sticker in it."
		elif (dome.get_node("%SentinelTank") as Terrarium).hoard_text() != "":
			problem = "Another tank has the hoard."
		else:
			dome.call("_on_terrarium_clicked")
			dome.call("_say_mood", tank)
			var panel: Control = dome.get("_substrates")
			var said: String = str(panel.get("_description")) if panel.visible else str(dome.get("_toast_text"))
			if not said.contains("She has the hygrometer's sticker. She's keeping it."):
				problem = "A look at her says: %s" % said
		var parents: Array = GameState.pairing_state["parents"]
		GameState.pairing_state["parents"] = [String(GameState.dome_species_id)]
		if problem == "" and tank.hoard_text() != "":
			problem = "She is in the pairing tank, and her empty tank says she's keeping it."
		GameState.pairing_state["parents"] = parents
		GameState.calibrate(HYGRO)
		tank.show_hoard(GameState, DAY)
		if problem == "" and tank.hoard_text() != "":
			problem = "Calibrated, and she still has it."
		_root().remove_child(dome)
		dome.free()
		return problem)


# --- The plot --------------------------------------------------------------------------------------

func test_the_plot_draws_cubes_and_says_so_once_a_day() -> String:
	return await _own_farm(func() -> String:
		_ripe(GameState, CELL)
		_ripe(GameState, Vector3i(1, 0, 0), TURNIP, 2)
		_ripe(GameState, Vector3i(2, 0, 0), "biscuit_reed")
		var grid := FarmGrid.new()
		_root().add_child(grid)
		var told: Array[String] = []
		grid.corners_grew.connect(func(id: String) -> void: told.append(id))
		var cubes: Callable = func() -> Array:
			return grid._crop_models.keys().filter(func(cell: Vector3i) -> bool: return grid._crop_models[cell].has_node("Cube"))
		var seen: Array = []
		for by: int in [-900, 40, -900]:
			_overdue(GameState, PROBE, by)
			grid.check_corners()
			grid.check_corners()
			seen.append((cubes.call() as Array).size())
		var leaves: int = 0
		_overdue(GameState, PROBE, 40)
		grid.check_corners()
		if grid._crop_models[CELL].has_node("Leaves"):
			leaves = (grid._crop_models[CELL].get_node("Leaves") as MeshInstance3D).mesh.get_surface_count()
		grid.free()
		if seen != [0, 2, 0]:
			return "Cubes in date, overdue and in date again: %s." % [seen]
		if leaves == 0:
			return "The cube has no leaves."
		return "" if told == [PROBE] else "Said %s." % [told])


func test_a_second_look_at_the_plot_the_same_day_does_not_say_it_again() -> String:
	return await _own_farm(func() -> String:
		_ripe(GameState, CELL)
		_overdue(GameState, PROBE, 40)
		var told: Array[String] = []
		for _look: int in 2:  # The scene is built again each time the player comes back to the farm.
			var grid := FarmGrid.new()
			_root().add_child(grid)
			grid.corners_grew.connect(func(id: String) -> void: told.append(id))
			grid.check_corners()
			grid.free()
		return "" if told == [PROBE] else "Said %s." % [told])


func test_the_tool_roll_counts_them() -> String:
	return await _own_farm(func() -> String:
		GameState.harvest_bin.assign([{ "crop_id": TURNIP, "in_spec": true }, { "crop_id": TURNIP, "in_spec": false, "square": true }])
		for slot: Dictionary in ToolRollUI.slots(ToolRollUI.TAB_CROPS):
			if slot["id"] == "crop:" + TURNIP:
				return "" if slot["count"] == "2" and slot["detail"] == "1 in spec, 1 square, in the bin" else "%s." % [slot]
		return "No slot for the turnips.")
