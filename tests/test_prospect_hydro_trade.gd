extends RefCounted
## Slice 328B: prospecting, hydroponic trays and the dome trader.

const FarmScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ME: String = "player_1"
const SKILLS: Array[String] = ["prospecting", "hydroponics", "trading"]


func _farm() -> FarmScript:
	var farm: FarmScript = FarmScript.new()
	farm.build_registry()
	farm.set_world_seed(328)
	farm.local_player_id = ME
	return farm


func _level(farm: FarmScript, skill: String, level: int) -> void:
	farm.add_skill_xp(ME, skill, farm.xp_for_level(level) - farm.skill_xp(skill, ME))


func _xp(source_id: String) -> int:
	return int(DataManager.get_record(&"skills", source_id, "xp_sources").xp)


func _save_trip(farm: FarmScript) -> Dictionary:
	var bytes := SaveGame.to_bytes({"clock": {"elapsed_days": GameClock.elapsed_days}, "farm": farm.farm_to_dict()})
	return SaveGame.from_bytes(bytes, "slice 328B test")


# --- hydroponics -------------------------------------------------------------

func test_trays_grow_over_days_and_harvest_gives_items_and_xp() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	farm.credits = 10
	if HydroRules.plant(farm, 1, "hydro_greens", ME, 5) == "":
		problems.append("A second tray opened at level 1.")
	if HydroRules.plant(farm, 0, "hydro_herb", ME, 5) == "" or farm.credits != 10:
		problems.append("A crop above the player's level was planted or charged.")
	if HydroRules.plant(farm, 0, "hydro_greens", ME, 5) != "" or farm.credits != 6:
		problems.append("Planting greens should charge four credits.")
	if HydroRules.plant(farm, 0, "hydro_greens", ME, 5) == "":
		problems.append("A planted tray was planted again.")
	if HydroRules.harvest(farm, 0, ME, 6) == "" or not farm.walk_collectibles.is_empty():
		problems.append("A tray was harvested before its day.")
	if HydroRules.harvest(farm, 0, ME, 7) != "" or int(farm.walk_collectibles.get("hydro_greens", 0)) != 3:
		problems.append("The ready tray should give three greens.")
	if farm.skill_xp("hydroponics", ME) != _xp("hydro_harvest_greens"):
		problems.append("The harvest should pay its Hydroponics xp once.")
	if not HydroRules.tray(farm, 0).is_empty() or HydroRules.harvest(farm, 0, ME, 7) == "":
		problems.append("A harvested tray should be empty.")
	var crop: Dictionary = DataManager.get_record(&"hydro_crops", "hydro_melon", "crops")
	if HydroRules.growth_days(crop, 99) >= HydroRules.growth_days(crop, 1):
		problems.append("A higher level should grow faster.")
	if not is_equal_approx(HydroRules.growth_factor(500), HydroRules.GROWTH_FLOOR) or HydroRules.growth_days(crop, 500) < 1:
		problems.append("Growth speed should be capped.")
	var open: int = 0
	for level: int in range(1, 100):
		var now: int = HydroRules.slot_count(level)
		if now < open:
			problems.append("Trays closed as the level rose.")
		open = now
	if open != HydroRules.SLOT_LEVELS.size():
		problems.append("Every tray should be open at level 99.")
	farm.free()
	return "\n".join(problems)


func test_a_new_picker_can_clear_a_guests_melons_but_only_the_planter_trains() -> String:
	var farm := _farm()
	farm.credits = 100
	var xp: int = farm.xp_for_level(86)
	var guest: String = farm.let_in_guest("grower", {"hydroponics": xp}, [ME])
	var problems: Array[String] = []
	if HydroRules.plant(farm, 0, "hydro_melon", guest, 1) != "" or HydroRules.harvest(farm, 0, ME, 10) != "":
		problems.append("The host could not pick a guest's melon.")
	if farm.skill_xp("hydroponics", guest) != xp + _xp("hydro_harvest_melon"):
		problems.append("The planter missed the harvest XP.")
	if HydroRules.plant(farm, 0, "hydro_melon", guest, 11) != "":
		problems.append("The guest could not plant a second melon.")
	farm._forget_a_guest([ME])
	if HydroRules.harvest(farm, 0, ME, 20) != "" or not HydroRules.tray(farm, 0).is_empty():
		problems.append("The host could not clear the forgotten guest's tray.")
	if farm.player_skill_xp.has(guest) or farm.skill_xp("hydroponics", ME) != 0:
		problems.append("Harvesting trained the picker or brought back a forgotten guest.")
	if farm.walk_collectibles.get("hydro_melon") != 12 or HydroRules.plant(farm, 0, "hydro_greens", ME, 21) != "":
		problems.append("The farm should keep both harvests and have room for greens.")
	farm.free()
	return "\n".join(problems)


func test_tending_cuts_growth_once_per_treatment_and_at_most_two_days() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	farm.credits = 100
	_level(farm, "hydroponics", 36)
	if HydroRules.plant(farm, 0, "hydro_beans", ME, 10) != "":
		problems.append("Beans should plant at level 36.")
		farm.free()
		return "\n".join(problems)
	var ready: int = int(HydroRules.tray(farm, 0).ready_day)
	var before: int = farm.skill_xp("hydroponics", ME)
	for treatment: String in ["top_up_solution", "check_ph", "flush_salts"]:
		if HydroRules.tend(farm, 0, treatment, ME, 10) != "":
			problems.append("%s should be allowed." % treatment)
	if HydroRules.tend(farm, 0, "top_up_solution", ME, 10) == "":
		problems.append("A treatment was applied twice in one cycle.")
	if HydroRules.tend(farm, 0, "trim_leaves", ME, 10) != "" or HydroRules.tend(farm, 0, "adjust_light", ME, 10) == "":
		problems.append("Trim leaves should work at 36 and Adjust light should need 46.")
	if int(HydroRules.tray(farm, 0).ready_day) != ready - HydroRules.TEND_CUT_MAX:
		problems.append("Tending should cut exactly %d days." % HydroRules.TEND_CUT_MAX)
	if farm.skill_xp("hydroponics", ME) <= before:
		problems.append("Tending should pay xp.")
	if HydroRules.tend(farm, 0, "bogus", ME, 10) == "" or HydroRules.tend(farm, 3, "check_ph", ME, 10) == "":
		problems.append("An unknown treatment or an empty tray was tended.")
	farm.free()
	return "\n".join(problems)


# --- trading -----------------------------------------------------------------

func test_price_curves_are_monotonic_and_clamped() -> String:
	var problems: Array[String] = []
	var buy: float = 2.0
	var sell: float = -1.0
	var barter: float = -1.0
	for level: int in range(1, 100):
		if TradeRules.buy_factor(level) > buy + 0.000001:
			problems.append("The buy factor rose at level %d." % level)
		if TradeRules.sell_factor(level) < sell - 0.000001 or TradeRules.barter_rate(level) < barter - 0.000001:
			problems.append("The sell factor or barter rate fell at level %d." % level)
		buy = TradeRules.buy_factor(level)
		sell = TradeRules.sell_factor(level)
		barter = TradeRules.barter_rate(level)
	if not is_equal_approx(TradeRules.buy_factor(1), 1.0) or not is_equal_approx(TradeRules.buy_factor(99), 0.8):
		problems.append("Buy should run 1.00 to 0.80.")
	if not is_equal_approx(TradeRules.sell_factor(1), 0.7) or not is_equal_approx(TradeRules.sell_factor(99), 0.95):
		problems.append("Sell should run 0.70 to 0.95.")
	if not is_equal_approx(TradeRules.buy_factor(-5), 1.0) or not is_equal_approx(TradeRules.buy_factor(900), 0.8):
		problems.append("The buy factor should clamp outside 1..99.")
	if not is_equal_approx(TradeRules.sell_factor(0), 0.7) or not is_equal_approx(TradeRules.sell_factor(900), 0.95):
		problems.append("The sell factor should clamp outside 1..99.")
	if not is_equal_approx(TradeRules.barter_rate(900), 0.9) or TradeRules.barter_rate(1) >= TradeRules.barter_rate(99):
		problems.append("The barter rate should rise and clamp.")
	if TradeRules.buy_cost(3, 1, 1) != 3 or TradeRules.sell_pay(3, 1, 1) != 2:
		problems.append("Buy should round up and sell should round down.")
	return "\n".join(problems)


func test_trader_data_cannot_loop_credits_or_xp() -> String:
	var problems: Array[String] = []
	var bought: Dictionary = {}
	var lines: Array[Dictionary] = DataManager.get_records(&"trade_rates", "lines")
	if lines.size() < 20:
		problems.append("The trader should have at least 20 lines.")
	for line: Dictionary in lines:
		if line.kind == "buy":
			bought[line.good] = true
			# A buy line itself must also refuse a sale, even with the goods in hand.
			var farm := _farm()
			_level(farm, "trading", int(line.min_level))
			farm.credits = 1000
			if TradeRules.execute(farm, line.id, "buy", 10, ME, 3) != "":
				problems.append("Could not buy from %s." % line.id)
			var before := farm.skill_xp("trading", ME)
			if TradeRules.execute(farm, line.id, "sell", 10, ME, 3) == "" or farm.skill_xp("trading", ME) != before:
				problems.append("%s took a purchase back or paid XP for trying." % line.id)
			farm.free()
	for line: Dictionary in lines:
		if line.kind == "sell" and bought.has(line.good):
			problems.append("%s lets players sell back %s for Trading XP." % [line.id, line.good])
		if line.kind == "barter" and bought.has(line.good):
			problems.append("%s is given in barter but also sold by the trader." % line.good)
		if TradeRules.value_of(line.good) <= 0 or (line.kind == "barter" and TradeRules.value_of(str(line["get"])) <= 0):
			problems.append("%s names a good with no value." % line.id)
	if TradeRules.barter_rate(99) >= 1.0 or TradeRules.sell_factor(99) >= 1.0:
		problems.append("A swap or a sale should never beat the good's value.")
	return "\n".join(problems)


func test_split_and_bulk_trades_pay_the_same_with_skill_bonuses() -> String:
	var problems: Array[String] = []
	for row: Array in [["sell_greens", "sell", 21], ["buy_stone", "buy", 16], ["barter_ore_ice", "barter", 83]]:
		for split: Array in [[8], [2, 1, 5], [1, 1, 1, 1, 1, 1, 1, 1]]:
			var farm := _farm()
			_level(farm, "trading", 16)
			farm.skill_picks[ME] = ["trade_sell_", "trade_buy_", "trade_barter_"]
			farm.walk_collectibles["hydro_greens"] = 8
			farm.crystal_ore = 8
			farm.credits = 100
			var before := farm.skill_xp("trading", ME)
			for units: int in split:
				if TradeRules.execute(farm, row[0], row[1], units, ME, 3) != "":
					problems.append("Refused %s x%d." % [row[0], units])
			var gained := farm.skill_xp("trading", ME) - before
			if gained != int(row[2]) or TradeRules.traded_today(farm, ME, row[0], 3) != split.size():
				problems.append("%s split %s paid %d XP or counted the wrong number of trades." % [row[0], split, gained])
			farm.free()
	return "\n".join(problems)


## Every line's first ten units of the day: a sale or a swap pays the deal's XP, a purchase half of it.
func test_bought_goods_count_half_for_trading() -> String:
	var problems: Array[String] = []
	var kinds: Dictionary = {}
	for line: Dictionary in DataManager.get_records(&"trade_rates", "lines"):
		var farm := _farm()
		_level(farm, "trading", 99)
		farm.credits = 100000
		if line.kind != "buy":
			TradeRules._add(farm, line.good, 10)
		var before := farm.skill_xp("trading", ME)
		var refusal := TradeRules.execute(farm, line.id, line.kind, 10, ME, 3)
		var full := _xp(line.source)
		var want: int = floori(full * 0.5) if line.kind == "buy" else full
		if refusal != "" or farm.skill_xp("trading", ME) - before != want:
			problems.append("Ten units of %s paid %d XP, not %d. %s" % [line.id, farm.skill_xp("trading", ME) - before, want, refusal])
		kinds[line.kind] = true
		farm.free()
	if kinds.size() != 3:
		problems.append("The lines should cover buying, selling and swapping.")
	return "\n".join(problems)


## Sells greens in the given deals and returns the Trading XP they paid.
func _sell(farm: FarmScript, who: String, deals: Array, day: int = 3) -> int:
	var before: int = farm.skill_xp("trading", who)
	for units: int in deals:
		farm.walk_collectibles["hydro_greens"] = units
		if TradeRules.execute(farm, "sell_greens", "sell", units, who, day) != "":
			return -1
	return farm.skill_xp("trading", who) - before


func test_trade_xp_is_the_same_however_the_units_are_split() -> String:
	var problems: Array[String] = []
	for row: Array in [[[], 247], [["trade_sell_"], 259]]:
		for split: Array in [[99], [10, 10, 10, 10, 10, 10, 10, 10, 10, 9], [1, 2, 3, 4, 5, 6, 7, 8, 9, 54]]:
			var farm := _farm()
			farm.skill_picks[ME] = row[0]
			var paid := _sell(farm, ME, split)
			if paid != int(row[1]):
				problems.append("99 greens as %s paid %d XP, not %d." % [split, paid, row[1]])
			farm.free()
	return "\n".join(problems)


func test_trade_xp_stops_at_a_hundred_units_and_returns_next_day() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	if _sell(farm, ME, [10]) != _xp("trade_sell_greens"):
		problems.append("Ten units should pay one deal's XP.")
	if _sell(farm, ME, [89, 99]) != 9 * _xp("trade_sell_greens"):
		problems.append("Only the first hundred units of a day should pay.")
	if _sell(farm, ME, [1]) != 0 or farm.action_count("trade_sell_greens", ME) != 4:
		problems.append("A trade past the XP limit should pay nothing and still count.")
	if _sell(farm, ME, [10], 4) != _xp("trade_sell_greens"):
		problems.append("The units should start over on a new day.")
	farm.free()
	return "\n".join(problems)


func test_trade_units_survive_a_reload_and_belong_to_one_player() -> String:
	var farm := _farm()
	var loaded := _farm()
	var problems: Array[String] = []
	var other: String = farm.let_in_guest("seller", {}, [ME])
	_sell(farm, ME, [95])
	if _sell(farm, other, [10]) != _xp("trade_sell_greens"):
		problems.append("The host's units counted against the guest.")
	var read := _save_trip(farm)
	if read.has("problem") or loaded.farm_from_dict(read.data.farm) != "":
		problems.append("A mid-day save did not load.")
	else:
		if _sell(loaded, ME, [10]) != 13:
			problems.append("A reload should keep the day's 95 units.")
		# Older saves kept the deal count but had no unit counts.
		read.data.farm["trade_log"] = { ME: { "sell_greens": 3 } }
		if loaded.farm_from_dict(read.data.farm) != "" or TradeRules.traded_today(loaded, ME, "sell_greens", 3) != 3:
			problems.append("An older mid-day trade log should keep its three sales.")
		elif _sell(loaded, ME, [10]) != _xp("trade_sell_greens") or loaded.trade_log[ME].get("units:sell_greens") != 10:
			problems.append("An older mid-day trade log should pay from zero units.")
	loaded.free()
	farm.free()
	return "\n".join(problems)


func test_buy_sell_and_daily_cap() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	farm.credits = 0
	farm.walk_collectibles["hydro_greens"] = 30
	if TradeRules.execute(farm, "buy_stone", "buy", 1, ME, 3) == "":
		problems.append("A buy line opened below its level.")
	if TradeRules.execute(farm, "sell_greens", "buy", 1, ME, 3) == "":
		problems.append("A sell line was used as a buy.")
	if TradeRules.execute(farm, "sell_greens", "sell", 10, ME, 3) != "" or farm.credits != 21 or int(farm.walk_collectibles["hydro_greens"]) != 20:
		problems.append("Ten greens at level 1 should pay 21 credits.")
	if farm.skill_xp("trading", ME) != _xp("trade_sell_greens") or farm.action_count("trade_sell_greens", ME) != 1:
		problems.append("A trade of ten greens should pay its xp once and count once.")
	for index: int in 9:
		TradeRules.execute(farm, "sell_greens", "sell", 1, ME, 3)
	if TradeRules.execute(farm, "sell_greens", "sell", 1, ME, 3) == "":
		problems.append("The eleventh trade of a line in a day was allowed.")
	if TradeRules.execute(farm, "sell_greens", "sell", 1, ME, 4) != "":
		problems.append("The cap should reset on the next day.")
	_level(farm, "trading", 6)
	farm.credits = 100
	if TradeRules.execute(farm, "buy_stone", "buy", 5, ME, 4) != "" or farm.stone != 5 or farm.credits != 100 - TradeRules.buy_cost(2, 5, 6):
		problems.append("Buying five stone should charge the curve's price.")
	farm.credits = 1
	if TradeRules.execute(farm, "buy_stone", "buy", 5, ME, 4) == "" or farm.stone != 5 or farm.credits != 1:
		problems.append("A buy without credits changed the farm.")
	farm.free()
	return "\n".join(problems)


func test_barter_swaps_items_at_a_rate_that_improves_with_level() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	_level(farm, "trading", 16)
	farm.crystal_ore = 10
	if TradeRules.execute(farm, "barter_ore_ice", "barter", 5, ME, 2) != "" or farm.crystal_ore != 5:
		problems.append("Five ore should leave the stock.")
	var gained: int = int(farm.walk_collectibles.get("ice_shard", 0))
	if gained != TradeRules.barter_get(12, 6, 5, 16) or gained < 1 or gained > 10:
		problems.append("The swap gave %d ice shards." % gained)
	if TradeRules.barter_get(12, 6, 50, 99) <= TradeRules.barter_get(12, 6, 50, 1):
		problems.append("A higher level should barter better.")
	if TradeRules.execute(farm, "barter_ore_ice", "barter", 50, ME, 2) == "":
		problems.append("A swap of more than the player holds was allowed.")
	_level(farm, "trading", 46)
	farm.walk_collectibles["hydro_herb"] = 1
	if TradeRules.execute(farm, "barter_herb_nutrient", "barter", 1, ME, 2) == "" or int(farm.walk_collectibles["hydro_herb"]) != 1:
		problems.append("A swap worth less than one item was allowed.")
	if farm.skill_xp("trading", ME) <= 0:
		problems.append("A barter should pay trading xp.")
	farm.free()
	return "\n".join(problems)


# --- prospecting -------------------------------------------------------------

func test_survey_and_rare_find_pay_xp_once_a_day() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var found: Dictionary = { "refused": false, "found": true }
	var at := Vector2(10.0, 10.0)
	ProspectRules.on_survey(farm, ME, found.duplicate(), at, 4)
	if farm.skill_xp("prospecting", ME) != _xp("prospect_survey_pocket"):
		problems.append("A survey that found a pocket should pay its xp.")
	var held: int = farm.skill_xp("prospecting", ME)
	ProspectRules.on_survey(farm, ME, found.duplicate(), at, 4)
	if farm.skill_xp("prospecting", ME) != held:
		problems.append("The same survey on the same day paid twice.")
	ProspectRules.on_survey(farm, ME, found.duplicate(), at, 5)
	if farm.skill_xp("prospecting", ME) <= held:
		problems.append("A survey on a new day should pay again.")
	ProspectRules.on_survey(farm, ME, { "refused": true }, at, 6)
	held = farm.skill_xp("prospecting", ME)
	ProspectRules.on_survey(farm, ME, { "refused": false, "found": false }, at, 6)
	if farm.skill_xp("prospecting", ME) != held:
		problems.append("A clear survey paid below its level.")
	_level(farm, "prospecting", 36)
	held = farm.skill_xp("prospecting", ME)
	ProspectRules.on_survey(farm, ME, { "refused": false, "found": false }, at, 7)
	var gain: int = farm.skill_xp("prospecting", ME) - held
	if gain != _xp("prospect_survey_clear") + _xp("prospect_survey_new_ground"):
		problems.append("A clear survey of new ground should pay both sources, got %d." % gain)
	held = farm.skill_xp("prospecting", ME)
	ProspectRules.on_survey(farm, ME, { "refused": false, "found": false }, at, 8)
	if farm.skill_xp("prospecting", ME) - held != _xp("prospect_survey_clear"):
		problems.append("New ground should pay once, not every day.")
	if ProspectRules.award(farm, ME, "bogus", "k", 1):
		problems.append("An unknown activity was paid.")
	farm.free()
	return "\n".join(problems)


func test_rare_roll_is_stable_and_adds_one_bonus_ore() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var block := Vector2i(0, 0)
	var day: int = -1
	for candidate: int in 4000:
		if ProspectRules.rare_roll(328, block, candidate, 1):
			day = candidate
			break
	if day < 0:
		farm.free()
		return "No rare roll came up in 4000 days."
	if not ProspectRules.rare_roll(328, block, day, 1) or ProspectRules.rare_roll(328, block, day, 1) != ProspectRules.rare_roll(328, block, day, 1):
		problems.append("The same block and day should roll the same.")
	var rare_days: int = 0
	var differ: int = 0
	for candidate: int in 4000:
		var here: bool = ProspectRules.rare_roll(328, block, candidate, 1)
		rare_days += 1 if here else 0
		differ += 1 if here != ProspectRules.rare_roll(329, block, candidate, 1) else 0
	if rare_days < 100 or rare_days > 230:
		problems.append("Level 1 should roll about 4 in 100 days, got %d of 4000." % rare_days)
	if differ == 0:
		problems.append("Two world seeds rolled identically for 4000 days.")
	farm.crystal_ore = 0
	var result: Dictionary = ProspectRules.on_survey(farm, ME, { "refused": false, "found": true }, Vector2(5.0, 5.0), day)
	if not result.get("rare", false) or farm.crystal_ore != ProspectRules.RARE_ORE:
		problems.append("A rare survey should add %d ore." % ProspectRules.RARE_ORE)
	ProspectRules.on_survey(farm, ME, { "refused": false, "found": true }, Vector2(5.0, 5.0), day)
	if farm.crystal_ore != ProspectRules.RARE_ORE:
		problems.append("The rare bonus was paid twice for one block and day.")
	ProspectRules.on_survey(farm, "player_2", { "refused": false, "found": true }, Vector2(5.0, 5.0), day)
	if farm.crystal_ore != ProspectRules.RARE_ORE:
		problems.append("A second player earned the same pocket's rare bonus on the same day.")
	if ProspectRules.survey_range(1) != OrePocket.RANGE_M or ProspectRules.survey_range(99) <= ProspectRules.survey_range(1) \
			or not is_equal_approx(ProspectRules.survey_range(900), ProspectRules.survey_range(99)):
		problems.append("The survey range should grow with level and cap.")
	if ProspectRules.rare_chance(99) <= ProspectRules.rare_chance(1) or ProspectRules.rare_chance(900) > ProspectRules.RARE_END:
		problems.append("The rare chance should grow with level and cap.")
	farm.free()
	return "\n".join(problems)


func test_finds_and_the_rare_hook_pay_prospecting_xp() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	if ProspectRules.find_activity(PhobosDepth.ZONE, "x", false) != "find_phobos" or ProspectRules.find_activity(IceDepth.ZONE, "core", false) != "find_core" \
			or ProspectRules.find_activity(MineDepth.ZONE, MineDepth.CASE, true) != "find_case" or ProspectRules.find_activity(ZoneDepth.ZONE, "x", true) != "find_deep" \
			or ProspectRules.find_activity(BeltDepth.ZONE, "x", false) != "find_belt" or ProspectRules.find_activity("nowhere", "x", false) != "":
		problems.append("A find mapped to the wrong activity.")
	_level(farm, "prospecting", 26)
	var held: int = farm.skill_xp("prospecting", ME)
	farm._prospect_xp(ME, "find_phobos", "f1")
	farm._prospect_xp(ME, "find_phobos", "f1")
	farm._prospect_xp(ME, "find_belt", "f1")
	if farm.skill_xp("prospecting", ME) - held != _xp("prospect_find_phobos"):
		problems.append("A Phobos find should pay once, and a belt find only from its level.")
	held = farm.skill_xp("prospecting", ME)
	farm._rare_find_hook("pet_rare", ME)
	farm._rare_find_hook("pet_rare", ME)
	if farm.skill_xp("prospecting", ME) - held != _xp("prospect_rare_find"):
		problems.append("The rare-find hook should pay once a day.")
	farm.free()
	return "\n".join(problems)


# --- host commands -----------------------------------------------------------

func test_host_commands_refuse_bad_input_and_leave_the_farm_alone() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var previous: Node = FarmCommands.state
	FarmCommands.state = farm
	farm.credits = 50
	var snapshot: Dictionary = { "trays": farm.hydro_trays.duplicate(true), "log": farm.trade_log.duplicate(true), "credits": farm.credits }
	var bad: Array = [
		[&"hydro_plant", ["zero", "hydro_greens", 0]], [&"hydro_plant", [0, 5, 0]], [&"hydro_plant", [9, "hydro_greens", 0]],
		[&"hydro_plant", [-1, "hydro_greens", 0]], [&"hydro_plant", [0, "no_such_crop", 0]], [&"hydro_tend", [0, "check_ph"]],
		[&"hydro_harvest", [0]], [&"hydro_harvest", ["zero"]], [&"trade_buy", ["buy_stone", 0]], [&"trade_buy", ["buy_stone", -4]],
		[&"trade_sell", ["sell_greens", 100000]], [&"trade_sell", ["sell_greens", "many"]], [&"trade_sell", ["no_line", 1]],
		[&"trade_buy", ["sell_greens", 1]], [&"trade_barter", ["sell_greens", 1]], [&"trade_sell", ["sell_greens"]],
	]
	farm.player_places[ME] = [ZonePresence.DOME, 0]
	for call: Array in bad:
		var reply: Variant = FarmCommands.execute(ME, call[0], call[1])
		if str(reply) == "":
			problems.append("%s %s was accepted." % [call[0], call[1]])
	if farm.hydro_trays != snapshot.trays or farm.trade_log != snapshot.log or farm.credits != snapshot.credits or not farm.walk_collectibles.is_empty():
		problems.append("A refused command changed the farm.")
	farm.player_places.erase(ME)
	if str(FarmCommands.execute(ME, &"hydro_plant", [0, "hydro_greens", 0])) != "Use the hydroponic trays in the dome.":
		problems.append("Trays should need the dome.")
	if str(FarmCommands.execute(ME, &"trade_buy", ["buy_stone", 1])) != "Go to the trader in the dome.":
		problems.append("The trader should need the dome.")
	farm.player_places[ME] = [ZonePresence.DOME, 0]
	if str(FarmCommands.execute(ME, &"hydro_plant", [0, "hydro_greens", 0])) != "" or farm.credits != 46 or HydroRules.tray(farm, 0).is_empty():
		problems.append("A good plant command in the dome should work.")
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	var refusals: Array = [farm.hydro_plant(1, "hydro_greens", ME), farm.hydro_tend(0, "check_ph", ME), farm.hydro_harvest(0, ME),
		farm.trade_buy("buy_stone", 1, ME), farm.trade_sell("sell_greens", 1, ME), farm.trade_barter("barter_ore_ice", 1, ME)]
	FarmCommands.guest = was_guest
	for refusal: String in refusals:
		if refusal == "":
			problems.append("A guest ran a host command.")
	FarmCommands.state = previous
	farm.free()
	return "\n".join(problems)


# --- saves and sync ----------------------------------------------------------

func _stocked_farm() -> FarmScript:
	var farm := _farm()
	farm.hydro_trays = { "0": { "crop": "hydro_greens", "planted_day": 4, "ready_day": 6, "player": ME, "tends": "check_ph" } }
	farm.trade_day = 9
	farm.trade_log = { ME: { "sell_greens": 3 } }
	farm.prospect_log = { ME: { "survey_pocket:0,0": 9, "once:survey_new_ground:0,0": 0 } }
	return farm


func test_new_state_round_trips_and_old_saves_take_defaults() -> String:
	var farm := _stocked_farm()
	var loaded := _farm()
	var problems: Array[String] = []
	var read := _save_trip(farm)
	if read.has("problem"):
		farm.free()
		loaded.free()
		return str(read.problem)
	if loaded.farm_from_dict(read.data.farm) != "":
		problems.append("A saved farm with the new state did not load.")
	for field: String in ["hydro_trays", "trade_day", "trade_log", "prospect_log"]:
		if farm.get(field) != loaded.get(field):
			problems.append("%s did not round trip." % field)
	var old: Dictionary = farm.farm_to_dict()
	for field: String in ["hydro_trays", "trade_day", "trade_log", "prospect_log"]:
		old.erase(field)
	var fresh := _farm()
	if fresh.farm_from_dict(old) != "" or not fresh.hydro_trays.is_empty() or fresh.trade_day != 0 or not fresh.trade_log.is_empty() or not fresh.prospect_log.is_empty():
		problems.append("An older save should load with empty trays, trade and prospecting logs.")
	var unknown: Dictionary = farm.farm_to_dict()
	unknown["hydro_trays"] = { "0": { "crop": "crop_from_the_future", "planted_day": 1, "ready_day": 2, "player": ME, "tends": "" } }
	unknown["trade_log"] = { ME: { "line_from_the_future": 2 } }
	if fresh.farm_from_dict(unknown) != "":
		problems.append("An id unknown to the current data should still load.")
	fresh.free()
	loaded.free()
	farm.free()
	return "\n".join(problems)


func test_malformed_saves_are_rejected() -> String:
	var farm := _stocked_farm()
	var target := _farm()
	var problems: Array[String] = []
	var cases: Array = [
		["hydro_trays", [1, 2]],
		["hydro_trays", { "0": "tray" }],
		["hydro_trays", { 0: { "crop": "hydro_greens" } }],
		["hydro_trays", { "0": { "crop": true } }],
		["hydro_trays", { "0": { "planted_day": -1 } }],
		["hydro_trays", { "0": { "ready_day": true } }],
		["hydro_trays", { "0": { "ready_day": 1.5 } }],
		["hydro_trays", { "0": { "tends": 4 } }],
		["trade_day", -1],
		["trade_day", true],
		["trade_day", "monday"],
		["trade_log", "none"],
		["trade_log", { ME: 3 }],
		["trade_log", { ME: { "sell_greens": -1 } }],
		["trade_log", { ME: { "sell_greens": true } }],
		["trade_log", { ME: { "sell_greens": 2.5 } }],
		["prospect_log", [ME]],
		["prospect_log", { ME: { "k": -2 } }],
		["prospect_log", { ME: { "k": false } }],
	]
	for case: Array in cases:
		var data: Dictionary = farm.farm_to_dict()
		data[case[0]] = case[1]
		if target.farm_from_dict(data) == "":
			problems.append("%s = %s was accepted." % [case[0], case[1]])
	target.free()
	farm.free()
	return "\n".join(problems)


func test_guest_receives_the_new_farm_vars_through_sync() -> String:
	var host := _stocked_farm()
	var guest := _farm()
	var problems: Array[String] = []
	var elapsed: float = GameClock.elapsed_days
	var was_guest: bool = FarmCommands.guest
	var bytes: PackedByteArray = FarmSync.capture(host)
	FarmCommands.guest = true
	var joined: String = FarmSync.join(bytes, guest)
	if joined != "":
		problems.append(joined)
	host.hydro_trays["0"]["ready_day"] = 5
	host.trade_log[ME]["sell_greens"] = 4
	host.prospect_log[ME]["survey_pocket:1,1"] = 9
	FarmCommands.guest = false
	bytes = FarmSync.capture(host)
	FarmCommands.guest = true
	var heard: Array[String] = []
	guest.hydro_changed.connect(func() -> void: heard.append("hydro"))
	guest.trade_changed.connect(func() -> void: heard.append("trade"))
	guest.prospecting_changed.connect(func() -> void: heard.append("prospecting"))
	var updated: String = FarmSync.update(bytes, guest)
	FarmCommands.guest = was_guest
	GameClock.elapsed_days = elapsed
	if updated != "":
		problems.append(updated)
	for field: String in ["hydro_trays", "trade_day", "trade_log", "prospect_log"]:
		if host.get(field) != guest.get(field):
			problems.append("The guest's %s differs from the host's." % field)
	for name: String in ["hydro", "trade", "prospecting"]:
		if not name in heard:
			problems.append("The guest was not told %s changed." % name)
	guest.free()
	host.free()
	return "\n".join(problems)


# --- data --------------------------------------------------------------------

func test_each_training_band_has_distinct_sources_for_all_three_skills() -> String:
	var problems: Array[String] = []
	var activities: Dictionary = { "prospecting": {}, "hydroponics": {}, "trading": {} }
	for activity: String in ProspectRules.ACTIVITIES:
		activities.prospecting[ProspectRules.source_of(activity)] = int(ProspectRules.ACTIVITIES[activity])
	for crop: Dictionary in DataManager.get_records(&"hydro_crops", "crops"):
		activities.hydroponics[crop.source] = int(crop.min_level)
	for treatment: Dictionary in DataManager.get_records(&"hydro_crops", "treatments"):
		activities.hydroponics[treatment.source] = int(treatment.min_level)
	for line: Dictionary in DataManager.get_records(&"trade_rates", "lines"):
		activities.trading[line.source] = int(line.min_level)
	for skill: String in SKILLS:
		var rows: Array = DataManager.get_record(&"skills", skill, "skills").training
		if rows.size() < 20:
			problems.append("%s needs at least 20 training sources, has %d." % [skill, rows.size()])
		var gaps: Array[String] = GameState.training_gaps(skill)
		if not gaps.is_empty():
			problems.append("%s has training gaps %s." % [skill, gaps])
		var used: Dictionary = {}
		var last: int = -4
		for row: Dictionary in rows:
			var level: int = int(row.min_level)
			if used.has(row.source) or activities[skill].get(row.source) != level or int(row.xp) != _xp(row.source):
				problems.append("%s has a reused or mismatched training source %s." % [skill, row.source])
			if level - last > 5:
				problems.append("%s goes more than five levels without a new source at level %d." % [skill, level])
			used[row.source] = true
			last = level
		if activities[skill].size() != rows.size():
			problems.append("%s has %d playable activities but %d training rows." % [skill, activities[skill].size(), rows.size()])
		for first: int in range(1, 100, 10):
			var count: int = 0
			for row: Dictionary in rows:
				if int(row.min_level) >= first and int(row.min_level) < first + 10:
					count += 1
			if count < 2:
				problems.append("%s has fewer than two new sources in the band from level %d." % [skill, first])
	return "\n".join(problems)


func test_xp_sources_exist_with_the_right_skill_and_xp() -> String:
	var problems: Array[String] = []
	if DataManager.get_records(&"hydro_crops", "crops").size() < 5:
		problems.append("There should be at least five hydroponic crops.")
	for skill: String in SKILLS:
		var rows: Array = DataManager.get_record(&"skills", skill, "skills").training
		if rows.size() < 20:
			problems.append("%s should list at least 20 training rows, got %d." % [skill, rows.size()])
		for row: Dictionary in rows:
			var source: Dictionary = DataManager.get_record(&"skills", row.source, "xp_sources")
			if source.is_empty():
				problems.append("%s has no xp_sources entry." % row.source)
			elif source.skill != skill or int(source.xp) != int(row.xp):
				problems.append("%s should be %s for %d xp." % [row.source, skill, int(row.xp)])
	for crop: Dictionary in DataManager.get_records(&"hydro_crops", "crops"):
		if DataManager.get_record(&"items", crop.item).is_empty() and not DataManager.get_value(&"items", crop.item + "/display_name"):
			problems.append("%s has no items.json entry." % crop.item)
	return "\n".join(problems)


func test_bad_data_records_are_refused_by_the_loader_checks() -> String:
	var problems: Array[String] = []
	var crop: Dictionary = { "growth_days": 2, "yield": 3, "min_level": 1, "solution_cost": 4, "item": "hydro_greens", "source": "hydro_harvest_greens" }
	if HydroRules.crop_problem(crop) != "":
		problems.append("A good crop was refused.")
	for field: String in ["growth_days", "yield", "min_level", "solution_cost"]:
		for bad: Variant in [0, -1, 1.5, true, "2"]:
			var broken: Dictionary = crop.duplicate()
			broken[field] = bad
			if HydroRules.crop_problem(broken) == "":
				problems.append("A crop with %s = %s was accepted." % [field, bad])
	var line: Dictionary = { "kind": "barter", "good": "stone", "get": "crystal_ore", "min_level": 1, "source": "x" }
	if TradeRules.line_problem(line) != "":
		problems.append("A good barter line was refused.")
	var no_get: Dictionary = line.duplicate()
	no_get.erase("get")
	if TradeRules.line_problem(no_get) == "":
		problems.append("A barter line with nothing to get was accepted.")
	for broken: Dictionary in [{ "kind": "gift" }, { "good": "gold" }, { "min_level": 0 }, { "good": "walk_collectibles/" }]:
		var mixed: Dictionary = line.duplicate()
		mixed.merge(broken, true)
		if TradeRules.line_problem(mixed) == "":
			problems.append("A bad trade line was accepted: %s." % broken)
	return "\n".join(problems)


# --- review fixes -------------------------------------------------------------

func _level_for(farm: FarmScript, who: String, skill: String, level: int) -> void:
	farm.add_skill_xp(who, skill, farm.xp_for_level(level) - farm.skill_xp(skill, who))


func test_guest_gets_item_changes_from_trays_and_the_trader() -> String:
	var host := _farm()
	var guest := _farm()
	var problems: Array[String] = []
	var elapsed: float = GameClock.elapsed_days
	var was_guest: bool = FarmCommands.guest
	host.credits = 20
	FarmCommands.guest = true
	var joined: String = FarmSync.join(FarmSync.capture(host), guest)
	FarmCommands.guest = was_guest
	if joined != "":
		problems.append(joined)
	for flow: String in ["harvest", "trade"]:
		var heard: Array[String] = []
		guest.hydro_changed.connect(func() -> void: heard.append("hydro"))
		guest.trade_changed.connect(func() -> void: heard.append("trade"))
		if flow == "harvest":
			HydroRules.plant(host, 0, "hydro_greens", ME, 5)
			HydroRules.harvest(host, 0, ME, 7)
		else:
			TradeRules.execute(host, "sell_greens", "sell", 2, ME, 7)
		FarmCommands.guest = true
		var updated: String = FarmSync.update(FarmSync.capture(host), guest)
		FarmCommands.guest = was_guest
		if updated != "":
			problems.append(updated)
		if guest.walk_collectibles != host.walk_collectibles:
			problems.append("The guest's items differ from the host's after a %s." % flow)
		if heard.is_empty() and flow == "trade":
			problems.append("The guest was told nothing after a %s." % flow)
		for connection: Dictionary in guest.hydro_changed.get_connections():
			guest.hydro_changed.disconnect(connection.callable)
		for connection: Dictionary in guest.trade_changed.get_connections():
			guest.trade_changed.disconnect(connection.callable)
	GameClock.elapsed_days = elapsed
	guest.free()
	host.free()
	return "\n".join(problems)


func test_trader_respects_storage_caps() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	_level(farm, "trading", 61)
	farm.credits = 1000
	farm.stone = StonePieces.MAX_STONE - 1
	if TradeRules.execute(farm, "buy_stone", "buy", 1, ME, 3) != "" or farm.stone != StonePieces.MAX_STONE:
		problems.append("The last stone before the cap should be buyable.")
	var credits: int = farm.credits
	var refusal: String = TradeRules.execute(farm, "buy_stone", "buy", 1, ME, 3)
	if refusal == "" or farm.stone != StonePieces.MAX_STONE or farm.credits != credits:
		problems.append("A buy at the stone cap was allowed or charged.")
	farm.walk_collectibles["hydro_greens"] = 50
	if TradeRules.execute(farm, "barter_greens_stone", "barter", 50, ME, 3) == "" or farm.stone != StonePieces.MAX_STONE \
			or int(farm.walk_collectibles["hydro_greens"]) != 50:
		problems.append("A barter into a full stone store was allowed or took the goods.")
	farm.walk_collectibles["hydro_beans"] = 10
	farm.crystal_ore = WalkAreaState.COUNT_MAX
	if TradeRules.execute(farm, "barter_beans_ore", "barter", 10, ME, 3) == "" or int(farm.walk_collectibles["hydro_beans"]) != 10:
		problems.append("A barter into capped crystal ore was allowed.")
	farm.crystal_ore = 0
	farm.walk_collectibles["nutrient_pack"] = WalkAreaState.COUNT_MAX
	_level(farm, "trading", 26)
	if TradeRules.execute(farm, "buy_nutrient", "buy", 1, ME, 3) == "":
		problems.append("A buy past the item cap was allowed.")
	farm.free()
	return "\n".join(problems)


func test_bad_curve_data_is_clamped() -> String:
	var problems: Array[String] = []
	if not is_equal_approx(TradeRules.clean_curve("buy_end", -3.0), TradeRules.FACTOR_MIN):
		problems.append("A negative buy factor was not raised to the floor.")
	if not is_equal_approx(TradeRules.clean_curve("sell_end", 5.0), 1.0) or not is_equal_approx(TradeRules.clean_curve("barter_end", 5.0), 1.0):
		problems.append("A sell or barter factor above 1 was not clamped.")
	if not is_equal_approx(TradeRules.clean_curve("sell_start", -1.0), TradeRules.FACTOR_MIN) or not is_equal_approx(TradeRules.clean_curve("barter_start", 0.0), TradeRules.FACTOR_MIN):
		problems.append("A sell or barter factor at or below 0 was not raised.")
	if not is_equal_approx(TradeRules.clean_curve("buy_start", "bad"), 1.0) or not is_equal_approx(TradeRules.clean_curve("buy_end", NAN), 0.8):
		problems.append("A non-number or NaN should fall back to the default.")
	if not is_equal_approx(TradeRules.clean_curve("buy_start", 7.0), 7.0):
		problems.append("A big buy factor is only a dearer price and should stay.")
	return "\n".join(problems)


func test_barter_then_sell_never_beats_a_direct_sale() -> String:
	var problems: Array[String] = []
	var sold: Dictionary = {}
	for line: Dictionary in DataManager.get_records(&"trade_rates", "lines"):
		if line.kind == "sell":
			sold[line.good] = true
	for line: Dictionary in DataManager.get_records(&"trade_rates", "lines"):
		if line.kind != "barter":
			continue
		var give: int = TradeRules.value_of(line.good)
		var take: int = TradeRules.value_of(str(line["get"]))
		for level: int in range(1, 100):
			for units: int in [1, 2, 3, 5, 10, 25, 99]:
				var got: int = TradeRules.barter_get(give, take, units, level)
				if got * take > units * give:
					problems.append("%s level %d x%d gave more value than it took." % [line.id, level, units])
					break
				if sold.has(line["get"]) and TradeRules.sell_pay(take, got, level) > TradeRules.sell_pay(give, units, level):
					problems.append("%s level %d x%d: barter then sell beat a direct sale." % [line.id, level, units])
					break
	return "\n".join(problems.slice(0, 5))


func test_find_activity_uses_real_kinds_and_falls_back_to_the_zone() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	if ProspectRules.find_activity(IceDepth.ZONE, "core", false, false, 50) != "find_ice" or ProspectRules.find_activity(IceDepth.ZONE, "deep_core", false, false, 96) != "find_core":
		problems.append("An ice core should pay its zone below level 96 and find_core from it.")
	if ProspectRules.find_activity(PolarDepth.ZONE, "core", false, PolarDepth.is_core("core"), 99) != "find_core" or ProspectRules.find_activity(PolarDepth.ZONE, "core", false, true, 60) != "find_polar":
		problems.append("A polar core mapped wrongly.")
	if ProspectRules.find_activity(MoonDepth.ZONE, "ice_core", false, true, 99) != "find_core" or ProspectRules.find_activity(MoonDepth.ZONE, "ice_core", false, true, 10) != "find_moon":
		problems.append("A moon deep core mapped wrongly.")
	if ProspectRules.find_activity(MineDepth.ZONE, MineDepth.CASE, false, false, 41) != "find_mine" or ProspectRules.find_activity(MineDepth.ZONE, MineDepth.CASE, false, false, 91) != "find_case":
		problems.append("A case should pay its zone until level 91.")
	if ProspectRules.find_activity(ZoneDepth.ZONE, "x", true, false, 40) != "find_tunnels" or ProspectRules.find_activity(ZoneDepth.ZONE, "x", true, false, 71) != "find_deep":
		problems.append("A deep floor should pay its zone until level 71.")
	_level(farm, "prospecting", 41)
	var held: int = farm.skill_xp("prospecting", ME)
	farm._prospect_xp(ME, ProspectRules.find_activity(MineDepth.ZONE, MineDepth.CASE, true, false, 41), "case1")
	if farm.skill_xp("prospecting", ME) - held != _xp("prospect_find_mine"):
		problems.append("A level 41 case find paid nothing instead of the mine find.")
	farm.free()
	return "\n".join(problems)


func test_pocket_survey_xp_cannot_be_farmed_by_block_hopping() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var cell: Vector2i = OrePocket.cells(328)[0]
	var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	var near_a: Vector2 = middle
	var near_b: Vector2 = Vector2((floorf(middle.x / ProspectRules.BLOCK_M) + 1.0) * ProspectRules.BLOCK_M + 0.1, middle.y)
	if ProspectRules.block_of(near_a) == ProspectRules.block_of(near_b) or near_a.distance_to(near_b) >= OrePocket.RANGE_M or near_b.distance_to(middle) >= OrePocket.RANGE_M:
		farm.free()
		return "The test spots should be in two blocks and both in range."
	var found: Dictionary = { "refused": false, "found": true }
	ProspectRules.on_survey(farm, ME, found.duplicate(), near_a, 4)
	var held: int = farm.skill_xp("prospecting", ME)
	ProspectRules.on_survey(farm, ME, found.duplicate(), near_b, 4)
	if farm.skill_xp("prospecting", ME) != held or held != _xp("prospect_survey_pocket"):
		problems.append("The same pocket paid again from the next block.")
	# survey_far pays once per pocket, ever.
	_level(farm, "prospecting", 99)
	var far_a: Vector2 = middle + Vector2(OrePocket.RANGE_M * 1.2, 0.0)
	var far_b: Vector2 = middle + Vector2(0.0, OrePocket.RANGE_M * 1.2)
	if OrePocket.nearest(328, farm.found_pockets, far_a, farm.new_pockets) != Vector2.INF:
		farm.free()
		return "Another pocket is within reach of the far spot; pick another."
	ProspectRules.on_survey(farm, ME, found.duplicate(), far_a, 10)
	var far_log: Dictionary = (farm.prospect_log[ME] as Dictionary).duplicate()
	ProspectRules.on_survey(farm, ME, found.duplicate(), far_b, 11)
	var far_keys: int = 0
	for key: Variant in farm.prospect_log[ME]:
		far_keys += 1 if (key as String).contains("survey_far") else 0
	if far_keys != 1 or far_log.is_empty():
		problems.append("A far pocket should be logged once, got %d keys." % far_keys)
	# Clear ground trains a limited number of blocks a day.
	for index: int in 30:
		ProspectRules.on_survey(farm, ME, { "refused": false, "found": false }, Vector2(3000.0 + 40.0 * index, 3000.0), 20)
	if ProspectRules.clear_paid_today(farm, ME, 20) != ProspectRules.CLEAR_DAILY_CAP:
		problems.append("Clear surveys should pay %d times a day, got %d." % [ProspectRules.CLEAR_DAILY_CAP, ProspectRules.clear_paid_today(farm, ME, 20)])
	farm.free()
	return "\n".join(problems)


func test_once_cap_and_old_day_keys_are_pruned() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	for index: int in ProspectRules.ONCE_CAP:
		if not ProspectRules.mark(farm, ME, "k%d" % index, 1, true):
			problems.append("Once key %d was refused under the cap." % index)
			break
	if ProspectRules.mark(farm, ME, "over", 1, true):
		problems.append("A once key past ONCE_CAP was accepted.")
	if ProspectRules.mark(farm, ME, "k0", 1, true):
		problems.append("A once key paid twice.")
	ProspectRules.mark(farm, ME, "old", 1, false)
	ProspectRules.mark(farm, ME, "new", 2, false)
	var mine: Dictionary = farm.prospect_log[ME]
	if mine.has("old") or not mine.has("new") or not mine.has(ProspectRules.ONCE + "k0"):
		problems.append("A new day should drop old day keys and keep once keys.")
	farm.free()
	return "\n".join(problems)


func test_tending_pays_only_when_it_shortens_the_cycle_and_bad_trays_are_refused() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	farm.credits = 100
	_level(farm, "hydroponics", 36)
	HydroRules.plant(farm, 0, "hydro_beans", ME, 10)
	HydroRules.tend(farm, 0, "top_up_solution", ME, 10)
	HydroRules.tend(farm, 0, "check_ph", ME, 10)
	var held: int = farm.skill_xp("hydroponics", ME)
	if HydroRules.tend(farm, 0, "flush_salts", ME, 10) != "" or farm.skill_xp("hydroponics", ME) != held:
		problems.append("A tend after the cut was used up paid xp.")
	farm.hydro_trays["0"]["ready_day"] = int(farm.hydro_trays["0"]["planted_day"]) + 1
	farm.hydro_trays["0"]["tends"] = ""
	held = farm.skill_xp("hydroponics", ME)
	HydroRules.tend(farm, 0, "trim_leaves", ME, 10)
	if farm.skill_xp("hydroponics", ME) != held:
		problems.append("A tend on a tray that could not get any shorter paid xp.")
	var bad_trays: Array[Dictionary] = [
		{ "hydro_trays": { "0": { "crop": "hydro_greens", "ready_day": 6 } } },
		{ "hydro_trays": { "0": { "crop": "hydro_greens", "planted_day": 4 } } },
		{ "hydro_trays": { "0": {} } },
		{ "hydro_trays": { 0: { "planted_day": 1, "ready_day": 2 } } },
		{ "hydro_trays": { "0": { 5: "x", "planted_day": 1, "ready_day": 2 } } },
	]
	for data: Dictionary in bad_trays:
		if HydroRules.saved_problem(data) == "":
			problems.append("A malformed tray was accepted: %s." % data)
	if HydroRules.saved_problem({ "hydro_trays": { "0": { "crop": "hydro_greens", "planted_day": 4, "ready_day": 6, "player": ME, "tends": "" } } }) != "":
		problems.append("A good tray was refused.")
	farm.hydro_trays["1"] = { "ready_day": 99 }
	HydroRules.tend(farm, 1, "check_ph", ME, 10)
	farm.free()
	return "\n".join(problems)


func test_dome_gate_covers_tend_harvest_sell_and_barter() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var previous: Node = FarmCommands.state
	FarmCommands.state = farm
	farm.player_places.erase(ME)
	for call: Array in [[&"hydro_tend", [0, "check_ph"]], [&"hydro_harvest", [0]]]:
		if str(FarmCommands.execute(ME, call[0], call[1])) != "Use the hydroponic trays in the dome.":
			problems.append("%s should need the dome." % call[0])
	for call: Array in [[&"trade_sell", ["sell_greens", 1]], [&"trade_barter", ["barter_ore_ice", 1]]]:
		var reply := str(FarmCommands.execute(ME, call[0], call[1]))
		if not reply.begins_with("Go to the trader in the dome.") or (call[0] == &"trade_sell") != reply.contains("CR for one"):
			problems.append("%s should need the dome." % call[0])
	FarmCommands.state = previous
	farm.free()
	return "\n".join(problems)


func test_a_guest_player_earns_xp_and_trade_cap_on_their_own_id() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var previous: Node = FarmCommands.state
	var other: String = "player_2"
	FarmCommands.state = farm
	farm.player_places[other] = [ZonePresence.DOME, 0]
	farm.walk_collectibles["hydro_greens"] = 20
	var reply: Variant = FarmCommands.execute(other, &"trade_sell", ["sell_greens", 2])
	if str(reply) != "":
		problems.append("The guest's sale was refused: %s." % str(reply))
	if farm.skill_xp("trading", other) != 5 or farm.skill_xp("trading", ME) != 0:
		problems.append("The trade xp should land on the guest, not the host.")
	if int((farm.trade_log.get(other, {}) as Dictionary).get("sell_greens", 0)) != 1 or farm.trade_log.has(ME):
		problems.append("The daily cap should be counted on the guest.")
	farm.credits = 20
	reply = FarmCommands.execute(other, &"hydro_plant", [0, "hydro_greens", 0])
	if str(reply) != "" or str(HydroRules.tray(farm, 0).get("player", "")) != other:
		problems.append("The guest's planting should be the guest's own.")
	FarmCommands.state = previous
	farm.free()
	return "\n".join(problems)


func test_open_trader_reopens_a_capped_offer_at_dawn() -> String:
	var helper := preload("res://tests/test_planboard_kestrel_ui.gd").new()
	return await helper._with_state(func() -> String:
		var problems: Array[String] = []
		var host_days := GameClock._host_days
		var host_limit := GameClock._host_limit
		GameState.walk_collectibles["hydro_greens"] = 3
		for guest: bool in [false, true]:
			FarmCommands.guest = guest
			GameState.trade_day = GameClock.get_day_index()
			GameState.trade_log = {GameState.local_player_id: {"sell_greens": TradeRules.trades_per_day()}}
			var trader := TraderUI.new()
			(Engine.get_main_loop() as SceneTree).root.add_child(trader)
			for i: int in trader._lines.item_count:
				if trader._lines.get_item_metadata(i).id == "sell_greens":
					trader._lines.select(i)
			trader.open()
			if not trader._trade.disabled or not trader._why.text.contains("done with this offer"):
				problems.append("The daily limit should stop the sale.")
			if guest:
				GameClock.follow(float(GameClock.get_day_index()), GameClock.seconds_per_day, true)
				GameClock._run_as_guest(0.0)
			else:
				GameClock.skip_to_next_morning()
			if trader._trade.disabled or trader._why.text != "":
				problems.append("The offer stayed closed at dawn (guest %s)." % guest)
			trader.free()
		GameClock._host_days = host_days
		GameClock._host_limit = host_limit
		return " ".join(problems))


func test_open_tray_and_trader_follow_dawn_and_stock() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var elapsed: float = GameClock.elapsed_days
	var trays: Dictionary = GameState.hydro_trays
	var goods := GameState.walk_collectibles
	var problems: Array[String] = []
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 12)
	GameState.hydro_trays = {"0": {"crop": "hydro_melon", "planted_day": 1, "ready_day": 6, "player": "player_2", "tends": ""}}
	var tray := HydroTrayUI.new()
	tree.root.add_child(tray)
	tray.open()
	if not tray._harvest.disabled:
		problems.append("Harvest was ready a day early.")
	GameClock.elapsed_days += 1.0
	tray._process(0.1)
	if tray._harvest.disabled or not tray._status.text.contains("is ready"):
		problems.append("The guest's melon should be ready to pick at dawn.")
	tray.free()
	GameState.walk_collectibles = {}
	var trader := TraderUI.new()
	tree.root.add_child(trader)
	for i: int in trader._lines.item_count:
		if trader._lines.get_item_metadata(i).id == "sell_greens":
			trader._lines.select(i)
	trader.open()
	if not trader._held.text.begins_with("0 "):
		problems.append("The trader started with greens.")
	GameState.walk_collectibles["hydro_greens"] = 3
	GameState.hydro_changed.emit()
	if not trader._held.text.begins_with("3 "):
		problems.append("The trader missed a harvest.")
	GameState.walk_collectibles["hydro_greens"] = 1
	GameState.cooking_changed.emit()
	if not trader._held.text.begins_with("1 "):
		problems.append("The trader missed the change from the kitchen.")
	trader.free()
	GameState.hydro_trays = trays
	GameState.walk_collectibles = goods
	GameClock.elapsed_days = elapsed
	return " ".join(problems)
