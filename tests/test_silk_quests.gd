extends "res://tests/coop_net.gd"
## Kestrel's live slings, and the three quests that need their silk (The Gossamer Link, The Larder,
## The Intrinsic Silk Standard) played from offer to reward through the game's own functions.
## No test here puts a spool in stock or a species in a tank by hand.

const HOST: String = GameState.HOST_PLAYER_ID
const GUEST: String = "player_2"
const SPINNER: String = "orbital_silk_spinner"
const WEAVER: String = "crystal_weaver"
const BUY: StringName = &"buy_kestrel_spider"
const SILK_CHECKS: Array[String] = ["relay_spool", "silk_stock", "colony_in_tolerance"]


func _with_farm(level: int, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = _flare_time()
	FarmCommands.guest = false
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(626262)
	farm.reset_credibility()
	farm.credits = 5000
	farm.crystal_ore = 20
	farm.lab_xp = farm.xp_for_level(level)
	# A well-run lab at this level: a clean audit, the FM-3 and the WD-1 bought, and every
	# standard's certificate in date.
	farm.tier1_unlocked = true
	for id: String in ["field_meter_dc", "reference_gauge"]:
		farm.buy_standard(id, HOST)
	for id: String in farm.standard_ids():
		farm.get_sensor(id).error = 0.0
		farm.get_sensor(id).cal_due_day = GameClock.get_day_index() + 60
		if farm.certificates.has(id):
			farm.certificates[id]["due_day"] = GameClock.get_day_index() + 60
	for id: String in farm.unit_ids():
		farm.get_sensor(id).cal_due_day = GameClock.get_day_index() + 60
	var out: Variant = body.call(farm, commands)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


## One hour into the first flare.
func _flare_time() -> float:
	return GameClock.elapsed_at_hour(int(DataManager.get_number(&"sensor_drift_config", "flares/first_day", 0.0)),
		DataManager.get_number(&"sensor_drift_config", "flares/start_hour", 0.0) + 1.0)


func _pass_time(farm: GameStateScript, days: float) -> void:
	GameClock.elapsed_days += days
	farm._on_time_advanced(days)
	farm._tick_molt(days)


## Calibrates the dome's climate instruments, then lets the tank molt and picks up `count` spools.
func _spin(farm: GameStateScript, commands: Node, species: String, count: int) -> String:
	for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		var record: Dictionary = farm.calibrate(id, HOST)
		if record.is_empty() or record.get("refused", false):
			return "%s must calibrate: %s." % [id, record]
	for i: int in count:
		_pass_time(farm, farm.molt_days() + 0.001)
		if not farm.is_enclosure_spool_ready(species):
			return "Spool %d of %s is not ready: %s." % [i + 1, species, farm.enclosure_text(species)]
		if commands.execute(HOST, &"collect_enclosure_spool", [species]) != true:
			return "The ready %s spool must be collected." % species
	return ""


func _refresh(farm: GameStateScript) -> void:
	var none: Array[String] = []
	farm.update_quests(none, false)


func _steps(farm: GameStateScript, quest: String) -> Array:
	return farm.quest_state.get(quest, {}).get("steps_done", [])


# --- Where the silk comes from ----------------------------------------------------

## Fails on a farm with no way to the silk: catch_species is the only way a tarantula joins the dome,
## and a tank's own spool (or the Larder's, after its quest) the only way to a species' silk.
func test_every_silk_a_quest_asks_for_has_a_spider_the_player_can_get() -> String:
	var asked: Array[String] = []
	for quest: Dictionary in QuestEngine.quests():
		for step: Dictionary in quest["steps"]:
			if str(step.get("check", "")) in SILK_CHECKS and not str(step["species"]) in asked:
				asked.append(str(step["species"]))
	if not SPINNER in asked or not WEAVER in asked:
		return "The quests should ask for both silks, got %s." % [asked]
	return _with_farm(99, func(farm: GameStateScript, commands: Node) -> String:
		for species: String in asked:
			if not StringName(species) in GameStateScript.CATCHABLE or StringName(species) in GameStateScript.NO_DOME_TANK:
				return "A quest asks for %s silk, but the dome can't keep one." % species
			if commands.execute(HOST, BUY, [species]) != "":
				return "A quest asks for %s silk, but Kestrel won't sell one: %s" % [species, commands.execute(HOST, BUY, [species])]
			var problem: String = _spin(farm, commands, species, 1)
			if problem != "" or farm.whole_spools_of(StringName(species)) != 1:
				return "The %s tank must give its own silk. %s" % [species, problem]
			GameClock.elapsed_days = _flare_time()
		return "")


func test_the_sale_rows_name_real_species_and_the_quests_own_gates() -> String:
	var rows: Array[Dictionary] = DataManager.get_records(GameState.ECONOMY_TABLE, "kestrel_spiders")
	var asked: Dictionary = { SPINNER: "gossamer_link", WEAVER: "intrinsic_silk" }
	for row: Dictionary in rows:
		var quest: String = asked.get(str(row["id"]), "")
		asked.erase(str(row["id"]))
		if not DataManager.has_record(GameState.SPECIES_TABLE, StringName(str(row["id"]))):
			return "Unknown sling: %s." % [row]
		if quest != "" and row["lab_gate"] != DataManager.get_record(&"quests", StringName(quest), "quests")["gates"]["lab_gate"]:
			return "%s must go on sale at the lab gate of %s." % [row["id"], quest]
		if float(row["price_credits"]) <= 0.0 or float(row["price_ore"]) < 0.0:
			return "A sling must cost something: %s." % [row]
	return "" if asked.is_empty() else "No sale row for %s." % [asked]


func test_the_sale_checks_flare_level_stock_and_funds_and_changes_nothing_when_refused() -> String:
	return _with_farm(47, func(farm: GameStateScript, _commands: Node) -> String:
		var credits: int = farm.credits
		var refusals: Array[String] = [farm.buy_kestrel_spider(SPINNER)]
		if not refusals[0].contains("lab level 48") or farm.kestrel_spider_note(SPINNER) != "needs lab level 48":
			return "Level 47 must be refused with the level: '%s'." % refusals[0]
		farm.lab_xp = farm.xp_for_level(48)
		if not farm.buy_kestrel_spider(WEAVER).contains("lab level 56"):
			return "The Weaver waits for level 56."
		if farm.buy_kestrel_spider("curlyhair") != "Kestrel doesn't have that." or farm.buy_kestrel_spider("") != "Kestrel doesn't have that.":
			return "Only the listed slings are for sale."
		farm.credits = farm.kestrel_spider_credits(SPINNER) - 1
		if not farm.buy_kestrel_spider(SPINNER).begins_with("Costs"):
			return "One credit short must be refused."
		farm.credits = credits
		farm.crystal_ore = 3
		if not farm.buy_kestrel_spider(SPINNER).begins_with("Costs"):
			return "One ore short must be refused."
		farm.crystal_ore = 20
		GameClock.elapsed_days += 1.0
		if farm.buy_kestrel_spider(SPINNER) != "Kestrel only comes on solar flare nights.":
			return "No flare, no Kestrel."
		GameClock.elapsed_days -= 1.0
		if farm.credits != credits or farm.crystal_ore != 20 or not farm.enclosures.is_empty() or not farm.enclosure_origins.is_empty():
			return "A refusal must change nothing."
		var price: int = farm.kestrel_spider_credits(SPINNER)
		var test_pod: int = farm.action_count(GameState.TEST_POD_KESTREL_COUNT, HOST)
		if farm.buy_kestrel_spider(SPINNER) != "" or farm.credits != credits - price or farm.crystal_ore != 16:
			return "The sale takes its credits and ore once."
		if farm.enclosure_origins.get(SPINNER) != GameState.KESTREL_ORIGIN or not farm.enclosure_text(SPINNER).contains(GameState.KESTREL_LINE):
			return "The tank must say where the spider came from: %s." % farm.enclosure_text(SPINNER)
		if farm.action_count(GameState.TEST_POD_KESTREL_COUNT, HOST) != test_pod or farm.action_count(GameState.FLARE_BUY_COUNT, HOST) != 0:
			return "A sling is not a standard: it must not finish the quests that ask for one."
		if not farm.buy_kestrel_spider(SPINNER).contains("already has its tank") or farm.credits != credits - price:
			return "Each sling is sold once."
		return "")


# --- Keeping them -----------------------------------------------------------------

func test_a_bought_spider_saves_and_an_old_save_still_loads() -> String:
	return _with_farm(56, func(farm: GameStateScript, _commands: Node) -> String:
		var old_save: Dictionary = farm.farm_to_dict()
		if farm.buy_kestrel_spider(SPINNER) != "" or farm.buy_kestrel_spider(WEAVER) != "":
			return "Setup: both slings must sell at level 56."
		_pass_time(farm, farm.molt_days() * 0.25)
		var save: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		other.local_player_id = HOST
		var problem: String = other.farm_from_dict(save)
		if problem == "" and (other.enclosures != farm.enclosures or other.enclosure_origins != farm.enclosure_origins):
			problem = "The tanks must come back as they were: %s." % [other.enclosures]
		if problem == "":
			problem = other.farm_from_dict(old_save)
			if problem == "" and (other.is_caught(SPINNER) or other.is_caught(WEAVER)):
				problem = "A save from before the slings holds none."
		if problem == "":
			for bad: Array in [[SPINNER, GameState.STATION_ORIGIN], ["cobalt_sentinel", GameState.KESTREL_ORIGIN]]:
				var forged: Dictionary = save.duplicate(true)
				(forged["enclosures"] as Dictionary)[bad[0]] = (save["enclosures"] as Dictionary)[SPINNER]
				(forged["enclosure_origins"] as Dictionary)[bad[0]] = bad[1]
				if other.farm_dict_problem(forged) == "":
					problem = "A save must not say %s came from %s." % bad
		other.free()
		return problem)


func test_a_guest_sees_buys_and_collects_through_the_host() -> String:
	return _with_farm(48, func(host: GameStateScript, commands: Node) -> String:
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		guest.local_player_id = GUEST
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(host), guest)
		if problem == "" and (guest.kestrel_spiders() != host.kestrel_spiders() or guest.kestrel_spider_problem(SPINNER) != ""
				or guest.kestrel_spider_problem(WEAVER) != host.kestrel_spider_problem(WEAVER)
				or guest.kestrel_spider_price_text(SPINNER) != host.kestrel_spider_price_text(SPINNER)):
			problem = "The guest must see the host's stock, prices and gates."
		if problem == "" and (guest.buy_kestrel_spider(SPINNER, GUEST) == "" or guest.is_caught(SPINNER)):
			problem = "A guest's own game must not sell."
		FarmCommands.guest = false
		if problem == "" and commands.problem(BUY, [SPINNER, HOST]) == "":
			problem = "The command takes one argument: who buys comes from the connection."
		if problem == "" and not str(commands.execute(GUEST, BUY, [WEAVER])).contains("lab level 56"):
			problem = "The host must hold a guest to the same gate."
		if problem == "" and commands.execute(GUEST, BUY, [SPINNER]) != "":
			problem = "The host must sell to a guest."
		if problem == "":
			problem = _spin(host, commands, SPINNER, 0)
			_pass_time(host, host.molt_days() + 0.001)
		var update: PackedByteArray = FarmSync.capture(host)
		FarmCommands.guest = true
		if problem == "":
			problem = FarmSync.update(update, guest)
		if problem == "" and (not guest.is_enclosure_spool_ready(SPINNER) or guest.credits != host.credits
				or guest.enclosure_origins.get(SPINNER) != GameState.KESTREL_ORIGIN):
			problem = "The guest must see the bought spider and its ready spool: %s." % [guest.enclosures]
		FarmCommands.guest = false
		if problem == "" and (commands.execute(GUEST, &"collect_enclosure_spool", [SPINNER]) != true or host.whole_spools_of(SPINNER) != 1):
			problem = "A guest must be able to collect the spool."
		guest.free()
		return problem)


# --- The three quests, offer to reward --------------------------------------------

func test_the_gossamer_link_can_be_finished() -> String:
	return _with_farm(48, func(farm: GameStateScript, commands: Node) -> String:
		farm.update_quests()
		if not farm.quest_state.has("gossamer_link"):
			return "The Gossamer Link must be offered at lab level 48."
		return _finish_gossamer(farm, commands))


func _finish_gossamer(farm: GameStateScript, commands: Node) -> String:
	if commands.execute(HOST, BUY, [SPINNER]) != "":
		return "Kestrel must sell the Silk-Spinner."
	var problem: String = _spin(farm, commands, SPINNER, 1)
	if problem != "":
		return problem
	if commands.execute(HOST, &"slot_spool_into_relay", []) != true:
		return "The Silk-Spinner spool must seat in the relay."
	_refresh(farm)
	if not "seat_silk" in _steps(farm, "gossamer_link"):
		return "Seating the spool must finish the first step: %s." % [_steps(farm, "gossamer_link")]
	var dish: Dictionary = farm.calibrate("relay_dish_azimuth", HOST)
	_refresh(farm)
	if not QuestEngine.is_done(farm, "gossamer_link") or not farm.gossamer_link_up():
		return "Calibrating the dish must finish the quest: %s." % [dish]
	return ""


func test_the_larder_can_be_finished() -> String:
	return _with_farm(56, func(farm: GameStateScript, commands: Node) -> String:
		farm.update_quests()
		if not farm.quest_state.has("larder"):
			return "The Larder must be offered at lab level 56."
		if commands.execute(HOST, BUY, [SPINNER]) != "":
			return "Kestrel must sell the Silk-Spinner."
		var problem: String = _spin(farm, commands, SPINNER, GameState.LARDER_COLONY_SIZE)
		if problem != "":
			return problem
		_refresh(farm)
		if not "colony" in _steps(farm, "larder") or not "tolerance" in _steps(farm, "larder"):
			return "Six spools in a dome in tolerance finish two steps: %s." % [_steps(farm, "larder")]
		if commands.execute(HOST, &"larder_crate", []) != "":
			return "Lin must seal the colony."
		# The bed references: the dome gauge, the thermometer and the hanging scale, each calibrated here.
		farm.quest_state[GameState.WILDLIFE_SURVEY_QUEST] = {  # its offer puts the scale in service
			"accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		for kinds: Array in GameState.LARDER_REFERENCE_KINDS.values():
			var record: Dictionary = farm.calibrate(kinds[0], HOST)
			if record.is_empty() or record.get("refused", false):
				return "The %s must calibrate: %s." % [kinds[0], record]
		problem = _fly_to_phobos(farm)
		if problem != "":
			return problem
		for step: Array in [[&"enter_phobos_deep", []], [&"larder_dock", []], [&"larder_wing_presence", [true]],
				[&"larder_calibrate", ["gauge"]], [&"larder_calibrate", ["thermometer"]], [&"larder_calibrate", ["scale"]],
				[&"larder_release", []]]:
			var answer: Variant = commands.execute(HOST, step[0], step[1])
			if answer is String and answer != "":
				return "%s must work: %s" % [step, answer]
		_refresh(farm)
		return "" if QuestEngine.is_done(farm, "larder") else "Releasing the colony must finish the quest: %s." % [_steps(farm, "larder")])


## The day trip as the shuttle terminal books it, in the next open window.
func _fly_to_phobos(farm: GameStateScript) -> String:
	farm.shuttle_licensed = true
	farm.park_rover(farm.rover_for(HOST), Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.05, Shuttle.TERMINAL_AT.y)))
	var answer: String = ""
	for i: int in 96:
		answer = farm.book_shuttle(Shuttle.PHOBOS, [HOST], HOST)
		if answer == "":
			return ""
		_pass_time(farm, 0.25 / 24.0)
	return "The shuttle must fly within a day: %s" % answer


func test_the_intrinsic_silk_standard_can_be_finished() -> String:
	return _with_farm(56, func(farm: GameStateScript, commands: Node) -> String:
		farm.master_audit_passed = true  # The Master Audit's own reward, tested in test_master_audit.gd
		farm.update_quests()
		if not farm.quest_state.has("intrinsic_silk"):
			return "The Intrinsic Silk Standard must be offered at lab level 56."
		# The relay may already hold a whole Silk-Spinner spool from The Gossamer Link: play that too.
		if commands.execute(HOST, BUY, [WEAVER]) != "":
			return "Kestrel must sell the Crystal Weaver."
		var problem: String = _finish_gossamer(farm, commands)
		if problem == "":
			problem = _spin(farm, commands, WEAVER, 3)
		if problem != "":
			return problem
		_refresh(farm)
		for step: String in ["seat_spinner", "crystal_silk"]:
			if not step in _steps(farm, "intrinsic_silk"):
				return "'%s' must be done: %s." % [step, _steps(farm, "intrinsic_silk")]
		# Five calibrations, each after half its interval, so each counts as interval evidence.
		var dish: DriftingSensor = farm.get_sensor("relay_dish_azimuth")
		for i: int in 5:
			_pass_time(farm, ceilf(dish.cal_interval_days / 2.0))
			farm.calibrate("relay_dish_azimuth", HOST)
		_refresh(farm)
		return "" if QuestEngine.is_done(farm, "intrinsic_silk") and farm.intrinsic_standard \
			else "Five calibrations by hand must finish the quest: %s." % [_steps(farm, "intrinsic_silk")])


# --- The shop and the dome --------------------------------------------------------

func test_the_dome_has_a_tank_for_each_sling_shown_only_once_bought() -> String:
	var held: Dictionary = GameState.enclosures.duplicate(true)
	var tree := Engine.get_main_loop() as SceneTree
	GameState.enclosures.clear()
	GameState.last_molts.clear()
	var dome: Node = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
	tree.root.add_child(dome)
	var problem: String = ""
	for row: Array in [["SilkSpinner", SPINNER], ["CrystalWeaver", WEAVER]]:
		var tank := dome.get_node_or_null("%" + row[0] + "Tank") as Terrarium
		var stand := dome.get_node_or_null("%" + row[0] + "Stand") as Node3D
		if tank == null or stand == null or tank.species_id != row[1]:
			problem = "The dome needs a %s tank on its stand." % row[1]
			break
		var click := tank.get_node("Inspect") as Clickable
		if tank.visible or stand.visible or click.enabled:
			problem = "The %s tank must be out of sight until it is bought." % row[1]
			break
		GameState.catch_species(row[1])
		if not tank.visible or not stand.visible or not click.enabled or not tank.tarantula.visible or tank.spool_pickup.visible:
			problem = "The bought %s must show in its tank, with no spool yet." % row[1]
			break
		GameState.enclosures[row[1]].merge({ "molt_progress": 1.0, "molt_stage": int(GameState.MoltStage.MOLTED) }, true)
		GameState.enclosures_changed.emit()
		if not tank.spool_pickup.visible or not tank.spool_pickup.enabled:
			problem = "The %s's ready spool must show." % row[1]
			break
	dome.free()
	GameState.enclosures = held
	GameState.enclosures_changed.emit()
	return problem
