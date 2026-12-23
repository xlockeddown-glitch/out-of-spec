extends "res://tests/coop_net.gd"
## Slice 506, a sweep of small fixes: money reads CR, the waiting text comes from its constant,
## an unanswered sale says it may have gone through, the guide's build row names house pieces,
## a hub report sent twice keeps a carried dose, and the first audit has an arrow.

const Pet: GDScript = preload("res://tests/test_pets.gd")
const Guided: GDScript = preload("res://tests/test_quest_guide.gd")
const HOST: String = "player_1"
const HUB: String = Shuttle.OUTER_MOONS
const AMOUNTS: Array[int] = [12345, 123456]
const DOSE: float = 40.0


# --- Money -------------------------------------------------------------------------

func _files(folder: String, ending: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(ending):
			found.append(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		found.append_array(_files(folder.path_join(inner), ending))
	return found


func test_no_number_is_followed_by_the_word_credits() -> String:
	var wrong: RegEx = RegEx.create_from_string("%[ds] credits?\\b")
	var scripts: Array[String] = _files("res://scripts", ".gd")
	var data: Array[String] = _files("res://data", ".json")
	if scripts.size() < 100 or data.size() < 10:
		return "The scan found too few files: %d scripts, %d tables." % [scripts.size(), data.size()]
	var bad: Array[String] = []
	for path: String in scripts + data:
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			if wrong.search(lines[i]) != null:
				bad.append("%s:%d" % [path, i + 1])
	return "" if bad.is_empty() else "Money after a number reads CR: %s" % ", ".join(bad)


## Runs `check` while that record's `field` is `amount`, and puts the shipped table back.
func _at_amount(table: StringName, list: String, id: String, field: String, amount: int, check: Callable) -> String:
	var records: Dictionary = DataManager._records[table]
	var shipped: Dictionary = records[list]
	var dear: Dictionary = shipped.duplicate()
	dear[StringName(id)] = (shipped[StringName(id)] as Dictionary).duplicate(true)
	dear[StringName(id)][field] = amount
	records[list] = dear
	var problem: Variant = check.call()
	records[list] = shipped
	return problem if problem is String else "The check stopped early."


## "" if `text` has `amount`, grouped, with CR after it.
func _reads_cr(what: String, text: String, amount: int) -> String:
	if amount < 10000:
		return "%s: %d is too small to show the grouping." % [what, amount]
	var want: String = SP811.integer(amount) + " CR"
	return "" if want in text and not "credits" in text else "%s should say '%s': %s" % [what, want, text]


func test_lins_no_sale_line_groups_her_price() -> String:
	var commands: Node = CommandsScript.new()
	var problem: String = ""
	for amount: int in AMOUNTS:
		if problem == "":
			problem = _at_amount(GameState.CROPS_TABLE, "", "dust_turnip", "base_sell_credits", amount, func() -> String:
				var pays: int = GameState.lin_pays({ "crop_id": "dust_turnip", "in_spec": true }, HOST)
				return _reads_cr("The no-sale line", commands.nothing_sold_text("", HOST), pays))
	commands.free()
	return problem


func test_the_refund_for_a_spare_standard_is_grouped() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	var problem: String = "There is no standard to find."
	for id: String in farm.sensors:
		if farm.get_sensor(id).role != "standard":
			continue
		farm.owned_standards[id] = 1
		for amount: int in AMOUNTS:
			farm.get_sensor(id).price_credits = amount * 2  # twice, so no discount brings it under five digits
			var refund: int = farm.standard_price_credits(id, HOST)
			problem = farm._grant_found_standard(id, HOST)
			if problem == "":
				problem = _reads_cr("The refund line", str(farm.phone_log.back()), refund)
			if problem == "" and not str(farm.phone_log.back()).ends_with(" CR back."):
				problem = "The refund line should end in CR back: %s" % farm.phone_log.back()
			if problem != "":
				break
		break
	farm.free()
	return problem


func test_the_taming_price_is_grouped() -> String:
	var pets: RefCounted = Pet.new()
	var farm: GameStateScript = pets._farm()
	pets._park(farm, WildAnimals.HOME_SPOTS.scrub)
	farm.credits = 0
	var problem: String = ""
	for amount: int in AMOUNTS:
		if problem == "":
			problem = _at_amount(Pets.TABLE, "species", "hen", "cost", amount, func() -> String:
				return _reads_cr("Taming", farm.tame("hen"), amount))
	pets._free(farm)
	return problem


# --- What the host has not answered ------------------------------------------------

## The branch needs the whole tunnel scene and a held request, so the file itself is read.
func test_the_basalt_tunnels_use_the_waiting_constant() -> String:
	var source: String = FileAccess.get_file_as_string("res://scripts/basalt_tunnels.gd")
	if source == "":
		return "The basalt tunnels' script could not be read."
	if "\"Still waiting for the host.\"" in source or "\"%s\"" % FarmCommands.WAITING_TEXT in source:
		return "The basalt tunnels should compare with FarmCommands.WAITING_TEXT, not its words."
	return "" if "problem == FarmCommands.WAITING_TEXT" in source else "The vent should ask again while another request waits."


func test_an_unanswered_sale_may_have_gone_through() -> String:
	var commands: Node = CommandsScript.new()
	commands._no_answer[&"sell_harvest_to_lin"] = true
	var text: String = commands.nothing_sold_text("", HOST)
	commands.free()
	if text != FarmCommands.NO_ANSWER_SALE_TEXT:
		return "An unanswered sale has its own line: %s" % text
	return "" if "may have gone through" in text and not "try again" in text else "It must not ask for a second sale: %s" % text


# --- The controls guide ------------------------------------------------------------

func test_the_guide_says_a_house_piece_turns_too() -> String:
	var verb: String = ""
	for group: Dictionary in ControlsGuideUI.GROUPS:
		for line: Dictionary in group["lines"]:
			if "Rotate a structure" in line["verb"]:
				return "The old words are back: %s" % line["verb"]
			if line.get("action", &"") == &"build_rotate":
				verb = line["verb"]
	if not "structure" in verb or not "house piece" in verb:
		return "The turn row should name a structure and a house piece: '%s'" % verb
	var guide := ControlsGuideUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(guide)
	guide._refresh()
	var tall: float = -1.0
	for row: Node in guide._rows.get_children():
		if row is HBoxContainer and (row.get_child(0) as Label).text.strip_edges() == verb:
			tall = (row.get_child(0) as Label).custom_minimum_size.y
	guide.free()
	return "" if is_equal_approx(tall, ControlsGuideUI.ROW_H) else "The turn row should fit on one line, not %s px." % tall


# --- The dose at the moon hub ------------------------------------------------------

## A host with a shuttle trip to the outer moons, on day 6, standing at the farm with DOSE taken.
func _with_dose(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var out: Dictionary = CoopWalkers.out.duplicate(true)
	GameClock.elapsed_days = 6.25
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(506506)
	farm.shuttle_trips[HOST] = { "moon": HUB, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	farm._set_place(HOST, ZonePresence.FARM, 0)
	farm.dose_state[HOST] = [DOSE, GameClock.elapsed_days]
	var result: Variant = body.call(farm, commands)
	CoopWalkers.out = out
	commands.free()
	farm.free()
	GameClock.elapsed_days = held
	return result if result is String else "The test stopped early."


func test_arriving_at_the_hub_clears_the_dose() -> String:
	return _with_dose(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = commands.execute(HOST, &"report_place", [HUB, 0])
		if problem != "":
			return problem
		return "" if is_zero_approx(farm.dose_of(HOST)) else "The hub should clear the dose: %s" % farm.dose_of(HOST))


func test_the_same_hub_report_twice_keeps_a_carried_dose() -> String:
	return _with_dose(func(farm: GameStateScript, commands: Node) -> String:
		farm._dose_carried[HOST] = true
		farm.badge_dose[HOST] = 12.0
		var problem: String = commands.execute(HOST, &"report_place", [HUB, 0])
		if problem != "":
			return problem
		var first: float = farm.dose_of(HOST)
		if not is_equal_approx(first, DOSE):
			return "The carried dose should stay on the first report: %s" % first
		problem = commands.execute(HOST, &"report_place", [HUB, 0])
		if problem != "":
			return problem
		if not is_equal_approx(farm.dose_of(HOST), first):
			return "The second report changed the dose from %s to %s." % [first, farm.dose_of(HOST)]
		return "" if farm.badge_dose.get(HOST) == 12.0 else "The badge changed: %s" % farm.badge_dose.get(HOST))


func test_climbing_back_to_the_hub_still_fills_the_badge() -> String:
	return _with_dose(func(farm: GameStateScript, commands: Node) -> String:
		for depth: int in [0, 1]:
			var problem: String = commands.execute(HOST, &"report_place", [HUB, depth])
			if problem != "":
				return problem
		GameClock.elapsed_days += 0.1
		var taken: float = farm.dose_of(HOST)
		if taken <= 0.0:
			return "Depth 1 should give a dose."
		var up: String = commands.execute(HOST, &"report_place", [HUB, 0])
		if up != "":
			return up
		if not is_equal_approx(float(farm.badge_dose.get(HOST, -1.0)), taken):
			return "The badge should carry %s: %s" % [taken, farm.badge_dose.get(HOST)]
		return "" if is_zero_approx(farm.dose_of(HOST)) else "The hub should clear the dose after the climb: %s" % farm.dose_of(HOST))


func test_coming_back_from_the_farm_is_not_a_repeat() -> String:
	return _with_dose(func(farm: GameStateScript, _commands: Node) -> String:
		farm._set_place(HOST, HUB, 0)
		farm._set_place(HOST, ZonePresence.FARM, 0)
		farm.dose_state[HOST] = [DOSE, GameClock.elapsed_days]
		farm._set_place(HOST, HUB, 0)
		return "" if is_zero_approx(farm.dose_of(HOST)) else "A new arrival should clear the dose: %s" % farm.dose_of(HOST))


# --- The guide arrow ---------------------------------------------------------------

func test_the_first_audit_points_at_the_lab() -> String:
	if QuestGuide.place_of("warmly_dispatch", "first_audit") != "cal_lab":
		return "The first audit leads to '%s'." % QuestGuide.place_of("warmly_dispatch", "first_audit")
	var wrong: Array[String] = QuestGuide.problems(DataManager.get_raw(QuestGuide.TABLE))
	if not wrong.is_empty():
		return "; ".join(wrong)
	var guided: RefCounted = Guided.new()
	return await guided._apart(func() -> String:
		GameState.quest_state["warmly_dispatch"] = guided._entry()
		if QuestGuide.suggested(GameState, HOST) != "warmly_dispatch":
			return "The first open quest is '%s'." % QuestGuide.suggested(GameState, HOST)
		var place: String = QuestGuide.pinned_place(GameState, HOST)
		return "" if place == "cal_lab" else "The audit's arrow leads to '%s'." % place)
